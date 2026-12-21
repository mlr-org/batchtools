# Runs only in the Slurm test container, see schedulers/README.md

makeSlurmTestRegistry = function(sacct = FALSE) {
  reg = makeTestRegistry(file.dir = fs::file_temp(tmp_dir = "/home/tester"), conf.file = NA)
  reg$cluster.functions = makeSlurmTestCF(sacct)
  reg$default.resources = list(walltime = 60, memory = 100, ncpus = 1)
  saveRegistry(reg)
  reg
}

makeSlurmTestCF = function(sacct = FALSE) {
  makeClusterFunctionsSlurm(
    template = system.file("templates", "slurm-simple.tmpl", package = "batchtools"),
    scheduler.latency = 1,
    fs.latency = 0,
    sacct = sacct
  )
}

# The accounting image is built with schedulers/slurm/run.sh --accounting
slurmAccountingAvailable = function() {
  runOSCommand("sacct", c("--noheader", "--allocations", "--starttime=now"))$exit.code == 0L
}

skip_if_no_slurm_accounting = function() {
  testthat::skip_if_not(slurmAccountingAvailable(), "Slurm accounting (sacct) not available")
}

# Puts a stub of a Slurm command first on the PATH, e.g. to mimic a squeue which lost track of jobs
local_slurm_stub = function(cmd, output = character(0L), exit = 0L, env = parent.frame()) {
  dir = withr::local_tempdir(.local_envir = env)
  writeLines(output, fs::path(dir, "output"))
  writeLines(c("#!/bin/sh", sprintf("cat '%s'", fs::path(dir, "output")), sprintf("exit %i", exit)), fs::path(dir, cmd))
  fs::file_chmod(fs::path(dir, cmd), "755")
  withr::local_envvar(PATH = paste(dir, Sys.getenv("PATH"), sep = ":"), .local_envir = env)
}

# Also true for finished jobs, until the controller purges them after MinJobAge
squeueLists = function(batch.id) {
  res = runOSCommand("squeue", c("--noheader", "--format=%i", "-r", "--states=all", sprintf("--jobs=%s", batch.id)))
  res$exit.code == 0L && batch.id %in% stri_trim_both(res$output)
}

waitUntil = function(cond, timeout = 60) {
  for (i in seq_len(timeout)) {
    if (cond()) {
      return(TRUE)
    }
    Sys.sleep(1)
  }
  FALSE
}

test_that("submit single jobs", {
  skip_if_not_scheduler("slurm")
  reg = makeSlurmTestRegistry()
  batchMap(function(x) x^2, 1:2, reg = reg)
  silent(submitJobs(reg = reg))
  expect_true(all(grepl("^[0-9]+$", getJobTable(reg = reg)$batch.id)))
  expect_true(waitForJobs(reg = reg, timeout = 120))
  expect_equal(reduceResultsList(reg = reg), list(1, 4))
})

test_that("submit array jobs", {
  skip_if_not_scheduler("slurm")
  reg = makeSlurmTestRegistry()
  ids = batchMap(function(x) x^2, 1:3, reg = reg)
  ids$chunk = 1L
  silent(submitJobs(ids, resources = list(chunks.as.arrayjobs = TRUE), reg = reg))
  expect_true(all(grepl("^[0-9]+_[1-3]$", getJobTable(reg = reg)$batch.id)))
  expect_true(waitForJobs(reg = reg, timeout = 120))
  expect_equal(reduceResultsList(reg = reg), list(1, 4, 9))
})

test_that("banner on stderr does not break batch ids", {
  skip_if_not_scheduler("slurm")
  reg = makeSlurmTestRegistry()
  res = runOSCommand("sbatch", c("--parsable", "--wrap=true"), stderr = NA)
  expect_identical(res$exit.code, 0L)
  expect_match(res$stderr, "batchtools test banner", all = FALSE)

  batchMap(identity, 1L, reg = reg)
  silent(submitJobs(reg = reg))
  batch.id = getJobTable(reg = reg)$batch.id
  expect_false(anyNA(batch.id))
  expect_match(batch.id, "^[0-9]+$")
  expect_true(waitForJobs(reg = reg, timeout = 120))
})

test_that("killJobs and listing", {
  skip_if_not_scheduler("slurm")
  reg = makeSlurmTestRegistry()
  # three single-cpu jobs on a two-cpu node: two run, one waits in the queue
  batchMap(function(x) Sys.sleep(300), 1:3, reg = reg)
  silent(submitJobs(reg = reg))
  expect_true(waitUntil(function() nrow(findRunning(reg = reg)) == 2L && nrow(findQueued(reg = reg)) == 1L))
  expect_data_table(silent(killJobs(reg = reg)), nrows = 3L)
  expect_true(waitUntil(function() nrow(findRunning(reg = reg)) == 0L && nrow(findQueued(reg = reg)) == 0L))
  expect_data_table(findDone(reg = reg), nrows = 0L)
})

test_that("squeue accepts default and custom states", {
  skip_if_not_scheduler("slurm")
  reg = makeSlurmTestRegistry()
  expect_character(reg$cluster.functions$listJobsQueued(reg), any.missing = FALSE)
  expect_character(reg$cluster.functions$listJobsRunning(reg), any.missing = FALSE)

  template = system.file("templates", "slurm-simple.tmpl", package = "batchtools")
  cf = makeClusterFunctionsSlurm(template = template, states = list(queued = "PENDING", running = c("RUNNING", "R")))
  expect_character(cf$listJobsRunning(reg), any.missing = FALSE)
  cf = makeClusterFunctionsSlurm(template = template, states = list(queued = "PD", running = "XX"))
  expect_error(cf$listJobsRunning(reg), "Invalid job state specified")
})

test_that("sacct: finished job purged from squeue is not misreported", {
  skip_if_not_scheduler("slurm")
  skip_if_no_slurm_accounting()
  reg = makeSlurmTestRegistry(sacct = TRUE)
  batchMap(function(x) x^2, 2, reg = reg)
  silent(submitJobs(reg = reg))
  batch.id = reg$status$batch.id
  expect_true(waitUntil(function() squeueLists(batch.id)))
  # MinJobAge=5 in the accounting image, but the controller purges only periodically
  expect_true(waitUntil(function() !squeueLists(batch.id), timeout = 180))
  acct = runOSCommand(
    "sacct",
    c("--noheader", "--parsable2", "--allocations", "--format=State", sprintf("--jobs=%s", batch.id))
  )
  expect_identical(acct$output, "COMPLETED")

  # without syncing, the registry does not know yet that the job is done
  expect_data_table(getBatchIds(reg), nrows = 0L)
  expect_true(waitForJobs(reg = reg, timeout = 60))
  status = silent(getStatus(reg = reg))
  expect_identical(c(status$done, status$expired), c(1L, 0L))
  expect_equal(loadResult(1L, reg = reg), 4)
})

test_that("sacct: array jobs missing from squeue are found, sacct = FALSE reports them expired", {
  skip_if_not_scheduler("slurm")
  skip_if_no_slurm_accounting()
  reg = makeSlurmTestRegistry(sacct = TRUE)
  # two tasks run on the two cpus, the third waits
  ids = batchMap(function(x) Sys.sleep(300), 1:3, reg = reg)
  ids$chunk = 1L
  silent(submitJobs(ids, resources = list(chunks.as.arrayjobs = TRUE, walltime = 600), reg = reg))
  expect_true(waitUntil(function() nrow(findRunning(reg = reg)) == 2L && nrow(findQueued(reg = reg)) == 1L))

  local({
    local_slurm_stub("squeue")
    expect_true(waitUntil(function() nrow(findRunning(reg = reg)) == 2L && nrow(findQueued(reg = reg)) == 1L))
    expect_data_table(findExpired(reg = reg), nrows = 0L)

    cf = reg$cluster.functions
    reg$cluster.functions = makeSlurmTestCF(sacct = FALSE)
    expect_data_table(findRunning(reg = reg), nrows = 0L)
    expect_data_table(findExpired(reg = reg), nrows = 3L)
    reg$cluster.functions = cf

    # cancelled outside batchtools (killJobs would reset them): terminal in sacct, so expired, not running
    array.id = stri_extract_first_regex(reg$status$batch.id[1L], "^[0-9]+")
    expect_identical(runOSCommand("scancel", array.id)$exit.code, 0L)
    expect_true(waitUntil(function() nrow(findOnSystem(reg = reg)) == 0L))
    expect_data_table(findExpired(reg = reg), nrows = 3L)
  })
})

test_that("sacct: killJobs and listing", {
  skip_if_not_scheduler("slurm")
  skip_if_no_slurm_accounting()
  reg = makeSlurmTestRegistry(sacct = TRUE)
  batchMap(function(x) Sys.sleep(300), 1:3, reg = reg)
  silent(submitJobs(reg = reg))
  expect_true(waitUntil(function() nrow(findRunning(reg = reg)) == 2L && nrow(findQueued(reg = reg)) == 1L))
  expect_data_table(silent(killJobs(reg = reg)), nrows = 3L)
  expect_true(waitUntil(function() nrow(findRunning(reg = reg)) == 0L && nrow(findQueued(reg = reg)) == 0L))
  expect_data_table(findDone(reg = reg), nrows = 0L)
})

test_that("sacct: unavailable accounting is an error", {
  skip_if_not_scheduler("slurm")
  if (slurmAccountingAvailable()) {
    local_slurm_stub("sacct", "Slurm accounting storage is disabled", exit = 1L)
  }
  reg = makeSlurmTestRegistry(sacct = TRUE)
  batchMap(identity, 1:2, reg = reg)
  # submitted jobs the system has never heard of
  reg$status[, c("submitted", "batch.id") := list(as.integer(Sys.time()), c("999998", "999999"))]

  expect_error(getBatchIds(reg), "accounting")
})

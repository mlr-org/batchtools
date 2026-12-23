# Runs only in the Slurm test container, see schedulers/README.md

makeSlurmTestRegistry = function() {
  reg = makeTestRegistry(file.dir = fs::file_temp(tmp_dir = "/home/tester"), conf.file = NA)
  reg$cluster.functions = makeClusterFunctionsSlurm(
    template = system.file("templates", "slurm-simple.tmpl", package = "batchtools"),
    scheduler.latency = 1,
    fs.latency = 0
  )
  reg$default.resources = list(walltime = 60, memory = 100, ncpus = 1)
  saveRegistry(reg)
  reg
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

# 'edit' changes the lines of the template
local_slurm_probe = function(edit = identity, env = parent.frame()) {
  d = fs::dir_create(fs::file_temp(tmp_dir = "/home/tester"))
  withr::defer(fs::dir_delete(d), envir = env)
  withr::local_dir(d, .local_envir = env)
  template = system.file("templates", "slurm-simple.tmpl", package = "batchtools")
  writeLines(edit(readLines(template)), "probe.tmpl")
  writeLines(
    c(
      "cluster.functions = makeClusterFunctionsSlurm('./probe.tmpl', fs.latency = 5)",
      "default.resources = list(walltime = 60, memory = 100, ncpus = 1)"
    ),
    "batchtools.conf.R"
  )
}
hold = function(x) append(x, "#SBATCH --hold", after = grep("^#SBATCH", x)[1L])

test_that("probeSetup: job runs", {
  skip_if_not_scheduler("slurm")
  local_slurm_probe()
  x = silent(probeSetup(timeout = 60))
  expect_equal(x$status, "ok")
  expect_match(x$batch.id, "^[0-9]+$")
  expect_string(x$job$node, min.chars = 1L)
  expect_length(x$problems, 0)
  expect_false(fs::dir_exists(".batchtools-test"))
})

test_that("probeSetup: job waits in the queue", {
  skip_if_not_scheduler("slurm")
  local_slurm_probe(hold)
  x = silent(probeSetup(timeout = 2))
  expect_equal(x$status, "pending")
  expect_equal(silent(probeSetup(timeout = 0))$batch.id, x$batch.id)
  expect_equal(silent(probeSetup(pending = "cancel"))$status, "cancelled")
  expect_false(x$batch.id %in% runOSCommand("squeue", c("--noheader", "--format=%i"))$output)
  expect_false(fs::dir_exists(".batchtools-test"))
})

test_that("probeSetup: R not found on the node", {
  skip_if_not_scheduler("slurm")
  local_slurm_probe(function(x) sub("^Rscript", "/opt/missing/Rscript", x))
  x = silent(probeSetup(timeout = 60))
  expect_equal(x$status, "failed")
  expect_match(x$problems, "R was not found")
})

test_that("probeSetup: partition does not exist", {
  skip_if_not_scheduler("slurm")
  local_slurm_probe()
  x = silent(probeSetup(list(partition = "nope"), timeout = 60))
  expect_equal(x$status, "failed")
  expect_match(x$problems, "invalid partition")
})

test_that("probeSetup: folder is not accessible for the job", {
  skip_if_not_scheduler("slurm")
  local_slurm_probe(hold)
  x = silent(probeSetup(timeout = 1))
  fs::file_chmod(".batchtools-test", "000")
  runOSCommand("scontrol", c("release", x$batch.id))
  expect_true(waitUntil(function() !x$batch.id %in% runOSCommand("squeue", c("--noheader", "--format=%i"))$output))
  fs::file_chmod(".batchtools-test", "755")
  x = silent(probeSetup(timeout = 10))
  expect_equal(x$status, "failed")
  expect_match(x$problems, "probably cannot access")
})

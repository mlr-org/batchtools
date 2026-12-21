test_that("parseSlurmJobStates", {
  out = c(
    "CLUSTER: c1",
    "123|RUNNING",
    "124_[1-3,7%2]|PENDING",
    "125|CANCELLED by 1000",
    "125.batch|COMPLETED",
    "126|PENDING",
    "126|RUNNING",
    "garbage"
  )
  tab = parseSlurmJobStates(out, "|")
  expect_data_table(tab, ncols = 2L)
  setkeyv(tab, "batch.id")
  expect_identical(tab$batch.id, c("123", "124_1", "124_2", "124_3", "124_7", "125", "126"))
  expect_identical(tab$state, c("RUNNING", rep("PENDING", 4L), "CANCELLED", "RUNNING"))

  # stale grouped array record next to the task's own lines (seen with Slurm 24.05)
  tab = parseSlurmJobStates(c("12_1|RUNNING", "12_2|COMPLETED", "12_[1-3]|PENDING"), "|")
  setkeyv(tab, "batch.id")
  expect_identical(tab$batch.id, c("12_1", "12_2", "12_3"))
  expect_identical(tab$state, c("RUNNING", "COMPLETED", "PENDING"))

  tab = parseSlurmJobStates(c("12_1,PD", " 13,R "), ",")
  expect_identical(tab$batch.id, c("12_1", "13"))
  expect_identical(tab$state, c("PD", "R"))

  tab = parseSlurmJobStates(character(0L), "|")
  expect_data_table(tab, nrows = 0L, ncols = 2L)
  expect_character(tab$batch.id)
})

test_that("expandSlurmArrayId", {
  expect_identical(expandSlurmArrayId("5"), "5")
  expect_identical(expandSlurmArrayId("5_2"), "5_2")
  expect_identical(expandSlurmArrayId("5_[2]"), "5_2")
  expect_identical(expandSlurmArrayId("5_[1-2,4]"), c("5_1", "5_2", "5_4"))
  expect_identical(expandSlurmArrayId("5_[1-3%1]"), c("5_1", "5_2", "5_3"))
})

test_that("slurm state maps", {
  expect_set_equal(unique(slurm.squeue.states), c("queued", "running"))
  expect_set_equal(unique(slurm.sacct.states), c("queued", "running"))
  terminal = c(
    "COMPLETED",
    "CANCELLED",
    "FAILED",
    "TIMEOUT",
    "OUT_OF_MEMORY",
    "NODE_FAIL",
    "BOOT_FAIL",
    "DEADLINE",
    "PREEMPTED",
    "REVOKED"
  )
  expect_true(all(is.na(slurm.sacct.states[terminal])))
})

# Fake squeue and sacct on the PATH, printing canned output and logging their arguments
local_fake_slurm = function(squeue, sacct, sacct.exit = 0L, env = parent.frame()) {
  dir = withr::local_tempdir(.local_envir = env)
  writeLines(squeue, fs::path(dir, "squeue.out"))
  writeLines(sacct, fs::path(dir, "sacct.out"))
  for (cmd in c("squeue", "sacct")) {
    script = fs::path(dir, cmd)
    exit = if (cmd == "sacct") sacct.exit else 0L
    writeLines(
      c(
        "#!/bin/sh",
        sprintf("echo \"$@\" >> '%s/%s.args'", dir, cmd),
        sprintf("cat '%s/%s.out'", dir, cmd),
        sprintf("exit %i", exit)
      ),
      script
    )
    fs::file_chmod(script, "755")
  }
  withr::local_envvar(PATH = paste(dir, Sys.getenv("PATH"), sep = .Platform$path.sep), .local_envir = env)
  dir
}

fakeArgs = function(dir, cmd) {
  fn = fs::path(dir, sprintf("%s.args", cmd))
  if (fs::file_exists(fn)) readLines(fn) else character(0L)
}

# Five submitted jobs with batch ids 101..105, job 5 is done
makeFakeSlurmRegistry = function(sacct, ...) {
  reg = makeTestRegistry()
  reg$cluster.functions = makeClusterFunctionsSlurm(
    template = system.file("templates", "slurm-simple.tmpl", package = "batchtools"),
    sacct = sacct,
    ...
  )
  batchMap(identity, 1:5, reg = reg)
  reg$status[, "submitted" := as.integer(Sys.time()) - 60L]
  reg$status[, "batch.id" := as.character(100L + job.id)]
  reg$status[job.id == 5L, "done" := as.integer(Sys.time())]
  reg
}

test_that("sacct cross-check adds jobs missing from squeue", {
  skip_on_os("windows")
  dir = local_fake_slurm(
    squeue = c("101,R", "102,PD"),
    sacct = c("103|RUNNING", "104|PENDING", "105|COMPLETED", "106|RUNNING", "999|RUNNING")
  )
  reg = makeFakeSlurmRegistry(sacct = TRUE)

  expect_set_equal(reg$cluster.functions$listJobsRunning(reg), c("101", "103"))
  expect_set_equal(reg$cluster.functions$listJobsQueued(reg), c("102", "104"))
  ids = getBatchIds(reg)
  expect_set_equal(ids[status == "running"]$batch.id, c("101", "103"))
  expect_set_equal(ids[status == "queued"]$batch.id, c("102", "104"))

  args = fakeArgs(dir, "sacct")
  expect_length(args, 4L)
  expect_match(args, "--allocations", fixed = TRUE)
  expect_no_match(args, "--array", fixed = TRUE)
  expect_match(args, "--starttime=now-[0-9]+seconds")
  # a single squeue call per listing, covering both state sets
  expect_match(fakeArgs(dir, "squeue"), "--states=PD,CF,RF,RH,RQ,SE,R,S,CG,RS,SI,SO,ST", fixed = TRUE)
})

test_that("terminal sacct states are not reported as queued or running", {
  skip_on_os("windows")
  local_fake_slurm(
    squeue = character(0L),
    sacct = c("101|COMPLETED", "102|TIMEOUT", "103|OUT_OF_MEMORY", "104|CANCELLED by 1000")
  )
  reg = makeFakeSlurmRegistry(sacct = TRUE)
  expect_length(reg$cluster.functions$listJobsRunning(reg), 0L)
  expect_length(reg$cluster.functions$listJobsQueued(reg), 0L)
  expect_identical(silent(getStatus(reg = reg))$expired, 4L)
})

test_that("sacct is not called if squeue lists all jobs", {
  skip_on_os("windows")
  dir = local_fake_slurm(squeue = c("101,R", "102,R", "103,PD", "104,CG"), sacct = "101|RUNNING")
  reg = makeFakeSlurmRegistry(sacct = TRUE)
  expect_set_equal(reg$cluster.functions$listJobsRunning(reg), c("101", "102", "104"))
  expect_identical(reg$cluster.functions$listJobsQueued(reg), "103")
  expect_length(fakeArgs(dir, "sacct"), 0L)
})

test_that("sacct = FALSE only asks squeue", {
  skip_on_os("windows")
  dir = local_fake_slurm(squeue = c("101", "102"), sacct = "103|RUNNING")
  reg = makeFakeSlurmRegistry(sacct = FALSE)
  expect_identical(reg$cluster.functions$listJobsRunning(reg), c("101", "102"))
  expect_identical(reg$cluster.functions$listJobsQueued(reg), c("101", "102"))
  expect_length(fakeArgs(dir, "sacct"), 0L)
  args = fakeArgs(dir, "squeue")
  expect_match(args[1L], "--states=R,S,CG,RS,SI,SO,ST --noheader --format=%i -r", fixed = TRUE)
  expect_match(args[2L], "--states=PD,CF,RF,RH,RQ,SE --noheader --format=%i -r", fixed = TRUE)
})

test_that("failing sacct is an error", {
  skip_on_os("windows")
  dir = local_fake_slurm(squeue = "101,R", sacct = "Slurm accounting storage is disabled", sacct.exit = 1L)
  reg = makeFakeSlurmRegistry(sacct = TRUE)
  expect_error(reg$cluster.functions$listJobsRunning(reg), "accounting storage is disabled")
  expect_length(fakeArgs(dir, "sacct"), 1L)
})

test_that("sacct cross-check respects states", {
  skip_on_os("windows")
  dir = local_fake_slurm(squeue = c("101,R", "102,PD", "103,S"), sacct = "104|RUNNING")

  reg = makeFakeSlurmRegistry(sacct = TRUE, states = list(queued = c("PD", "S"), running = "R"))
  expect_set_equal(reg$cluster.functions$listJobsRunning(reg), c("101", "104"))
  expect_set_equal(reg$cluster.functions$listJobsQueued(reg), c("102", "103"))
  expect_match(fakeArgs(dir, "squeue"), "--states=PD,S,R ", fixed = TRUE)

  reg = makeFakeSlurmRegistry(sacct = TRUE, states = list(queued = "PENDING", running = c("RUNNING", "SUSPENDED")))
  expect_set_equal(reg$cluster.functions$listJobsRunning(reg), c("101", "103", "104"))
  expect_identical(reg$cluster.functions$listJobsQueued(reg), "102")
})

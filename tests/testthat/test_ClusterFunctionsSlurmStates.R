# Fake squeue on the PATH: logs its arguments, and with old = TRUE rejects SI like Slurm 16
localFakeSqueue = function(old = FALSE, env = parent.frame()) {
  d = fs::path(fs::file_temp(), "bin")
  fs::dir_create(d)
  log = fs::path(d, "squeue.log")
  lines = c(
    "#!/bin/sh",
    sprintf("echo \"$@\" >> '%s'", log),
    if (old) {
      c(
        "case \"$*\" in *--states=*SI*)",
        "  echo 'squeue: error: Invalid job state specified: SI'",
        "  echo 'squeue: error: Valid job states include: PENDING,RUNNING,SUSPENDED,COMPLETING'",
        "  exit 1 ;;",
        "esac"
      )
    },
    "echo 123"
  )
  writeLines(lines, fs::path(d, "squeue"))
  fs::file_chmod(fs::path(d, "squeue"), "u+x")
  withr::local_path(d, action = "prefix", .local_envir = env)
  log
}

makeSlurmStatesCF = function(...) {
  fn = fs::file_temp(ext = "tmpl")
  writeLines("foo", fn)
  makeClusterFunctionsSlurm(template = fn, ...)
}

test_that("default states give the same squeue calls as before", {
  skip_on_os("windows")
  reg = makeTestRegistry()
  log = localFakeSqueue()
  cf = makeSlurmStatesCF()
  expect_identical(cf$listJobsQueued(reg), "123")
  expect_identical(cf$listJobsRunning(reg), "123")
  user = Sys.getenv("USER")
  expect_identical(
    readLines(log),
    c(
      sprintf("--user=%s --states=PD,CF,RF,RH,RQ,SE --noheader --format=%%i -r", user),
      sprintf("--user=%s --states=R,S,CG,RS,SI,SO,ST --noheader --format=%%i -r", user)
    )
  )
})

test_that("states can be adapted to an old Slurm", {
  skip_on_os("windows")
  reg = makeTestRegistry()
  log = localFakeSqueue(old = TRUE)

  cf = makeSlurmStatesCF()
  expect_identical(cf$listJobsQueued(reg), "123")
  expect_error(cf$listJobsRunning(reg), "adapt argument 'states'.*Invalid job state specified: SI")

  cf = makeSlurmStatesCF(
    states = list(queued = c("PD", "CF", "RF", "RH", "RQ", "SE"), running = c("R", "S", "CG", "RS", "SO", "ST"))
  )
  expect_identical(cf$listJobsRunning(reg), "123")
  expect_match(readLines(log), "--states=R,S,CG,RS,SO,ST ", fixed = TRUE, all = FALSE)
})

test_that("a missing element of states keeps its default", {
  skip_on_os("windows")
  reg = makeTestRegistry()
  log = localFakeSqueue()
  cf = makeSlurmStatesCF(states = list(running = "R"))
  cf$listJobsQueued(reg)
  cf$listJobsRunning(reg)
  expect_match(readLines(log)[1L], "--states=PD,CF,RF,RH,RQ,SE ", fixed = TRUE)
  expect_match(readLines(log)[2L], "--states=R ", fixed = TRUE)
})

test_that("states are checked", {
  expect_error(makeSlurmStatesCF(states = list(queued = "PD", running = "R", done = "CD")), "states")
  expect_error(makeSlurmStatesCF(states = list(queued = "PD", running = character(0L))), "states\\$running")
  expect_error(makeSlurmStatesCF(states = list(queued = "PD;rm", running = "R")), "states\\$queued")
  expect_error(makeSlurmStatesCF(states = c(queued = "PD", running = "R")), "states")
})

# Tests for the `states` argument of makeClusterFunctionsSlurm() against a fake `squeue`
# that logs its arguments and mimics an old Slurm version rejecting the state code SI.

make_fake_squeue = function(log.file) {
  dir = fs::path_temp("fake-squeue")
  fs::dir_create(dir)
  fn = fs::path(dir, "squeue")
  writeLines(c(
    "#!/bin/sh",
    sprintf("printf '%%s\\n' \"$*\" >> %s", shQuote(log.file)),
    "for arg in \"$@\"; do",
    "  case \"$arg\" in",
    "    --states=*)",
    "      case \",${arg#--states=},\" in",
    "        *,SI,*) echo \"squeue: error: Invalid job state specified: SI\" >&2; exit 1 ;;",
    "      esac ;;",
    "  esac",
    "done",
    "exit 0"
  ), fn)
  Sys.chmod(fn, "755")
  dir
}

fake_squeue_path = function(log.file) {
  paste0(make_fake_squeue(log.file), .Platform$path.sep, Sys.getenv("PATH"))
}

test_that("custom states are passed to squeue --states", {
  skip_on_os(c("windows", "solaris")) # the fake squeue is a POSIX shell script
  log.file = fs::path_temp("squeue.log")
  template = system.file("templates", "slurm-simple.tmpl", package = "batchtools")
  reg = makeTestRegistry()

  withr::with_envvar(list(PATH = fake_squeue_path(log.file)), {
    cf = makeClusterFunctionsSlurm(template = template, states = list(running = "R,S,CG,RS,SO,ST"))
    cf$listJobsRunning(reg)
    cf$listJobsQueued(reg)
  })

  logged = readLines(log.file, warn = FALSE)
  expect_true(any(grepl("--states=R,S,CG,RS,SO,ST", logged, fixed = TRUE)))
  expect_true(any(grepl("--states=PD,CF,RF,RH,RQ,SE", logged, fixed = TRUE)))
})

test_that("default states are unchanged and hit the old Slurm SI rejection", {
  skip_on_os(c("windows", "solaris"))
  log.file = fs::path_temp("squeue.log")
  template = system.file("templates", "slurm-simple.tmpl", package = "batchtools")
  reg = makeTestRegistry()

  withr::with_envvar(list(PATH = fake_squeue_path(log.file)), {
    cf = makeClusterFunctionsSlurm(template = template)
    expect_error(cf$listJobsRunning(reg), "Listing of jobs failed")
    cf$listJobsQueued(reg)
  })

  logged = readLines(log.file, warn = FALSE)
  expect_true(any(grepl("--states=R,S,CG,RS,SI,SO,ST", logged, fixed = TRUE)))
  expect_true(any(grepl("--states=PD,CF,RF,RH,RQ,SE", logged, fixed = TRUE)))
})

test_that("states are validated", {
  template = system.file("templates", "slurm-simple.tmpl", package = "batchtools")
  expect_error(makeClusterFunctionsSlurm(template = template, states = list(foo = "R")), "states")
  expect_error(makeClusterFunctionsSlurm(template = template, states = list(running = 1)), "states")
  expect_error(makeClusterFunctionsSlurm(template = template, states = "R,S"), "states")
})

test_that("job runs with a local backend and leaves nothing behind", {
  local_clean_setup()
  write_conf("cluster.functions = makeClusterFunctionsInteractive()")
  set.seed(1)
  seed = .Random.seed
  x = probeSetup()
  expect_s3_class(x, "SetupProbe")
  expect_equal(x$status, "ok")
  expect_equal(x$backend, "Interactive")
  expect_identical(x$problems, character(0))
  expect_identical(x$notes, character(0))
  expect_identical(x$file.dir, NA_character_)
  expect_match(x$steps[["Finished"]], "yes")
  expect_match(x$steps[["Started"]], Sys.info()[["nodename"]], fixed = TRUE)
  expect_match(x$log, "[batchtools job.id=1]", fixed = TRUE, all = FALSE)
  expect_identical(.Random.seed, seed)
  expect_false(fs::dir_exists(".batchtools-test"))
  expect_null(batchtools$default.registry)
  expect_output(print(x), "on this machine, not on a cluster")
})

test_that("no configuration file", {
  local_clean_setup()
  x = probeSetup()
  expect_equal(x$status, "ok")
  expect_output(print(x), "none found")
})

test_that("configuration is run once and its settings apply to the job", {
  local_clean_setup()
  write_conf(
    "cat('x', file = 'runs', append = TRUE)",
    "default.resources = list(walltime = 60)",
    "source = 'def.R'"
  )
  writeLines("cat('sourced')", "def.R")
  x = probeSetup(resources = list(ncpus = 1))
  expect_equal(x$status, "ok")
  expect_equal(readLines("runs", warn = FALSE), "x")
  expect_match(x$log, "sourced", all = FALSE)
  expect_equal(x$resources, list(ncpus = 1, walltime = 60))
})

test_that("broken configuration stops before a job is submitted", {
  local_clean_setup()
  write_conf("stop('broken config')")
  x = probeSetup()
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "broken config"))
  expect_true(has_problem(x, "sitrep()"))
  expect_false(fs::dir_exists(".batchtools-test"))
  expect_output(print(x), "broken config")
})

test_that("skipped configuration file is a problem", {
  skip_on_os("windows")
  local_clean_setup()
  write_conf("")
  fs::file_chmod("batchtools.conf.R", "000")
  skip_if(fs::file_access("batchtools.conf.R", "read"), "running as root")
  x = probeSetup()
  expect_equal(x$status, "ok")
  expect_true(has_problem(x, "cannot be read"))
})

test_that("working directory is not writable", {
  skip_on_os("windows")
  d = local_clean_setup()
  fs::file_chmod(d, "555")
  withr::defer(fs::file_chmod(d, "755"))
  skip_if(fs::file_access(d, "write"), "running as root")
  x = probeSetup()
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "cannot be created"))
  expect_identical(x$file.dir, NA_character_)
})

test_that("explainProbe", {
  bt = c("### [bt]: This is batchtools v0.10.0", "### [bt]: Starting job [batchtools job.id=1]")
  explain = function(status, log = NULL, ...) {
    state = list(status = status, batch.id = "7", error = NA_character_, seconds = NA_real_, log = log, result = NULL)
    explainProbe(insert(state, list(...)), "Slurm", "/some/dir")
  }
  expect_failed = function(x, pattern) {
    expect_equal(x$status, "failed")
    expect_length(x$problems, 1)
    expect_match(x$problems, pattern, fixed = TRUE)
  }

  x = explain("expired")
  expect_failed(x, "probably cannot access")
  expect_failed(x, "/some/dir")
  expect_failed(explain("expired", "slurm_script: line 15: Rscript: command not found"), "R was not found")
  expect_failed(explain("expired", "sh: 1: /opt/R/bin/Rscript: not found"), "R was not found")
  expect_failed(
    explain("expired", c("module: command not found", "Rscript: command not found")),
    "R was not found"
  )
  for (quotes in list(c("\u2018", "\u2019"), c("'", "'"))) {
    log = sprintf("there is no package called %sbatchtools%s", quotes[1L], quotes[2L])
    expect_failed(explain("expired", log), "batchtools is not installed")
  }
  for (log in list("module: command not found", character(0))) {
    expect_failed(explain("expired", log), "before R started")
  }
  expect_failed(
    explain("expired", c(bt, "slurmstepd: error: *** JOB 7 ON c1 CANCELLED AT 2026-12-22 DUE TO TIME LIMIT ***")),
    "walltime"
  )
  # reached before batchtools started
  expect_failed(explain("expired", "error: *** JOB 7 ON c1 CANCELLED DUE TO TIME LIMIT ***"), "walltime")
  expect_failed(
    explain("expired", c(bt, "slurm_script: line 15:  123 Killed   Rscript -e")),
    "probably because it needed more memory"
  )
  expect_failed(
    explain("expired", c(bt, "slurmstepd: error: Detected 1 oom_kill event")),
    "probably because it needed more memory"
  )
  expect_failed(explain("expired", bt), "stopped before it was finished")

  expect_failed(explain("error", bt, error = "Error loading registry dependencies: foo"), "dependencies: foo")
  expect_failed(explain("done", bt, seconds = 1), "result")

  for (status in c("queued", "running")) {
    x = explain(status)
    expect_equal(x$status, "pending")
    expect_length(x$problems, 0)
  }

  job = list(node = "c1", R = as.character(getRversion()), batchtools = as.character(packageVersion("batchtools")))
  x = explain("done", bt, seconds = 1, result = job)
  expect_equal(x$status, "ok")
  expect_length(c(x$problems, x$notes), 0)
  x = explain("done", bt, seconds = 1, result = insert(job, list(R = "3.1.0", batchtools = "0.9.7")))
  expect_equal(x$status, "ok")
  expect_length(x$problems, 0)
  expect_match(x$notes, "3.1.0", fixed = TRUE, all = FALSE)
  expect_match(x$notes, "0.9.7", fixed = TRUE, all = FALSE)
  # patch versions of R are compatible
  patch = sprintf("%s.99", sub("\\.[0-9]+$", "", getRversion()))
  expect_length(explain("done", bt, seconds = 1, result = insert(job, list(R = patch)))$notes, 0)
})

test_that("failed job shows the end of its log and keeps the folder until the next call", {
  local_clean_setup()
  write_conf("packages = 'notInstalled'")
  x = probeSetup()
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "notInstalled"))
  expect_true(fs::dir_exists(".batchtools-test"))
  expect_equal(x$file.dir, as.character(fs::path_abs(".batchtools-test")))
  expect_equal(readLines(".batchtools-test/.gitignore"), "*")
  out = capture.output(print(x))
  expect_match(out, ".batchtools-test", fixed = TRUE, all = FALSE)
  expect_match(out, tail(x$log, 1), fixed = TRUE, all = FALSE)

  write_conf("")
  x = probeSetup()
  expect_equal(x$status, "ok")
  expect_false(fs::dir_exists(".batchtools-test"))
})

test_that("only the last lines of the log are printed", {
  x = setClasses(
    list(
      status = "failed",
      backend = "Slurm",
      workers = NULL,
      steps = c(Finished = "no"),
      problems = "foo",
      notes = character(0),
      log = sprintf("line%i.", 1:9),
      file.dir = "/some/dir"
    ),
    "SetupProbe"
  )
  out = capture.output(print(x))
  expect_equal(sum(grepl("line[0-9]\\.", out)), 5)
  expect_match(out, "line9.", fixed = TRUE, all = FALSE)
})

test_that("submission error", {
  local_clean_setup()
  # fails when the template is brewed, so no scheduler is needed
  write_conf(
    "cf = makeClusterFunctionsSlurm('slurm-simple', scheduler.latency = 0, fs.latency = 0)",
    "cf$listJobsQueued = cf$listJobsRunning = NULL",
    "cluster.functions = cf"
  )
  x = probeSetup(resources = list(ncpus = 1))
  expect_equal(x$status, "failed")
  expect_match(x$steps[["Submitted"]], "no")
  expect_true(has_problem(x, "Resource 'walltime' is not set"))
  expect_true(has_problem(x, "ncpus = 1"))
  expect_true(fs::dir_exists(".batchtools-test"))

  skip_on_os("windows")
  x = probeSetup(resources = list(ncpus = 1, memory = 100, walltime = 60))
  expect_true(has_problem(x, "sbatch"))
  expect_false(has_problem(x, "walltime' is not set"))
})

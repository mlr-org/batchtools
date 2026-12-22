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

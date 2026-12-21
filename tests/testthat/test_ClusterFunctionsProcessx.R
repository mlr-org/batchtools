skip_if_no_processx = function() {
  skip_on_os("windows")
  skip_on_cran()
  skip_if_not_installed("processx")
}

test_that("cf processx", {
  skip_if_no_processx()

  reg = makeTestRegistry()
  reg$cluster.functions = makeClusterFunctionsProcessx(2)
  ids = batchMap(
    function(x) {
      Sys.sleep(x)
      x
    },
    x = c(2, 2),
    reg = reg
  )
  silent({
    submitJobs(ids, reg = reg)
    expect_equal(findOnSystem(reg = reg), findJobs(reg = reg))
    expect_true(waitForJobs(sleep = 0.5, reg = reg))
  })
  expect_data_table(findOnSystem(reg = reg), nrows = 0)
  expect_equal(findDone(reg = reg), findJobs(reg = reg))
  expect_equal(loadResult(1, reg = reg), 2)
  expect_equal(tail(getLog(1, reg = reg), 1L), "### [bt]: R process exited with status 0")
})

test_that("cf processx respects ncpus", {
  skip_if_no_processx()

  reg = makeTestRegistry()
  reg$cluster.functions = makeClusterFunctionsProcessx(1)
  ids = batchMap(Sys.sleep, time = c(2, 0), reg = reg)
  silent(submitJobs(1, reg = reg))
  res = reg$cluster.functions$submitJob(reg, makeJobCollection(2, reg = reg))
  expect_equal(res$status, 1L)
  expect_true(is.na(res$batch.id))

  silent({
    submitJobs(2, reg = reg, sleep = 0.5)
    expect_true(waitForJobs(sleep = 0.5, reg = reg))
  })
  tab = getJobStatus(1:2, reg = reg)
  expect_true(tab$started[2L] >= tab$done[1L])
})

test_that("cf processx kills the process tree and records the exit status", {
  skip_if_no_processx()

  reg = makeTestRegistry()
  reg$cluster.functions = makeClusterFunctionsProcessx(3)
  fun = function(x) {
    if (x == 1) {
      parallel::mclapply(1:2, function(i) Sys.sleep(60), mc.cores = 2)
    }
    if (x == 2) {
      tools::pskill(Sys.getpid(), tools::SIGKILL)
    }
    if (x == 3) quit(save = "no", status = 3)
  }
  ids = batchMap(fun, x = 1:3, reg = reg)
  silent(submitJobs(ids, reg = reg))
  batch.id = reg$status$batch.id[1L]
  marker = parseProcessxBatchId(batch.id)$marker

  # wait for the main R process and both forked children
  for (i in 1:60) {
    if (length(ps::ps_find_tree(marker)) >= 4L) {
      break
    }
    Sys.sleep(0.5)
  }
  expect_gte(length(ps::ps_find_tree(marker)), 4L)
  expect_true(silent(killJobs(1, reg = reg))$killed)
  expect_length(ps::ps_find_tree(marker), 0L)
  expect_false(isRunningProcessx(batch.id))

  silent(waitForJobs(2:3, sleep = 0.5, reg = reg))
  expect_equal(findExpired(reg = reg), findJobs(ids = 2:3, reg = reg))
  expect_equal(tail(getLog(2, reg = reg), 1L), "### [bt]: R process was killed by signal 9 (KILL)")
  expect_equal(tail(getLog(3, reg = reg), 1L), "### [bt]: R process exited with status 3")
})

test_that("cf processx ignores recycled PIDs", {
  skip_if_no_processx()

  reg = makeTestRegistry()
  reg$cluster.functions = makeClusterFunctionsProcessx(1)
  p = processx::process$new("sleep", "60")
  on.exit(p$kill())
  batch.id = sprintf("%i#BATCHTOOLS_%i_jobfake", p$get_pid(), as.integer(Sys.time()) - 10L)

  expect_false(isRunningProcessx(batch.id))
  expect_true(reg$cluster.functions$killJob(reg, batch.id))
  expect_true(p$is_alive())
  expect_error(parseProcessxBatchId("1234"), "Invalid batch id")
})

test_that("cf processx jobs survive the submitting R session", {
  skip_if_no_processx()

  reg = makeTestRegistry(file.dir = fs::file_temp("registry"))
  on.exit(fs::dir_delete(reg$file.dir))
  ids = batchMap(
    function(x) {
      Sys.sleep(x)
      x
    },
    x = c(4, 4),
    reg = reg
  )
  saveRegistry(reg)

  # under devtools::test() the new backend exists only in the source tree
  path = getNamespaceInfo("batchtools", "path")
  load.pkg = if (fs::file_exists(fs::path(path, "R", "clusterFunctionsProcessx.R"))) {
    sprintf("pkgload::load_all('%s', quiet = TRUE)", path)
  } else {
    "library(batchtools)"
  }
  code = c(
    "options(batchtools.progress = FALSE, batchtools.verbose = FALSE)",
    load.pkg,
    sprintf("reg = loadRegistry('%s', writeable = TRUE)", reg$file.dir),
    "reg$cluster.functions = makeClusterFunctionsProcessx(2)",
    "submitJobs(reg = reg)"
  )
  res = processx::run(Rscript(), c("-e", stri_flatten(code, ";")), error_on_status = FALSE)
  expect_equal(res$status, 0L, info = res$stderr)

  reg = loadRegistry(reg$file.dir, writeable = TRUE, make.default = FALSE)
  reg$cluster.functions = makeClusterFunctionsProcessx(2)
  expect_equal(findOnSystem(reg = reg), findJobs(reg = reg))
  silent(expect_true(waitForJobs(sleep = 0.5, reg = reg)))
  expect_equal(findDone(reg = reg), findJobs(reg = reg))
})

test_that("cf processx passes the library paths of the session", {
  skip_if_no_processx()

  lib = fs::path_real(withr::local_tempdir())
  withr::local_libpaths(lib, action = "prefix")
  reg = makeTestRegistry()
  reg$cluster.functions = makeClusterFunctionsProcessx(1)
  batchMap(function(x) .libPaths(), x = 1, reg = reg)
  silent({
    submitJobs(reg = reg)
    expect_true(waitForJobs(sleep = 0.5, reg = reg))
  })
  expect_identical(fs::path_real(loadResult(1, reg = reg)[1L]), lib)
})

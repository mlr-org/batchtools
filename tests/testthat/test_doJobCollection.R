test_that("doJobCollection handles bulky log output", {
  N = 1e5
  reg = makeTestRegistry()
  fun = function(N) print(paste(rep("a", N), collapse = ""))
  batchMap(fun, N, reg = reg)
  jc = makeJobCollection(1, reg = reg)
  fn = fs::file_temp()
  doJobCollection(jc, output = fn)
  lines = readLines(fn)
  expect_true(any(nchar(lines) >= N))
  fs::file_delete(fn)
})

test_that("doJobCollection truncates error messages", {
  N = 5000 # R truncates stop() at 2^13 chars
  reg = makeTestRegistry()
  fun = function(N) stop(paste(rep("a", N), collapse = ""))
  batchMap(fun, N, reg = reg)
  jc = makeJobCollection(1, reg = reg)
  fn = fs::file_temp()
  doJobCollection(jc, output = fn)
  syncRegistry(reg = reg)
  msg = getErrorMessages(reg = reg)$message
  expect_true(stri_endswith_fixed(msg, " [truncated]"))
  fs::file_delete(fn)
})

test_that("doJobCollection does not swallow warning messages", {
  reg = makeTestRegistry()
  reg$cluster.functions = makeClusterFunctionsInteractive(external = TRUE)
  fun = function(x) warning("GREPME")
  batchMap(fun, 1, reg = reg)
  submitAndWait(reg, 1)
  expect_data_table(findErrors(reg = reg), nrows = 0L)
  expect_data_table(grepLogs(pattern = "GREPME", reg = reg), nrows = 1L)
})

test_that("doJobCollection signals slave errors", {
  reg = makeTestRegistry()
  fn = fs::file_temp(ext = ".R", tmp_dir = reg$temp.dir)
  reg$source = fn
  saveRegistry(reg)
  assign("y_on_master", 2, envir = .GlobalEnv)
  writeLines("x <- y_on_master", fn)
  rm(y_on_master, envir = .GlobalEnv)

  expect_error(withr::with_dir(reg$work.dir, loadRegistryDependencies(reg, must.work = TRUE)), "y_on_master")
  batchMap(identity, 1, reg = reg)
  submitAndWait(reg, 1)
  expect_data_table(findErrors(reg = reg), nrows = 1)
  expect_string(getErrorMessages(reg = reg)$message, fixed = "y_on_master")
  fs::file_delete(fn)
})

test_that("doJobCollection reports missing work dir with path and node", {
  reg = makeTestRegistry()
  batchMap(identity, 1, reg = reg)
  jc = makeJobCollection(1, reg = reg)
  jc$work.dir = fs::path(fs::file_temp(), "nonexistent")
  fn = fs::file_temp()
  doJobCollection(jc, output = fn)
  syncRegistry(reg = reg)
  msg = getErrorMessages(reg = reg)$message
  expect_string(msg, pattern = "^Work dir does not exist")
  expect_string(msg, fixed = jc$work.dir)
  expect_string(msg, fixed = Sys.info()[["nodename"]])
  fs::file_delete(fn)
})

test_that("doJobCollection keeps the job collection file for requeued jobs (#280)", {
  reg = makeTestRegistry()
  batchMap(identity, 1, reg = reg)
  jc = makeJobCollection(1, reg = reg)
  fn = fs::path(reg$file.dir, "jobs", sprintf("%s.rds", jc$job.hash))
  writeRDS(jc, fn)
  suppressAll(doJobCollection(fn))
  expect_file_exists(fn)
  suppressAll(doJobCollection(fn))
  expect_equal(loadResult(1, reg = reg), 1)
})

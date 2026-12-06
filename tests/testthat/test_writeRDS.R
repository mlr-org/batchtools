test_that("writeRDS replaces existing files and leaves no temporary file", {
  fn = fs::file_temp(ext = "rds")
  on.exit(file_remove(fn))
  writeRDS(1, fn)
  writeRDS(2, fn)
  expect_identical(readRDS(fn), 2)
  expect_false(fs::file_exists(paste0(fn, ".tmp")))
})

test_that("registry scans ignore temporary RDS files (#317)", {
  reg = makeTestRegistry()
  batchExport(list(a = 1), reg = reg)
  writeLines("partial", fs::path(reg$file.dir, "exports", "garbage.rds.tmp"))
  expect_identical(batchExport(reg = reg)$name, "a")

  batchMap(identity, 1, reg = reg)
  writeLines("partial", fs::path(reg$file.dir, "updates", "garbage.rds.tmp"))
  expect_error(syncRegistry(reg = reg), NA)
  expect_true(fs::file_exists(fs::path(reg$file.dir, "updates", "garbage.rds.tmp")))
})

test_that("sweepRegistry removes leftover temporary RDS files", {
  reg = makeTestRegistry()
  batchMap(identity, 1, reg = reg)
  tmp = fs::path(reg$file.dir, c("results", "updates", "jobs"), "stale.rds.tmp")
  fs::file_create(tmp)
  suppressAll(sweepRegistry(reg = reg))
  expect_false(any(fs::file_exists(tmp)))
})

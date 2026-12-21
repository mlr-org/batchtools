test_that("futures work", {
  skip_if_not_installed("future.batchtools")
  # future.batchtools reads R_FUTURE_CACHE_PATH only when loaded, which has already happened here
  if (!nzchar(Sys.getenv("R_FUTURE_CACHE_PATH"))) {
    withr::local_options(future.cache.path = fs::path(fs::path_temp(), ".future"))
  }

  library("future")
  library("future.batchtools")
  plan(batchtools_local)

  pid %<-%
    {
      Sys.getpid()
    }
  expect_count(pid)
  expect_false(pid == Sys.getpid())
})

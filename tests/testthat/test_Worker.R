test_that("shQuoteTilde keeps a leading ~ expandable", {
  expect_identical(shQuoteTilde("~/a b/c"), "~/'a b/c'")
  expect_identical(shQuoteTilde("/a b/c"), "'/a b/c'")
  expect_identical(shQuoteTilde(c("start-job", "~/x")), c("'start-job'", "~/'x'"))
  skip_on_os("windows")
  out = system(sprintf("echo %s", shQuoteTilde("~/a b")), intern = TRUE)
  expect_identical(out, paste0(fs::path_home(), "/a b"))
})

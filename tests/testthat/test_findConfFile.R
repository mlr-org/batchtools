test_that("findConfFile", {
  d = fs::path_real(fs::path_temp())
  fn = fs::path(d, "batchtools.conf.R")
  fs::file_create(fn)
  withr::with_dir(d, expect_equal(findConfFile(), fs::path_abs(fn)))
  withr::with_envvar(list(R_BATCHTOOLS_SEARCH_PATH = d), expect_equal(findConfFile(), fs::path_abs(fn)))
  fs::file_delete(fn)
})

test_that("confFileCandidates lists existing files once, in search order", {
  d = fs::path_real(fs::dir_create(fs::file_temp()))
  fs::file_create(fs::path(d, "batchtools.conf.R"))
  withr::local_dir(d)
  withr::local_envvar(R_BATCHTOOLS_SEARCH_PATH = d)
  x = confFileCandidates()
  x = x[fs::file_access(x, "read")]
  expect_equal(sum(fs::path_real(x) == fs::path(d, "batchtools.conf.R")), 1)
  expect_equal(as.character(x[1L]), as.character(findConfFile()))
})

test_that("readNewConf", {
  fn = fs::file_temp(ext = "R")
  td = fs::file_temp("newtemp")
  lines = c(
    "default.resources = list(wd = work.dir)",
    "packages = union(packages, 'checkmate')",
    sprintf("temp.dir = '%s'", td)
  )
  writeLines(lines, fn)
  conf = readNewConf(fn)
  expect_equal(as.character(conf$default.resources$wd), getwd())
  expect_equal(conf$packages, "checkmate")
  expect_false(fs::dir_exists(td))

  writeLines("stop('broken config')", fn)
  expect_match(conditionMessage(readNewConf(fn)), "broken config")
  writeLines("default.resources = 1", fn)
  expect_match(conditionMessage(readNewConf(fn)), "default.resources")
  expect_equal(readNewConf(NA_character_)$cluster.functions$name, "Interactive")
})

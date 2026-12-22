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

  wd = getwd()
  writeLines("setwd(tempdir())", fn)
  readNewConf(fn)
  expect_equal(getwd(), wd)
  expect_equal(readNewConf(NA_character_)$cluster.functions$name, "Interactive")
})

test_that("skipped unreadable config file gives a warning", {
  skip_on_os("windows")
  d = fs::path_real(fs::dir_create(fs::file_temp()))
  withr::local_dir(d)
  withr::local_envvar(R_BATCHTOOLS_SEARCH_PATH = "", XDG_CONFIG_HOME = d, HOME = d)
  writeLines("", "batchtools.conf.R")
  fs::file_chmod("batchtools.conf.R", "000")
  skip_if(fs::file_access("batchtools.conf.R", "read"), "running as root")
  writeLines("", ".batchtools.conf.R")

  expect_warning(reg <- makeTestRegistry(), "batchtools.conf.R' cannot be read")
  expect_match(reg$conf.file, "/.batchtools.conf.R", fixed = TRUE)
  expect_warning(loadRegistry(reg$file.dir, make.default = FALSE), "is used instead")

  # explicit choice, and checkSetup() lists it as a problem
  expect_no_warning(makeTestRegistry(conf.file = NA_character_))
  expect_no_warning(x <- checkSetup(reg))
  expect_length(x$conf.unreadable, 1)

  # would not be used anyway
  fs::file_chmod("batchtools.conf.R", "644")
  fs::file_chmod(".batchtools.conf.R", "000")
  expect_no_warning(makeTestRegistry())
})

test_that("findConfFile works if the working directory was deleted", {
  skip_on_os(c("windows", "mac", "solaris"))
  d = fs::path_real(fs::dir_create(fs::file_temp()))
  gone = fs::dir_create(fs::path(d, "gone"))
  writeLines("", fs::path(d, "batchtools.conf.R"))
  withr::local_envvar(R_BATCHTOOLS_SEARCH_PATH = d)
  withr::local_dir(gone)
  fs::dir_delete(gone)
  skip_if(!is.null(getwd()), "working directory still available")
  expect_equal(findConfFile(), fs::path(d, "batchtools.conf.R"))
})

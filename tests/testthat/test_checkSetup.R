# no config file anywhere, no default registry, and only the given fake commands on the PATH
local_clean_setup = function(commands = list(), env = parent.frame()) {
  d = fs::path_real(fs::dir_create(fs::file_temp("setup")))
  bin = fs::dir_create(fs::path(d, "bin"))
  for (cmd in names(commands)) {
    writeLines(c("#!/bin/sh", commands[[cmd]]), fs::path(bin, cmd))
    fs::file_chmod(fs::path(bin, cmd), "755")
  }
  withr::local_dir(d, .local_envir = env)
  withr::local_envvar(
    R_BATCHTOOLS_SEARCH_PATH = "",
    XDG_CONFIG_HOME = d,
    HOME = d,
    USERPROFILE = d, # home directory on Windows
    PATH = bin,
    .local_envir = env
  )
  prev = batchtools$default.registry
  batchtools$default.registry = NULL
  withr::defer(batchtools$default.registry <- prev, envir = env)
  skip_if(!is.na(findConfFile()), "site-wide config file")
  d
}
write_conf = function(...) writeLines(c(...), "batchtools.conf.R")
has_problem = function(x, pattern) any(grepl(pattern, x$problems, fixed = TRUE))

test_that("no config file", {
  local_clean_setup()
  x = checkSetup()
  expect_s3_class(x, "SetupInfo")
  expect_identical(x$conf.file, NA_character_)
  expect_equal(x$backend, "Interactive")
  expect_null(x$registry)
  expect_true(has_problem(x, "No configuration file found"))
  expect_output(print(x), "none found")
  expect_length(fs::dir_ls("."), 1) # only bin/
  expect_null(batchtools$default.registry)
})

test_that("scheduler available but not used", {
  skip_on_os("windows")
  local_clean_setup(list(sbatch = "echo slurm 25.11.0"))
  x = checkSetup()
  expect_equal(x$commands[["sbatch"]], "slurm 25.11.0")
  expect_true(has_problem(x, "sbatch"))
  write_conf("cluster.functions = makeClusterFunctionsMulticore(3)")
  x = checkSetup()
  expect_equal(x$workers, 3L)
  expect_output(print(x), "3 parallel jobs", fixed = TRUE)
  expect_true(has_problem(x, "sbatch"))
  write_conf("cluster.functions = makeClusterFunctionsSlurm('slurm-simple')")
  x = checkSetup()
  expect_length(x$problems, 0)
  expect_match(x$template, "slurm-simple.tmpl", fixed = TRUE)
})

test_that("failing or silent version query", {
  skip_on_os("windows")
  local_clean_setup(list(sbatch = "exit 1", bsub = "exit 0"))
  x = checkSetup()
  expect_identical(x$commands, c(sbatch = NA_character_, bsub = NA_character_))
  expect_output(print(x), "version unknown")
})

test_that("broken config or missing template come first", {
  local_clean_setup()
  write_conf("stop('broken config')")
  x = checkSetup()
  expect_match(x$conf.error, "broken config")
  expect_match(x$problems[1L], "broken config")
  expect_output(print(x), "ERROR", fixed = TRUE)
  write_conf("cluster.functions = makeClusterFunctionsSlurm('nope')")
  expect_match(checkSetup()$problems[1L], "nope")
})

test_that("unused config files", {
  local_clean_setup()
  write_conf("default.resources = list(walltime = 60)")
  writeLines("", ".batchtools.conf.R") # HOME is the working directory
  x = checkSetup()
  expect_equal(as.character(fs::path_file(x$conf.file)), "batchtools.conf.R")
  expect_equal(as.character(fs::path_file(x$conf.unused)), ".batchtools.conf.R")
  expect_equal(x$resources, list(walltime = 60))
  expect_length(x$problems, 0)
  expect_output(print(x), "walltime = 60", fixed = TRUE)
  expect_output(print(x), "No job was submitted", fixed = TRUE)
})

test_that("unreadable config file", {
  skip_on_os("windows")
  local_clean_setup()
  write_conf("")
  fs::file_chmod("batchtools.conf.R", "000")
  skip_if(fs::file_access("batchtools.conf.R", "read"), "running as root")

  # nothing to fall back to
  x = checkSetup()
  expect_identical(x$conf.file, NA_character_)
  expect_true(has_problem(x, "batchtools.conf.R' cannot be read"))

  # skipped in favour of a file further down in the search order
  writeLines("", ".batchtools.conf.R")
  x = checkSetup()
  expect_match(x$conf.file, "/.batchtools.conf.R", fixed = TRUE)
  expect_match(as.character(fs::path_file(x$conf.unreadable)), "^batchtools.conf.R$")
  expect_length(x$problems, 1)
  expect_true(has_problem(x, sprintf("'%s' is used instead", x$conf.file)))

  # does not matter if it would not be used anyway
  fs::file_chmod("batchtools.conf.R", "644")
  fs::file_chmod(".batchtools.conf.R", "000")
  x = checkSetup()
  expect_length(x$conf.unreadable, 0)
  expect_length(x$problems, 0)
})

test_that("backend command missing", {
  local_clean_setup()
  write_conf("cluster.functions = makeClusterFunctionsSlurm('slurm-simple')")
  expect_true(has_problem(checkSetup(), "sbatch"))
  write_conf("cluster.functions = makeClusterFunctionsSlurm('slurm-simple', nodename = 'login')")
  expect_false(has_problem(checkSetup(), "sbatch"))
})

test_that("registry differs from config", {
  skip_on_os("windows")
  local_clean_setup()
  reg = makeTestRegistry(conf.file = NA_character_)
  write_conf("cluster.functions = makeClusterFunctionsMulticore(2)")
  x = checkSetup(reg)
  expect_equal(x$registry$backend, "Interactive")
  expect_equal(x$backend, "Multicore")
  expect_true(has_problem(x, "registry"))
  expect_output(print(x), "Current registry")

  # same backend and file, but the file was edited after the registry was created
  reg = makeTestRegistry()
  expect_length(checkSetup(reg)$problems, 0)
  write_conf("cluster.functions = makeClusterFunctionsMulticore(4)")
  expect_true(has_problem(checkSetup(reg), "number of parallel jobs"))

  reg$cluster.functions = makeClusterFunctionsInteractive()
  rm("conf.file", envir = reg) # registry from an older version
  expect_equal(checkSetup(reg)$registry$backend, "Interactive")
  batchtools$default.registry = reg
  expect_equal(checkSetup()$registry$file.dir, reg$file.dir)

  fs::dir_delete(reg$file.dir)
  expect_true(has_problem(checkSetup(), "does not exist"))
})

test_that("temporary registry with a scheduler", {
  skip_on_os("windows")
  local_clean_setup(list(sbatch = "echo slurm 25.11.0"))
  write_conf("cluster.functions = makeClusterFunctionsSlurm('slurm-simple')")
  reg = makeTestRegistry()
  expect_true(has_problem(checkSetup(reg), "tempdir()"))
})

test_that("getWorkers", {
  expect_null(getWorkers(makeClusterFunctionsInteractive()))
  expect_null(getWorkers(makeClusterFunctions("custom", submitJob = NULL)))
  skip_on_os(c("windows", "solaris"))
  cf = makeClusterFunctionsSSH(list(Worker$new("localhost", ncpus = 2)))
  expect_equal(getWorkers(cf), c(localhost = 2L))
})

test_that("advice does not silently switch a registry to Interactive", {
  local_clean_setup()
  writeLines("cluster.functions = makeClusterFunctionsSlurm('slurm-simple')", "slurm.R")
  reg = makeTestRegistry(conf.file = "slurm.R")
  x = checkSetup(reg)
  expect_true(has_problem(x, "would switch it to 'Interactive'"))
  expect_true(has_problem(x, "conf.file"))
  expect_false(has_problem(x, "To apply"))

  write_conf("cluster.functions = makeClusterFunctionsInteractive()")
  x = checkSetup(reg)
  expect_true(has_problem(x, sprintf("To apply the configuration file '%s'", x$conf.file)))
})

test_that("outdated registry is reported", {
  skip_on_os("windows")
  local_clean_setup(list(sbatch = "echo slurm 25.11.0"))
  write_slurm_conf = function(partition) {
    write_conf(
      "cluster.functions = makeClusterFunctionsSlurm('./my.tmpl')",
      sprintf("default.resources = list(ncpus = 1, partition = '%s')", partition)
    )
  }
  dir = fs::path(getwd(), "reg")
  writeLines("foo", "my.tmpl")
  write_slurm_conf("short")
  reg = makeRegistry(dir, make.default = FALSE)
  differs = function() {
    x = checkSetup(reg)$problems
    sub(".*\\(different (.*?)\\).*", "\\1", grep("does not match", x, value = TRUE), perl = TRUE)
  }
  expect_equal(differs(), character(0))

  write_slurm_conf("long")
  expect_equal(differs(), "default resources")
  expect_equal(checkSetup(reg)$registry$resources$partition, "short")
  expect_output(print(checkSetup(reg)), "partition = \"short\"", fixed = TRUE)
  # the order does not matter
  write_slurm_conf("short")
  reg$default.resources = rev(reg$default.resources)
  expect_equal(differs(), character(0))

  writeLines(c("foo", "bar"), "my.tmpl")
  expect_equal(differs(), "template content")
  reg$cluster.functions = makeClusterFunctionsSlurm("./my.tmpl", nodename = "other")
  expect_equal(differs(), "nodename")
})

test_that("local backends are never shown as a cluster", {
  skip_on_os("windows")
  local_clean_setup()
  write_conf("default.resources = list(walltime = 60)")
  x = checkSetup()
  expect_length(x$problems, 0)
  expect_output(print(x), "on this machine, not on a cluster", fixed = TRUE)
  write_conf("cluster.functions = makeClusterFunctionsMulticore(2)")
  expect_output(print(checkSetup()), "2 parallel jobs on this machine, not on a cluster", fixed = TRUE)
  write_conf("cluster.functions = makeClusterFunctionsSlurm('slurm-simple')")
  expect_false(any(grepl("not on a cluster", capture.output(print(checkSetup())))))
})

test_that("problems is always a character vector", {
  local_clean_setup()
  write_conf("")
  expect_identical(checkSetup()$problems, character(0))
  expect_identical(checkSetup(makeTestRegistry())$problems, character(0))
})

test_that("custom cluster functions defined in the global environment", {
  local_clean_setup()
  reg = makeTestRegistry()
  submitJob = function(reg, jc) NULL
  environment(submitJob) = globalenv()
  assign("nodename", 1:2, envir = globalenv())
  withr::defer(rm("nodename", envir = globalenv()))
  reg$cluster.functions = makeClusterFunctions("Slurm", submitJob = submitJob)
  expect_s3_class(checkSetup(reg), "SetupInfo")
})

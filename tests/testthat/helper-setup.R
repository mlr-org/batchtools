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

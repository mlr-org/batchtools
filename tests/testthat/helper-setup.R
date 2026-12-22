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

# Slurm commands which only keep a queue, and a configuration file using them. No job is ever run.
local_fake_scheduler = function(conf = character(0L), env = parent.frame()) {
  path = Sys.getenv("PATH")
  script = function(...) c(sprintf("PATH='%s'", path), "Q=\"$(dirname \"$0\")/../queue\"", ...)
  d = local_clean_setup(
    list(
      sbatch = script(
        "if [ -f \"$Q/sbatch_error\" ]; then cat \"$Q/sbatch_error\" >&2; exit 1; fi",
        "echo x >> \"$Q/submitted\"",
        "id=$(wc -l < \"$Q/submitted\" | tr -d ' ')",
        "echo \"10$id\" > \"$Q/PD\"",
        "echo \"10$id\""
      ),
      squeue = script(
        "if [ -f \"$Q/squeue_error\" ]; then cat \"$Q/squeue_error\"; exit 1; fi",
        "case \"$*\" in *states=PD*) cat \"$Q/PD\" 2>/dev/null ;; *) cat \"$Q/R\" 2>/dev/null ;; esac",
        "exit 0"
      ),
      scancel = script(
        "if [ -f \"$Q/scancel_error\" ]; then exit 1; fi",
        "for id in \"$@\"; do :; done",
        "echo \"$id\" >> \"$Q/cancelled\"",
        "rm -f \"$Q/PD\" \"$Q/R\""
      )
    ),
    env = env
  )
  q = fs::dir_create(fs::path(d, "queue"))
  write_conf(
    "cluster.functions = makeClusterFunctionsSlurm('slurm-simple', scheduler.latency = 0, fs.latency = 0)",
    "default.resources = list(walltime = 60, memory = 100, ncpus = 1)",
    conf
  )
  lines = function(fn) if (fs::file_exists(fs::path(q, fn))) readLines(fs::path(q, fn)) else character(0L)
  list(
    submitted = function() length(lines("submitted")),
    cancelled = function() lines("cancelled"),
    start = function() fs::file_move(fs::path(q, "PD"), fs::path(q, "R")),
    vanish = function() fs::file_delete(fs::dir_ls(q, regexp = "/(PD|R)$")),
    fail = function(cmd, msg) writeLines(msg, fs::path(q, paste0(cmd, "_error"))),
    repair = function(cmd) fs::file_delete(fs::path(q, paste0(cmd, "_error")))
  )
}

#' @title Situation Report: Check the Setup of batchtools
#'
#' @description
#' Shows which configuration file, cluster functions and template are in effect, and what [submitJobs()] would do now.
#' Common problems are listed at the end, e.g. if jobs would run on this machine although a scheduler is available.
#' The output can be pasted into bug reports, but check it for confidential paths or resources first.
#'
#' No job is submitted and nothing is written to the file system.
#' Thus, a setup without reported problems can still fail to run jobs, e.g. if the compute nodes cannot access the registry.
#'
#' The report covers two things:
#' \describe{
#'   \item{New registries}{What [makeRegistry()] would use if called now, from the current working directory.
#'     To find out, the configuration file is run, just like [makeRegistry()] and [loadRegistry()] do.
#'     If it defines workers for [makeClusterFunctionsSSH()], this includes connecting to them, and [makeClusterFunctionsSocket()] starts its worker processes, which run until the next garbage collection (see [gc()]).
#'     A configuration file which cannot be run is reported as an error.}
#'   \item{Current registry}{What `reg` uses. This is relevant for [submitJobs()] if you already have a registry.}
#' }
#'
#' @param reg ([Registry])\cr
#'   Registry to compare with the current configuration.
#'   Defaults to the default registry (see [setDefaultRegistry()]). If there is none, only new registries are covered.
#' @return List of class \dQuote{SetupInfo} with the reported values.
#'   The problems are in the character vector `problems`.
#'   The character vector `notes` has information which does not need any action, e.g. that [loadRegistry()] would use a different configuration file than the one the registry was created with.
#' @family debug
#' @export
#' @examples
#' sitrep()
sitrep = function(reg = NULL) {
  reg = reg %??% batchtools$default.registry
  if (!is.null(reg)) {
    # not assertRegistry(), it can switch the registry to read-only
    assertClass(reg, "Registry")
  }

  found = lookupConfFile()
  conf.file = found$file
  conf = readNewConf(conf.file)
  conf.error = if (inherits(conf, "error")) conditionMessage(conf) else NA_character_
  cf = if (is.na(conf.error)) conf$cluster.functions

  x = list(
    conf.file = absPath(conf.file),
    conf.unused = absPath(found$unused),
    conf.unreadable = absPath(found$unreadable),
    conf.error = conf.error,
    backend = cf$name %??% NA_character_,
    template = cf$template %??% NA_character_,
    resources = if (is.na(conf.error)) conf$default.resources else list(),
    workers = if (!is.null(cf)) getWorkers(cf),
    registry = if (!is.null(reg)) {
      list(
        file.dir = reg$file.dir,
        conf.file = reg$conf.file %??% NA_character_,
        backend = reg$cluster.functions$name,
        template = reg$cluster.functions$template %??% NA_character_,
        resources = reg$default.resources,
        workers = getWorkers(reg$cluster.functions)
      )
    },
    commands = findSchedulerCommands(c(cf$name, reg$cluster.functions$name)),
    system = c(
      batchtools = as.character(packageVersion("batchtools")),
      R = as.character(getRversion()),
      os = stri_flatten(Sys.info()[c("sysname", "release")], " ")
    )
  )
  own.conf = hasOwnConf(x)
  x$notes = if (own.conf) ownConfNote(x, cf, reg) else character(0L)
  x$problems = findSetupProblems(x, cf, reg, own.conf)
  setClasses(x, "SetupInfo")
}

#' @export
print.SetupInfo = function(x, ...) {
  catf("Setup for new registries")
  catf("  Config file: %s", if (is.na(x$conf.file)) "none found" else x$conf.file)
  if (!is.na(x$conf.error)) {
    catf("  ERROR: %s", x$conf.error)
  }
  for (fn in x$conf.unused) {
    catf("    not used : %s", fn)
  }
  if (is.na(x$conf.error)) {
    catf("  Backend    : %s", formatBackend(x$backend, x$workers))
    catf("  Template   : %s", pathOrDash(x$template))
    catf("  Resources  : %s", formatResources(x$resources))
  }

  if (!is.null(x$registry)) {
    catf("Current registry")
    catf("  File dir   : %s", x$registry$file.dir)
    catf("  Config file: %s", pathOrDash(x$registry$conf.file))
    catf("  Backend    : %s", formatBackend(x$registry$backend, x$registry$workers))
    catf("  Template   : %s", pathOrDash(x$registry$template))
    catf("  Resources  : %s", formatResources(x$registry$resources))
  }

  catf("System")
  if (length(x$commands) == 0L) {
    catf("  Scheduler  : no command found")
  } else {
    version = ifelse(is.na(x$commands), "version unknown", x$commands)
    catf("  Scheduler  : %s", stri_flatten(sprintf("%s (%s)", names(x$commands), version), ", "))
  }
  catf("  Versions   : batchtools %s, R %s, %s", x$system[["batchtools"]], x$system[["R"]], x$system[["os"]])

  printMessages = function(title, messages) {
    catf(title)
    for (msg in messages) {
      catf("%s", stri_flatten(strwrap(msg, width = 80L, initial = "  * ", prefix = "    "), "\n"))
    }
  }
  if (length(x$notes) > 0L) {
    printMessages("Notes", x$notes)
  }
  if (length(x$problems) == 0L) {
    catf("No problems found. No job was submitted, so this does not show that jobs run.")
  } else {
    printMessages("Problems", x$problems)
  }
  invisible(x)
}

absPath = function(x) {
  x[!is.na(x)] = fs::path_abs(x[!is.na(x)])
  as.character(x)
}

local.backends = c("Interactive", "Multicore", "Socket", "Processx")

formatBackend = function(name, workers) {
  if (name %chin% local.backends) {
    n = if (name == "Interactive") 1L else workers
    n = if (is.null(n)) {
      "jobs run"
    } else if (n == 1L) {
      "1 job at a time"
    } else {
      sprintf("up to %i parallel jobs", n)
    }
    return(sprintf("%s, %s on this machine, not on a cluster", name, n))
  }
  if (length(workers) == 0L) {
    return(name)
  }
  sprintf("%s, %s", name, stri_flatten(sprintf("up to %i parallel jobs on %s", workers, names(workers)), ", "))
}

formatResources = function(resources) {
  if (length(resources) == 0L) {
    return("-")
  }
  stri_flatten(sprintf("%s = %s", names(resources), vcapply(resources, deparse1)), ", ")
}

# arguments of the built-in constructors are only available in the enclosure of their functions
getConstructorArg = function(cf, name) {
  envir = if (is.function(cf$submitJob)) environment(cf$submitJob)
  # custom functions can use the same names for something else, also if defined in a configuration file
  is.builtin = !is.null(envir) &&
    !identical(envir, emptyenv()) &&
    identical(parent.env(envir), topenv()) &&
    !exists("default.resources", envir = envir, inherits = FALSE)
  if (is.builtin) get0(name, envir = envir, inherits = FALSE)
}

# number of jobs which run in parallel on this machine or on each SSH worker, NULL if a scheduler decides
getWorkers = function(cf) {
  if (cf$name == "SSH") {
    workers = getConstructorArg(cf, "workers")
    return(if (!is.null(workers)) viapply(workers, function(w) as.integer(w$ncpus)))
  }
  if (cf$name %chin% local.backends) {
    ncpus = getConstructorArg(cf, "ncpus")
    return(if (!is.null(ncpus)) as.integer(ncpus))
  }
  NULL
}

# command to submit jobs, and how to query its version
scheduler.commands = list(
  Slurm = list(submit = "sbatch", version = c("sbatch", "--version")),
  LSF = list(submit = "bsub", version = c("bsub", "-V")),
  OpenLava = list(submit = "bsub", version = c("bsub", "-V")),
  SGE = list(submit = "qsub", version = c("qstat", "-help")),
  TORQUE = list(submit = "qsub", version = c("qstat", "--version")),
  HyperQueue = list(submit = "hq", version = c("hq", "--version")),
  Docker = list(submit = "docker", version = c("docker", "--version"))
)

findSchedulerCommands = function(backends) {
  # hq and docker are also installed on machines where jobs are not supposed to use them
  cmds = c("sbatch", "bsub", "qsub")
  used = scheduler.commands[chintersect(unique(as.character(backends)), names(scheduler.commands))]
  cmds = unique(c(cmds, vcapply(used, "[[", "submit", use.names = FALSE)))
  cmds = cmds[nzchar(Sys.which(cmds))]

  vcapply(cmds, function(cmd) {
    # qsub belongs to SGE and TORQUE, which need different queries
    query = Find(function(s) s$submit == cmd, used) %??%
      if (cmd != "qsub") Find(function(s) s$submit == cmd, scheduler.commands)
    if (is.null(query)) {
      return(NA_character_)
    }
    res = runOSCommand(query$version[1L], query$version[-1L])
    output = stri_trim_both(res$output)
    output = output[nzchar(output)]
    if (res$exit.code == 0L && length(output) > 0L) output[1L] else NA_character_
  })
}

# the registry uses another file than the one found now, usually because the user set 'conf.file'
hasOwnConf = function(x) {
  fn = x$registry$conf.file
  !is.null(fn) && !is.na(fn) && !identical(realPath(fn), realPath(x$conf.file))
}

ownConfNote = function(x, cf, reg) {
  if (is.null(cf)) {
    return(character(0L))
  }
  differs = setdiff(findRegistryDifferences(x, cf, reg), "configuration file")
  sprintf(
    "The current registry uses the configuration file '%s'. %s%s. Set the argument 'conf.file' of loadRegistry() to keep using the same file.",
    x$registry$conf.file,
    if (is.na(x$conf.file)) {
      "loadRegistry() finds no configuration file from here and would switch it to 'Interactive'"
    } else {
      sprintf("From here, loadRegistry() would use '%s' instead", x$conf.file)
    },
    if (length(differs) > 0L) sprintf(" (different %s)", stri_flatten(differs, ", ")) else ""
  )
}

# does not run the file
findConfProblem = function(conf.file) {
  if (!fs::file_access(conf.file, "read")) {
    return(sprintf("The configuration file '%s' of the current registry cannot be read.", conf.file))
  }
  ok = try(parse(conf.file, keep.source = FALSE), silent = TRUE)
  if (is.error(ok)) {
    sprintf(
      "The configuration file '%s' of the current registry cannot be parsed: %s",
      conf.file,
      conditionMessage(attr(ok, "condition"))
    )
  }
}

findSetupProblems = function(x, cf, reg, own.conf) {
  problems = c(
    if (!is.na(x$conf.error)) {
      sprintf(
        "The configuration file '%s' cannot be loaded, so makeRegistry() and loadRegistry() fail, too: %s",
        x$conf.file,
        x$conf.error
      )
    },
    unreadableConfMessage(x$conf.unreadable, x$conf.file),
    if (is.na(x$conf.file) && !own.conf) {
      "No configuration file found, so new registries use the default: jobs run one after another in this R session. See vignette(\"batchtools\"), section \"Setup\"."
    },
    # without a file, the note about the file of the registry covers this
    if (!is.null(cf) && !(is.na(x$conf.file) && own.conf)) findBackendProblems(cf, "new registries", x$commands)
  )
  if (is.null(reg)) {
    return(as.character(problems))
  }

  if (!identical(reg$cluster.functions$name, cf$name)) {
    problems = c(problems, findBackendProblems(reg$cluster.functions, "the current registry", x$commands))
  }

  differs = if (!is.null(cf) && !own.conf) findRegistryDifferences(x, cf, reg)
  as.character(c(
    problems,
    if (own.conf) findConfProblem(x$registry$conf.file),
    if (length(differs) > 0L) {
      sprintf(
        "The current registry does not match the current configuration (different %s). submitJobs() uses the settings of the registry. %s",
        stri_flatten(differs, ", "),
        if (is.na(x$conf.file)) {
          "Loading the registry again from here would switch it to 'Interactive', because no configuration file is found. Set the argument 'conf.file' of loadRegistry() to avoid this."
        } else {
          sprintf(
            "To apply the configuration file '%s', load the registry again with loadRegistry(file.dir, writeable = TRUE). To use another one, set its argument 'conf.file'.",
            x$conf.file
          )
        }
      )
    },
    if (!fs::dir_exists(reg$file.dir)) {
      sprintf("The directory of the current registry does not exist: '%s'.", reg$file.dir)
    } else if (isTempRegistryOnScheduler(reg)) {
      "The current registry is in tempdir(), which compute nodes usually cannot access, so jobs will likely expire. Use a 'file.dir' on a file system shared with the nodes."
    }
  ))
}

findRegistryDifferences = function(x, cf, reg) {
  reg.cf = reg$cluster.functions
  sorted = function(x) if (length(x) == 0L) list() else x[order(names(x))]
  same.arg = function(name) identical(getConstructorArg(reg.cf, name), getConstructorArg(cf, name))
  same.backend = identical(reg.cf$name, cf$name)
  # older versions did not record the paths
  same.file = is.null(reg$conf.file) || identical(realPath(x$registry$conf.file), realPath(x$conf.file))
  same.template = is.null(reg.cf$template) || identical(x$registry$template, x$template)

  differs = c(
    "configuration file" = !same.file,
    "backend" = !same.backend,
    "template" = !same.template,
    # the template is read when the cluster functions are created
    "template content" = same.backend && same.template && !same.arg("template"),
    "nodename" = same.backend && !same.arg("nodename"),
    "default resources" = !identical(sorted(reg$default.resources), sorted(x$resources), ignore.environment = TRUE),
    "number of parallel jobs" = !identical(x$registry$workers, x$workers)
  )
  names(differs)[differs]
}

findBackendProblems = function(cf, who, commands) {
  available = chintersect(names(commands), c("sbatch", "bsub", "qsub"))
  is.local = cf$name %chin% local.backends
  submit = scheduler.commands[[cf$name]]$submit
  nodename = getConstructorArg(cf, "nodename")
  c(
    if (is.local && length(available) > 0L) {
      sprintf(
        "The scheduler command '%s' is available, but jobs of %s run on this machine (%s) and not on the cluster.",
        available[1L],
        who,
        cf$name
      )
    },
    if (!is.null(submit) && submit %chnin% names(commands) && isLocalHost(nodename)) {
      sprintf("The backend of %s is %s, but its command '%s' is not available on this machine.", who, cf$name, submit)
    }
  )
}

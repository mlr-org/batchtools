#' @title Probe the Setup of batchtools with a Small Job
#'
#' @description
#' Submits one small job the same way as your own jobs, waits for it, and reports whether it ran.
#'
#' @param resources (named `list()`)\cr
#'   Computational resources for the job, see [submitJobs()].
#' @param timeout (`numeric(1)`)\cr
#'   Seconds to wait for the job.
#' @param pending (`character(1)`)\cr
#'   What to do with a job of an earlier call which has not finished yet.
#' @param reg ([Registry])\cr
#'   Registry whose settings are used.
#' @return List of class \dQuote{SetupProbe}.
#' @family debug
#' @export
probeSetup = function(resources = list(), timeout = 300, pending = "continue", reg = NULL) {
  assertList(resources, names = "strict")
  assertNumber(timeout, lower = 0)
  assertChoice(pending, c("continue", "restart", "cancel"))
  verbose = getOption("batchtools.verbose", TRUE)
  local_options(list(batchtools.verbose = FALSE, batchtools.progress = FALSE))
  # creating and saving a registry draws random numbers
  with_preserve_seed(runProbe(resources, timeout, pending, reg, verbose))
}

runProbe = function(resources, timeout, pending, reg, verbose) {
  dir = probeDir(reg)
  settings = getProbeSettings(reg)
  x = list(
    status = "failed",
    backend = settings$cluster.functions$name %??% NA_character_,
    workers = if (is.na(settings$error)) getWorkers(settings$cluster.functions),
    conf.file = settings$conf.file,
    resources = insert(as.list(settings$default.resources), resources),
    batch.id = NA_character_,
    steps = c(Configuration = if (is.na(settings$error)) pathOrNone(settings$conf.file) else "failed"),
    problems = settings$problems,
    notes = character(0L),
    log = NULL,
    job = NULL,
    file.dir = NA_character_
  )
  finish = function(...) {
    new = list(...)
    for (nn in c("steps", "problems", "notes")) {
      new[[nn]] = c(x[[nn]], new[[nn]])
    }
    x[names(new)] = new
    setClasses(x, "SetupProbe")
  }

  if (!is.na(settings$error)) {
    return(finish())
  }

  if (fs::dir_exists(dir)) {
    deleteProbeDir(dir)
  }
  ok = try(createProbeDir(dir), silent = TRUE)
  if (is.error(ok)) {
    return(finish(
      problems = sprintf("The folder '%s' cannot be created: %s", dir, conditionMessage(attr(ok, "condition")))
    ))
  }

  probe = makeProbeRegistry(dir, settings)
  # the only warning is about a temporary directory, which the result of the job answers
  submitted = try(suppressWarnings(submitJobs(resources = resources, reg = probe)), silent = TRUE)
  if (is.error(submitted)) {
    return(finish(
      steps = c(Submitted = "no"),
      problems = sprintf(
        "The job could not be submitted: %s\nResources: %s",
        conditionMessage(attr(submitted, "condition")),
        formatResources(x$resources)
      ),
      file.dir = dir
    ))
  }
  state = waitForProbe(probe, Sys.time() + timeout)
  res = explainProbe(state, x$backend, dir)
  if (res$status == "ok") {
    deleteProbeDir(dir)
  } else {
    res$file.dir = dir
  }
  do.call(finish, c(res, list(batch.id = state$batch.id, log = state$log, job = state$result)))
}

probeDir = function(reg) {
  as.character(fs::path_abs(fs::path(getwd(), ".batchtools-test")))
}

createProbeDir = function(dir) {
  fs::dir_create(dir)
  writeLines("*", fs::path(dir, ".gitignore"))
}

deleteProbeDir = function(dir) {
  fs::dir_delete(dir)
}

# what a new registry would use
getProbeSettings = function(reg) {
  found = lookupConfFile()
  conf = readNewConf(found$file)
  settings = list(
    conf.file = as.character(found$file),
    error = NA_character_,
    problems = unreadableConfMessage(as.character(found$unreadable), found$file)
  )
  if (inherits(conf, "error")) {
    settings$error = conditionMessage(conf)
    settings$problems = c(
      settings$problems,
      sprintf(
        "The configuration file '%s' cannot be loaded, so no job was submitted: %s. See sitrep() for details.",
        settings$conf.file,
        stri_trim_right(settings$error, "[^.\\p{White_Space}]")
      )
    )
    return(settings)
  }
  c(settings, copyProbeSettings(conf))
}

copyProbeSettings = function(from) {
  fields = c(
    "cluster.functions",
    "default.resources",
    "max.concurrent.jobs",
    "work.dir",
    "packages",
    "namespaces",
    "source",
    "load"
  )
  filterNull(mget(fields, envir = from, ifnotfound = list(NULL)))
}

makeProbeRegistry = function(dir, settings) {
  # the configuration file is not run a second time
  reg = makeRegistry(fs::path(dir, "registry"), conf.file = NA_character_, make.default = FALSE, seed = 1L)
  # set afterwards, so that packages and source files are only loaded by the job
  list2env(settings[setdiff(names(settings), c("conf.file", "error", "problems"))], reg)
  batchMap(probeJob, 1L, reg = reg)
  reg
}

probeJob = function(i) {
  list(
    node = Sys.info()[["nodename"]],
    R = as.character(getRversion()),
    batchtools = as.character(utils::packageVersion("batchtools")),
    lib.paths = .libPaths()
  )
}
# does not depend on the version of batchtools on the node
environment(probeJob) = baseenv()

waitForProbe = function(reg, deadline) {
  assertRegistry(reg, sync = TRUE)
  getProbeState(reg)
}

getProbeState = function(reg) {
  tab = reg$status[1L]
  log.file = getLogFiles(reg, 1L)
  result = if (!is.na(tab$done) && is.na(tab$error)) try(readRDS(getResultFiles(reg, 1L)), silent = TRUE)
  list(
    status = if (is.na(tab$done)) {
      "expired"
    } else if (is.na(tab$error)) {
      "done"
    } else {
      "error"
    },
    batch.id = tab$batch.id,
    error = tab$error,
    # the clocks of the machines can differ
    seconds = max(tab$started - tab$submitted, 0),
    log = if (!is.na(log.file) && fs::file_exists(log.file)) readLines(log.file, warn = FALSE),
    result = if (!is.error(result)) result
  )
}

# only looks at its arguments
explainProbe = function(state, backend, dir) {
  started = if (is.na(state$seconds)) "yes" else sprintf("yes, after %s", formatSeconds(state$seconds))
  if (!is.null(state$result)) {
    started = sprintf("%s on '%s'", started, state$result$node)
  }
  # printed by batchtools at the very beginning
  has.bt = any(stri_detect_fixed(state$log, "[bt"))
  steps = function(started, finished) {
    c(Submitted = sprintf("yes, job %s", state$batch.id), Started = started, Finished = finished)
  }

  switch(
    state$status,
    queued = list(status = "pending", steps = steps("not yet, still in the queue", "not yet")),
    running = list(status = "pending", steps = steps("yes", "not yet")),
    expired = list(
      status = "failed",
      steps = steps(if (has.bt) "yes" else "unknown", "no"),
      problems = explainExpired(state$log, has.bt, backend, dir)
    ),
    error = list(
      status = "failed",
      steps = steps(started, "with an error"),
      problems = sprintf("The job ran, but stopped with an error: %s", state$error)
    ),
    done = if (is.null(state$result)) {
      list(
        status = "failed",
        steps = steps(started, "yes, but without a result"),
        problems = sprintf("The job finished, but its result did not arrive in the folder '%s'.", dir)
      )
    } else {
      list(status = "ok", steps = steps(started, "yes"), notes = compareVersions(state$result))
    }
  )
}

# the job is gone and did not report back
explainExpired = function(log, has.bt, backend, dir) {
  if (is.null(log)) {
    return(sprintf(
      "The job is gone and left no log file, so its node probably cannot access the folder '%s'. Registries must be on a file system which is shared with the nodes.",
      dir
    ))
  }
  found = function(pattern) any(stri_detect_regex(log, pattern, case_insensitive = TRUE))

  if (!has.bt && found("\\bR(script)?(\\.exe)?['\"]?: .*(not found|no such file)")) {
    return(
      "R was not found on the node. The template probably has to make it available first, e.g. with 'module load R'."
    )
  }
  if (!has.bt && found("there is no package called .batchtools")) {
    return(
      "R was found on the node, but batchtools is not installed there, or in a library which R does not use on the node. Compare the output of .libPaths() here and in a job."
    )
  }
  if (found("due to time limit|TERM_RUNLIMIT|walltime .*exceeded")) {
    return("The job reached its walltime before it was finished. Request more with the resource 'walltime'.")
  }
  if (found("\\bkilled\\b|oom.kill|out of memory|TERM_MEMLIMIT")) {
    return("The job was killed, probably because it needed more memory than requested. See the end of its log.")
  }
  if (!has.bt) {
    return(sprintf(
      "The job stopped before R started batchtools, probably because of a command in the template for '%s'. See the end of its log.",
      backend
    ))
  }
  "The job started, but was stopped before it was finished. See the end of its log for the reason."
}

compareVersions = function(result) {
  minor = function(x) stri_extract_first_regex(x, "^[0-9]+\\.[0-9]+")
  here = c(R = as.character(getRversion()), batchtools = as.character(packageVersion("batchtools")))
  differs = c(R = minor(result$R) != minor(here[["R"]]), batchtools = result$batchtools != here[["batchtools"]])
  sprintf(
    "The node uses another version of %s: %s instead of %s.",
    names(here)[differs],
    unlist(result[names(here)])[differs],
    here[differs]
  )
}

formatSeconds = function(x) {
  sprintf("%i second%s", as.integer(round(x)), if (round(x) == 1) "" else "s")
}

pathOrNone = function(x) {
  if (is.na(x)) "none found" else x
}

#' @export
print.SetupProbe = function(x, ...) {
  catf("Probe of the setup: %s", x$status)
  catf("  %-13s: %s", "Backend", if (is.na(x$backend)) "-" else formatBackend(x$backend, x$workers))
  for (nn in names(x$steps)) {
    catf("  %-13s: %s", nn, x$steps[[nn]])
  }
  if (length(x$notes) > 0L) {
    printMessages("Notes", x$notes)
  }
  if (length(x$problems) > 0L) {
    printMessages("Problems", x$problems)
  }
  if (x$status == "failed" && length(x$log) > 0L) {
    catf("End of the log")
    catf("  %s", tail(x$log, 5L))
  }
  if (!is.na(x$file.dir)) {
    catf("Files are kept in '%s'", x$file.dir)
  }
  invisible(x)
}

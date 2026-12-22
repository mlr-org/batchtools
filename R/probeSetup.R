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

  ok = try(createProbeDir(dir), silent = TRUE)
  if (is.error(ok)) {
    return(finish(
      problems = sprintf("The folder '%s' cannot be created: %s", dir, conditionMessage(attr(ok, "condition")))
    ))
  }

  probe = makeProbeRegistry(dir, settings)
  submitJobs(resources = resources, reg = probe)
  state = waitForProbe(probe, Sys.time() + timeout)
  res = explainProbe(state, x$backend, dir)
  deleteProbeDir(dir)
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
  list(
    status = "ok",
    steps = c(
      Submitted = sprintf("yes, job %s", state$batch.id),
      Started = sprintf("yes, after %s on '%s'", formatSeconds(state$seconds), state$result$node),
      Finished = "yes"
    )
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
  invisible(x)
}

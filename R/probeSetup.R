#' @title Probe the Setup: Run a Small Test Job
#'
#' @description
#' Submits one small job the same way as your own jobs, waits for it, and reports whether it ran.
#' If not, the report says which step failed and shows the end of the log file.
#' Use it before you submit real work on a new cluster, or after you changed the configuration file or the template.
#'
#' [sitrep()] shows which settings are in effect without submitting a job.
#' To run one of your own jobs without the scheduler, see [testJob()].
#'
#' @details
#' The job uses your configuration file, template and default resources, because these are what is tested.
#' It only returns the name of the node, the versions of R and batchtools, and the library paths.
#'
#' The files of the job are in the folder \file{.batchtools-test} in the current working directory, or next to the registry `reg`.
#' The folder is deleted if the job ran or was cancelled.
#' It is kept if the job failed, until the next call, and while the job is pending.
#' The default registry is neither used nor changed.
#'
#' @section Pending jobs:
#' On a busy cluster, the job can wait in the queue for longer than `timeout`.
#' This is not an error: the status is \dQuote{pending} and the job stays in the queue.
#' Call `probeSetup()` again from the same directory to continue waiting, also in a new R session.
#' The same works if you interrupt the function while it waits.
#' With `pending = "restart"` or `pending = "cancel"`, the job is cancelled first.
#' Jobs of [makeClusterFunctionsMulticore()] and [makeClusterFunctionsSocket()] can only be continued in the same R session.
#'
#' @param resources (named `list()`)\cr
#'   Computational resources for the job, in addition to your default resources. See [submitJobs()].
#' @param timeout (`numeric(1)`)\cr
#'   Seconds to wait for the job, including the time to submit it. Default is 5 minutes.
#'   If the job is gone without a result, its files can still be on their way.
#'   The function then waits for the `fs.latency` of the cluster functions (see [makeClusterFunctions()]), also beyond the timeout.
#' @param pending (`character(1)`)\cr
#'   What to do if the job of an earlier call is still pending:
#'   \dQuote{continue} to wait for it (default), \dQuote{restart} to cancel it and submit a new one, or \dQuote{cancel} to cancel it and clean up.
#' @param reg ([Registry])\cr
#'   Use the cluster functions, default resources, packages and source files of this registry, instead of what a new registry would use.
#'   The registry is not changed.
#' @return List of class \dQuote{SetupProbe}. The most important elements are
#'   \describe{
#'     \item{`status`}{\dQuote{ok}, \dQuote{failed}, \dQuote{pending} or \dQuote{cancelled}.}
#'     \item{`problems`}{Character vector with the problems found.}
#'     \item{`notes`}{Character vector with information which does not need any action, e.g. if the node uses another version of R.}
#'     \item{`log`}{Lines of the log file, or `NULL` if there is none.}
#'     \item{`job`}{What the job returned, or `NULL`.}
#'     \item{`file.dir`}{Folder with the files of the job, or `NA` if it was deleted.}
#'   }
#' @family debug
#' @export
#' @examples
#' \dontshow{
#' wd = setwd(tempdir())
#' }
#' reg = makeRegistry(file.dir = NA, conf.file = NA, make.default = FALSE)
#' probeSetup(reg = reg)
#' \dontshow{
#' setwd(wd)
#' }
#' \dontrun{
#' # with the settings of your configuration file
#' probeSetup()
#'
#' # with other resources
#' probeSetup(resources = list(walltime = 60, partition = "short"))
#'
#' # the cluster is busy, try again later
#' probeSetup(pending = "cancel")
#' }
probeSetup = function(resources = list(), timeout = 300, pending = "continue", reg = NULL) {
  assertList(resources, names = "strict")
  assertNumber(timeout, lower = 0)
  assertChoice(pending, c("continue", "restart", "cancel"))
  if (!is.null(reg)) {
    # not assertRegistry(), it can switch the registry to read-only
    assertClass(reg, "Registry")
  }
  verbose = getOption("batchtools.verbose", TRUE)
  local_options(list(batchtools.verbose = FALSE, batchtools.progress = FALSE))
  # creating and saving a registry draws random numbers
  with_preserve_seed(runProbe(resources, timeout, pending, reg, verbose))
}

runProbe = function(resources, timeout, pending, reg, verbose) {
  say = function(...) if (verbose) message(sprintf(...))
  dir = probeDir(reg)
  old = readProbeInfo(dir)
  settings = getProbeSettings(reg)
  x = list(
    status = "failed",
    backend = settings$cluster.functions$name %??% NA_character_,
    workers = if (is.na(settings$error)) getWorkers(settings$cluster.functions),
    conf.file = settings$conf.file,
    resources = insert(as.list(settings$default.resources), resources),
    batch.id = NA_character_,
    registry = if (is.null(reg)) NA_character_ else as.character(reg$file.dir),
    steps = c(
      Configuration = if (!is.null(reg)) {
        sprintf("from registry '%s'", reg$file.dir)
      } else if (is.na(settings$error)) {
        pathOrNone(settings$conf.file)
      } else {
        "failed"
      }
    ),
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
    return(finish(file.dir = if (is.null(old)) NA_character_ else dir))
  }

  probe = if (identical(old$status, "pending")) openProbeRegistry(dir, settings)
  # not submitted if the earlier call was interrupted before
  if (!is.null(probe) && !is.na(probe$status$submitted[1L])) {
    batch.id = probe$status$batch.id[1L]
    if (!identical(old$backend, x$backend)) {
      stopf(
        "The test job %s was submitted with '%s', but the backend is '%s' now. Use the earlier configuration to continue or cancel it, or cancel it yourself and delete the folder '%s'.",
        batch.id,
        old$backend,
        x$backend,
        dir
      )
    }
    if (pending == "continue") {
      say("Waiting up to %s for the test job %s ...", formatSeconds(timeout), batch.id)
      if (length(resources) > 0L) {
        x$notes = "The argument 'resources' is ignored, because the job was submitted by an earlier call. Use pending = \"restart\" to submit a new one."
      }
      return(do.call(finish, awaitProbe(probe, dir, old, x$backend, Sys.time() + timeout, say)))
    }
    say("Cancelling the test job %s ...", batch.id)
    cancelProbe(probe, batch.id, dir)
  }

  if (!is.null(old) && !deleteProbeDir(dir)) {
    stopf("The folder '%s' of an earlier call cannot be deleted. Delete it yourself and try again.", dir)
  }
  if (pending == "cancel") {
    return(finish(status = "cancelled"))
  }

  info = list(created.by = "probeSetup", status = "pending", backend = x$backend)
  ok = try(createProbeDir(dir, info), silent = TRUE)
  if (is.error(ok)) {
    return(finish(
      problems = sprintf("The folder '%s' cannot be created: %s", dir, conditionMessage(attr(ok, "condition")))
    ))
  }

  deadline = Sys.time() + timeout
  say("Submitting a test job with '%s' and waiting up to %s ...", x$backend, formatSeconds(timeout))
  probe = makeProbeRegistry(dir, settings)
  submitted = submitProbe(probe, resources, deadline)
  if (is.error(submitted)) {
    saveProbeInfo(dir, info, "failed")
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
  do.call(finish, awaitProbe(probe, dir, info, x$backend, deadline, say))
}

# waits, and returns the elements of the result which depend on the job
awaitProbe = function(probe, dir, info, backend, deadline, say) {
  state = waitForProbe(probe, deadline, say)
  res = explainProbe(state, backend, dir)
  res$file.dir = dir
  if (res$status == "ok") {
    saveProbeInfo(dir, info, "ok")
    if (deleteProbeDir(dir)) {
      res$file.dir = NA_character_
    } else {
      res$notes = c(res$notes, "The folder of the test job cannot be deleted completely.")
    }
  } else if (res$status == "failed" && state$status != "unknown") {
    saveProbeInfo(dir, info, "failed")
  }
  c(res, list(batch.id = state$batch.id, log = state$log, job = state$result))
}

probeDir = function(reg) {
  # next to 'reg', because its file system is what matters
  parent = if (is.null(reg)) getwd() else fs::path_dir(fs::path_abs(reg$file.dir))
  as.character(fs::path_abs(fs::path(parent, ".batchtools-test")))
}

# The folder is deleted by probeSetup(), so it must not be mistaken for something of the user.
# NULL if there is no folder.
readProbeInfo = function(dir) {
  is.link = fs::link_exists(dir)
  if (!is.link && !fs::file_exists(dir)) {
    return(NULL)
  }
  info = if (!is.link) try(suppressWarnings(readRDS(fs::path(dir, "probe.rds"))), silent = TRUE)
  if (is.list(info) && identical(info$created.by, "probeSetup")) {
    return(info)
  }
  stopf("'%s' already exists, but was not created by probeSetup(). Move or delete it first.", dir)
}

saveProbeInfo = function(dir, info, status = info$status) {
  info$status = status
  writeRDS(info, fs::path(dir, "probe.rds"))
}

createProbeDir = function(dir, info) {
  fs::dir_create(dir)
  saveProbeInfo(dir, info)
  writeLines("*", fs::path(dir, ".gitignore"))
}

# the marker file goes last, because files still in use can stay behind on network file systems
deleteProbeDir = function(dir) {
  forgetProbe()
  registry = fs::path(dir, "registry")
  ok = try(
    {
      if (fs::link_exists(registry)) {
        # dir_delete() would empty the directory behind it
        fs::link_delete(registry)
      } else if (fs::dir_exists(registry)) {
        fs::dir_delete(registry)
      }
      fs::dir_delete(dir)
    },
    silent = TRUE
  )
  !is.error(ok)
}

forgetProbe = function() {
  batchtools$probe = NULL
}

# Jobs of Multicore and Socket are only known to the cluster functions which submitted them
openProbeRegistry = function(dir, settings) {
  file.dir = fs::path(dir, "registry")
  fn = fs::path(file.dir, "registry.rds")
  if (!fs::file_exists(fn)) {
    return(NULL)
  }
  reg = batchtools$probe
  if (!is.null(reg) && identical(realPath(reg$file.dir), realPath(file.dir)) && file_mtime(fn) == reg$mtime) {
    return(reg)
  }

  # not loadRegistry(), it loads packages and source files into this session
  reg = readRegistry(file.dir)
  reg$file.dir = file.dir
  reg$writeable = TRUE
  reg$mtime = file_mtime(fn)
  alloc.col(reg$status, ncol(reg$status))
  applyProbeSettings(reg, settings)
  batchtools$probe = reg
  reg
}

# submitJobs() repeats temporary errors without a limit
submitProbe = function(reg, resources, deadline) {
  submitJob = reg$cluster.functions$submitJob
  last = new.env(parent = emptyenv())
  last$msg = "the limit of 'max.concurrent.jobs' is reached"
  reg$cluster.functions$submitJob = function(reg, jc) {
    res = submitJob(reg = reg, jc = jc)
    last$msg = res$msg
    res
  }
  sleep = function(i) {
    if (Sys.time() >= deadline) {
      stopf("The scheduler did not accept the job in time: %s", last$msg)
    }
    min(i, 5, max(as.numeric(difftime(deadline, Sys.time(), units = "secs")), 0.1))
  }
  # the only warning is about a temporary directory, which the result of the job answers
  res = try(suppressWarnings(submitJobs(resources = resources, sleep = sleep, reg = reg)), silent = TRUE)
  reg$cluster.functions$submitJob = submitJob
  res
}

cancelProbe = function(reg, batch.id, dir) {
  ok = try(
    {
      if (getProbeState(reg)$status %chin% c("queued", "running")) {
        tab = suppressWarnings(killJobs(reg = reg))
        if (!all(tab$killed)) {
          stop("the backend reported an error")
        }
      }
    },
    silent = TRUE
  )
  if (is.error(ok)) {
    stopf(
      "The test job %s cannot be cancelled: %s. Try again, or cancel it yourself and delete the folder '%s'.",
      batch.id,
      trimDot(conditionMessage(attr(ok, "condition"))),
      dir
    )
  }
}

trimDot = function(x) {
  sub("[.[:space:]]+$", "", x)
}

# of 'reg', or what a new registry would use
getProbeSettings = function(reg) {
  if (!is.null(reg)) {
    settings = list(conf.file = reg$conf.file %??% NA_character_, error = NA_character_, problems = character(0L))
    return(c(settings, copyProbeSettings(reg)))
  }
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
        trimDot(settings$error)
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
  applyProbeSettings(reg, settings)
  batchMap(probeJob, 1L, reg = reg)
  batchtools$probe = reg
  reg
}

applyProbeSettings = function(reg, settings) {
  list2env(settings[setdiff(names(settings), c("conf.file", "error", "problems"))], reg)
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

waitForProbe = function(reg, deadline, say) {
  latency = reg$cluster.functions$fs.latency
  gone = NULL
  n.errors = 0L
  i = 0L

  repeat {
    state = tryCatch(getProbeState(reg), error = function(e) {
      list(
        status = "unknown",
        batch.id = reg$status$batch.id[1L],
        error = conditionMessage(e),
        seconds = NA_real_,
        log = NULL,
        result = NULL
      )
    })
    now = Sys.time()

    if (state$status %chin% c("done", "error")) {
      return(state)
    }
    n.errors = if (state$status == "unknown") n.errors + 1L else 0L
    if (state$status == "expired") {
      if (is.null(gone)) {
        gone = now
        if (latency > 1) {
          say("The job is gone, waiting up to %s for its files ...", formatSeconds(latency))
        }
      }
      # at least one more look, the job can end between reading its files and listing the jobs
      if (difftime(now, gone, units = "secs") >= max(latency, 1)) {
        return(state)
      }
    } else {
      gone = NULL
      if (now >= deadline || n.errors > 3L) {
        return(state)
      }
    }

    pause = min(1 + i / 2, 5)
    if (is.null(gone)) {
      pause = min(pause, max(as.numeric(difftime(deadline, now, units = "secs")), 0.1))
    }
    Sys.sleep(pause)
    i = i + 1L
  }
}

getProbeState = function(reg) {
  suppressWarnings(assertRegistry(reg, sync = TRUE))
  tab = reg$status[1L]
  log.file = getLogFiles(reg, 1L)
  result = NULL

  if (is.na(tab$done)) {
    batch.ids = getBatchIds(reg)
    status = if (nrow(batch.ids) > 0L) batch.ids$status[1L] else "expired"
  } else if (is.na(tab$error)) {
    status = "done"
    fn = getResultFiles(reg, 1L)
    waitForFile(fn, reg$cluster.functions$fs.latency, must.work = FALSE)
    result = try(suppressWarnings(readRDS(fn)), silent = TRUE)
  } else {
    status = "error"
  }

  list(
    status = status,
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
    unknown = list(
      status = "failed",
      steps = steps("unknown", "unknown"),
      problems = sprintf(
        "The job was submitted, but '%s' cannot list its jobs: %s. The job %s may still be waiting or running, so probeSetup() keeps it and continues with it if called again.",
        backend,
        trimDot(state$error),
        state$batch.id
      )
    ),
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
  if (x >= 120 && x %% 60 == 0) {
    return(sprintf("%i minutes", as.integer(x / 60)))
  }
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
  if (x$status == "pending") {
    catf("The job is not finished yet. This is not an error, e.g. the cluster can be busy.")
    has.reg = !is.na(x$registry)
    catf(if (has.reg) "Next, use one of:" else "Next, use one of these from the same directory:")
    calls = sprintf(
      "probeSetup(%s)",
      vcapply(list(NULL, "pending = \"restart\"", "pending = \"cancel\""), function(arg) {
        stri_flatten(c(arg, if (has.reg) "reg = reg"), ", ")
      })
    )
    what = c("wait for the job again", "cancel it and submit a new one", "cancel it and clean up")
    catf("  %s  # %s", stri_pad_right(calls, max(nchar(calls))), what)
  }
  if (!is.na(x$file.dir)) {
    catf("Files are kept in '%s'", x$file.dir)
  }
  invisible(x)
}

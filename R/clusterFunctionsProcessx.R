#' @title ClusterFunctions for Local Background Processes
#'
#' @description
#' Each job collection runs in a fresh \code{Rscript} process on the local machine, started with \pkg{processx}.
#' The processes are detached from the R session (own session and process group), so they keep running if the session is closed or crashes.
#' This makes the backend a local alternative to \code{\link{makeClusterFunctionsSSH}} with a \code{\link{Worker}} on \dQuote{localhost}.
#'
#' At most \code{ncpus} jobs of the registry run at the same time.
#' If this limit is reached, \code{\link{submitJobs}} waits until a job has finished.
#'
#' Each job process and all processes it starts, e.g. via \code{\link[parallel]{mclapply}}, carry a unique environment variable.
#' \code{\link{killJobs}} uses it to find and terminate the whole process tree, even from a new R session, and a process which later reuses the PID is never affected.
#' Processes that clear their environment escape this mechanism.
#'
#' The jobs see the library paths of the submitting session, passed via the environment variable \env{R_LIBS}.
#'
#' On Unix-like systems, the job runs inside a small \code{sh} wrapper which appends the exit status of the R process to the log file once it terminates, e.g.
#' \dQuote{### [bt]: R process was killed by signal 9 (KILL)}.
#' This line is shown by \code{\link{getLog}} and helps to tell a crash or an out-of-memory kill (status \dQuote{expired}) apart from other causes.
#' Jobs terminated via \code{\link{killJobs}} get no such line.
#' On Windows, the exit status is not recorded.
#'
#' Requires the package \pkg{processx}.
#'
#' @param ncpus [\code{integer(1)}]\cr
#'   Maximum number of jobs of the registry to run concurrently.
#'   Default is to use all logical cores. The total number of cores "available" can be set via the option \code{mc.cores}
#'   and defaults to the heuristic implemented in \code{\link[parallel]{detectCores}}.
#' @inheritParams makeClusterFunctions
#' @return [\code{\link{ClusterFunctions}}].
#' @family ClusterFunctions
#' @template cf-background
#' @export
#' @examples
#' \dontrun{
#' # run at most 4 jobs at the same time on the local machine
#' makeClusterFunctionsProcessx(ncpus = 4)
#' }
makeClusterFunctionsProcessx = function(ncpus = NA_integer_, fs.latency = 0) {
  if (!requireNamespace("processx", quietly = TRUE)) {
    stop("Package 'processx' is required for makeClusterFunctionsProcessx")
  }
  assertCount(ncpus, positive = TRUE, na.ok = TRUE)
  if (is.na(ncpus)) {
    ncpus = max(as.numeric(getOption("mc.cores")), parallel::detectCores(), 1L, na.rm = TRUE)
    info("Auto-detected %i CPUs", ncpus)
  }
  ncpus = asCount(ncpus, positive = TRUE)

  # a terminated batch id never comes back, so it is checked at most once after it ended
  finished = new.env(hash = TRUE, parent = emptyenv())

  listRunning = function(reg) {
    submitted = done = batch.id = NULL
    batch.ids = reg$status[!is.na(submitted) & is.na(done) & !is.na(batch.id), unique(batch.id)]
    batch.ids = batch.ids[!vlapply(batch.ids, exists, envir = finished, inherits = FALSE)]
    running = vlapply(batch.ids, isRunningProcessx)
    for (x in batch.ids[!running]) {
      assign(x, TRUE, envir = finished)
    }
    batch.ids[running]
  }

  submitJob = function(reg, jc) {
    assertRegistry(reg, writeable = TRUE)
    assertClass(jc, "JobCollection")

    n.running = length(listRunning(reg))
    if (n.running >= ncpus) {
      return(makeSubmitJobResult(
        status = 1L,
        batch.id = NA_character_,
        msg = sprintf("Busy: %i jobs running", n.running)
      ))
    }

    batch.id = try(startProcessx(jc), silent = TRUE)
    if (is.error(batch.id)) {
      return(makeSubmitJobResult(
        status = 101L,
        batch.id = NA_character_,
        msg = sprintf("Submit failed: %s", as.character(batch.id))
      ))
    }
    makeSubmitJobResult(status = 0L, batch.id = batch.id)
  }

  killJob = function(reg, batch.id) {
    assertRegistry(reg, writeable = TRUE)
    assertString(batch.id)
    marker = parseProcessxBatchId(batch.id)$marker
    ps::ps_kill(ps::ps_find_tree(marker))
    left = ps::ps_find_tree(marker)
    if (length(left) > 0L) {
      stopf("Failed to kill %i processes of job '%s'", length(left), batch.id)
    }
    TRUE
  }

  listJobsRunning = function(reg) {
    assertRegistry(reg, writeable = FALSE)
    listRunning(reg)
  }

  makeClusterFunctions(
    name = "Processx",
    submitJob = submitJob,
    killJob = killJob,
    listJobsRunning = listJobsRunning,
    store.job.collection = TRUE,
    fs.latency = fs.latency
  )
}

# Appends the exit status of R to the log, 128 + n is the shell convention for "killed by signal n"
processx_wrapper = '"$1" -e "batchtools::doJobCollection(commandArgs(TRUE)[1L])" "$2" >"$3" 2>&1
s=$?
if [ "$s" -gt 128 ]; then
  m="was killed by signal $((s - 128)) ($(kill -l "$((s - 128))"))"
else
  m="exited with status $s"
fi
printf "\\n### [bt]: R process %s\\n" "$m" >>"$3"
exit "$s"'

startProcessx = function(jc) {
  # ps::ps_find_tree() expects "<name>_<creation time>_..." and only scans processes created after that time
  marker = sprintf("BATCHTOOLS_%i_%s", as.integer(Sys.time()), jc$job.hash)
  # Library paths set at runtime (.libPaths(), renv) would otherwise be lost in the new process
  env = c("current", stats::setNames(c("YES", paste(.libPaths(), collapse = .Platform$path.sep)), c(marker, "R_LIBS")))

  if (testOS("windows")) {
    p = processx::process$new(
      Rscript(),
      c("-e", "batchtools::doJobCollection(commandArgs(TRUE)[1L])", jc$uri),
      stdout = jc$log.file,
      stderr = "2>&1",
      env = env,
      cleanup = FALSE,
      cleanup_tree = FALSE,
      supervise = FALSE
    )
  } else {
    p = processx::process$new(
      "/bin/sh",
      c("-c", processx_wrapper, "sh", Rscript(), jc$uri, jc$log.file),
      env = env,
      cleanup = FALSE,
      cleanup_tree = FALSE,
      supervise = FALSE
    )
  }
  sprintf("%i#%s", p$get_pid(), marker)
}

parseProcessxBatchId = function(batch.id) {
  parts = stri_split_fixed(batch.id, "#", n = 2L)[[1L]]
  if (length(parts) != 2L || !stri_startswith_fixed(parts[2L], "BATCHTOOLS_")) {
    stopf("Invalid batch id for ClusterFunctionsProcessx: '%s'", batch.id)
  }
  list(pid = as.integer(parts[1L]), marker = parts[2L])
}

# The marker in the environment proves the identity, a recycled PID lacks it
isRunningProcessx = function(batch.id) {
  x = try(parseProcessxBatchId(batch.id), silent = TRUE)
  if (is.error(x)) {
    return(FALSE)
  }
  tryCatch(
    {
      p = ps::ps_handle(x$pid)
      ps::ps_status(p) != "zombie" && sprintf("%s=YES", x$marker) %chin% ps::ps_environ_raw(p)
    },
    error = function(e) FALSE
  )
}

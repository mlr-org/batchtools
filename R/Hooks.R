#' @title Trigger Evaluation of Custom Function
#'
#' @description
#' Hooks allow triggering function calls on specific events.
#' They can be specified via the [ClusterFunctions] and are triggered on the following events:
#' \describe{
#'   \item{`pre.sync`}{`function(reg, fns, ...)`: Run before synchronizing the registry on the master. `fns` is the character vector of paths to the update files.}
#'   \item{`post.sync`}{`function(reg, updates, ...)`: Run after synchronizing the registry on the master. `updates` is the data.table of processed updates.}
#'   \item{`pre.submit.job`}{`function(reg, ...)`: Run before a job is successfully submitted to the scheduler on the master.}
#'   \item{`post.submit.job`}{`function(reg, ...)`: Run after a job is successfully submitted to the scheduler on the master.}
#'   \item{`pre.submit`}{`function(reg, ...)`: Run before any job is submitted to the scheduler.}
#'   \item{`post.submit`}{`function(reg, ...)`: Run after jobs are submitted to the scheduler.}
#'   \item{`pre.do.collection`}{`function(reg, reader, ...)`: Run before starting the job collection on the slave.
#'     `reader` is an internal cache object.}
#'   \item{`post.do.collection`}{`function(reg, updates, reader, ...)`: Run after all jobs in the chunk are terminated on the slave.
#'     `updates` is a [data.table::data.table()] of updates which will be merged with the [Registry] by the master.
#'     `reader` is an internal cache object.}
#'   \item{`pre.kill`}{`function(reg, ids, ...)`: Run before any job is killed.}
#'   \item{`post.kill`}{`function(reg, ids, ...)`: Run after jobs are killed. `ids` is the return value of [killJobs()].}
#' }
#'
#' @param obj ([Registry] | [JobCollection])\cr
#'  Registry which contains the [ClusterFunctions] with element \dQuote{hooks}
#'  or a [JobCollection] which holds the subset of functions which are executed
#'  remotely.
#' @param hook (`character(1)`)\cr
#'  ID of the hook as string.
#' @param ... (ANY)\cr
#'  Additional arguments passed to the function referenced by `hook`.
#'  See description.
#' @return Return value of the called function, or `NULL` if there is no hook
#'  with the specified ID.
#' @aliases Hooks Hook
#' @export
runHook = function(obj, hook, ...) {
  UseMethod("runHook")
}

#' @export
runHook.Registry = function(obj, hook, ...) {
  f = obj$cluster.functions$hooks[[hook]]
  if (is.null(f)) {
    return(NULL)
  }
  "!DEBUG [runHook]: Running hook '`hook`'"
  f(obj, ...)
}

#' @export
runHook.JobCollection = function(obj, hook, ...) {
  f = obj$hooks[[hook]]
  if (is.null(f)) {
    return(NULL)
  }
  "!DEBUG [runHook]: Running hook '`hook`'"
  f(obj, ...)
}

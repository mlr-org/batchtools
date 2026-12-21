#' @title ClusterFunctions for Sequential Execution in the Running R Session
#'
#' @description
#' All jobs are executed sequentially using the current R process in which [submitJobs()] is called.
#' Thus, `submitJob` blocks the session until the job has finished.
#' The main use of this `ClusterFunctions` implementation is to test and debug programs on a local computer.
#'
#' Listing jobs returns an empty vector (as no jobs can be running when you call this)
#' and `killJob` is not implemented for the same reasons.
#'
#' @param external (`logical(1)`)\cr
#'   If set to `TRUE`, jobs are started in a fresh R session instead of the currently active one,
#'   but the session still waits for their termination.
#'   Default is `FALSE`.
#' @param write.logs (`logical(1)`)\cr
#'   Sink the output to log files. Turning logging off can increase the speed of
#'   calculations but makes it very difficult to debug.
#'   Default is `TRUE`.
#' @inheritParams makeClusterFunctions
#' @return ([ClusterFunctions]).
#' @family ClusterFunctions
#' @template cf-session
#' @export
makeClusterFunctionsInteractive = function(external = FALSE, write.logs = TRUE, fs.latency = 0) {
  assertFlag(external)
  assertFlag(write.logs)

  submitJob = function(reg, jc) {
    assertRegistry(reg, writeable = TRUE)
    assertClass(jc, "JobCollection")
    if (external) {
      runOSCommand(Rscript(), sprintf("-e \"batchtools::doJobCollection('%s', output = '%s')\"", jc$uri, jc$log.file))
    } else {
      doJobCollection(jc, output = jc$log.file)
    }
    makeSubmitJobResult(status = 0L, batch.id = "cfInteractive")
  }

  makeClusterFunctions(
    name = "Interactive",
    submitJob = submitJob,
    store.job.collection = external,
    fs.latency = fs.latency
  )
}

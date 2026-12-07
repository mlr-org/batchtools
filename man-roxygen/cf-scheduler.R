#' @section Lifetime of jobs:
#' \code{\link{submitJobs}} hands the jobs to the queue of the scheduler, which starts them when resources are free.
#' Once \code{\link{submitJobs}} has returned, the R session can be closed and the jobs keep running.
#' Check on them later from a new session with \code{\link{loadRegistry}}.

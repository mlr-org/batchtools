#' @section Lifetime of jobs:
#' [submitJobs()] hands the jobs to the queue of the scheduler, which starts them when resources are free.
#' Once [submitJobs()] has returned, the R session can be closed and the jobs keep running.
#' Check on them later from a new session with [loadRegistry()].

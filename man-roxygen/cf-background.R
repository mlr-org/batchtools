#' @section Lifetime of jobs:
#' This backend starts jobs as background processes that do not depend on the R session that calls \code{\link{submitJobs}}.
#' There is no queue outside of R, so \code{\link{submitJobs}} only returns after the last job has been started.
#' After that, the R session can be closed and the jobs keep running.
#' Check on them later from a new session with \code{\link{loadRegistry}}.

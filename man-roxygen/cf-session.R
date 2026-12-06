#' @section Lifetime of jobs:
#' This backend runs jobs inside the R session that calls \code{\link{submitJobs}}, or in its child processes.
#' Keep the session open until all jobs have finished, closing it can stop jobs that are still running or waiting.
#' Other backends that do not depend on the R session are listed in the vignette (\code{vignette("batchtools")}).

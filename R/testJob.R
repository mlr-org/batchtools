#' @title Run Jobs Interactively
#'
#' @description
#' Starts a single job on the local machine.
#' To test if jobs run on your cluster at all, see [probeSetup()].
#'
#' @template id
#' @param external (`logical(1)`)\cr
#'  Run the job in an external R session? If `TRUE`, starts a fresh R
#'  session on the local machine to execute the job with [execJob()].
#'  You will not be able to use debug tools like [base::traceback()]
#'  or [base::browser()].
#'
#'  If `external` is set to `FALSE` (default) on the other hand,
#'  `testJob` will execute the job in the current R session and the usual
#'  debugging tools work. However, spotting missing variable declarations (as they
#'  are possibly resolved in the global environment) is impossible.
#'  Same holds for missing package dependency declarations.
#'
#' @template reg
#' @return Returns the result of the job if successful.
#' @export
#' @family debug
#' @examples
#' \dontshow{ batchtools:::example_push_temp(1) }
#' tmp = makeRegistry(file.dir = NA, make.default = FALSE)
#' batchMap(function(x) if (x == 2) xxx else x, 1:2, reg = tmp)
#' testJob(1, reg = tmp)
#' \dontrun{
#' testJob(2, reg = tmp)
#' }
testJob = function(id, external = FALSE, reg = getDefaultRegistry()) {
  assertRegistry(reg)
  assertFlag(external)
  id = convertId(reg, id)

  if (external) {
    td = fs::path_abs(fs::path_temp())
    fn.r = fs::path(td, "batchtools-testJob.R")
    fn.jc = fs::path(td, "batchtools-testJob.jc")
    fn.res = fs::path(td, "batchtools-testJob.rds")

    writeRDS(makeJobCollection(id, reg = reg), file = fn.jc, compress = reg$compress)
    # not brewed: brew evaluates in a child of globalenv(), so user objects like `eval` break it (#275)
    writeLines(
      c(
        "options(warn = 1L)",
        sprintf("Sys.setenv(DEBUGME = %s)", deparse(Sys.getenv("DEBUGME"))),
        "requireNamespace(\"batchtools\", quietly = TRUE)",
        sprintf("jc = force(readRDS(%s))", deparse(as.character(fn.jc))),
        "setwd(jc$work.dir)",
        "batchtools:::loadRegistryDependencies(jc, must.work = TRUE)",
        "res = batchtools::execJob(jc)",
        sprintf("saveRDS(res, file = %s, version = 2L)", deparse(as.character(fn.res))),
        "quit(save = \"no\", status = 0L)"
      ),
      fn.r
    )
    file_remove(fn.res)

    res = runOSCommand(Rscript(), fn.r)

    writeLines(res$output)
    if (res$exit.code == 0L && file.exists(fn.res)) {
      return(readRDS(fn.res))
    }
    stopf("testJob() failed for job with id=%i. To properly debug, re-run with external=FALSE", id$job.id)
  } else {
    with_dir(reg$work.dir, {
      loadRegistryDependencies(reg, must.work = TRUE)
      execJob(job = makeJob(id, reg = reg))
    })
  }
}

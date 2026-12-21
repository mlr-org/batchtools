#' @title Reduce Operation for Batch Systems
#'
#' @description
#' A parallel and asynchronous [base::Reduce()] for batch systems.
#' Note that this function only defines the computational jobs.
#' Each job reduces a certain number of elements on one slave.
#' The actual computation is started with [submitJobs()].
#' Results and partial results can be collected with [reduceResultsList()], [reduceResults()] or
#' [loadResult()].
#'
#' @param fun (`function(aggr, x, ...)`)\cr
#'   Function to reduce `xs` with.
#' @param xs (`vector`)\cr
#'   Vector to reduce.
#' @param init (ANY)\cr
#'   Initial object for reducing. See [base::Reduce()].
#' @param chunks (`integer(length(xs))`)\cr
#'   Group for each element of `xs`. Can be generated with [chunk()].
#' @param more.args (`list`)\cr
#'   A list of additional arguments passed to `fun`.
#' @template reg
#' @return ([data.table::data.table()]) with ids of added jobs stored in column \dQuote{job.id}.
#' @export
#' @seealso [batchMap()]
#' @examples
#' \dontshow{ batchtools:::example_push_temp(1) }
#' # define function to reduce on slave, we want to sum a vector
#' tmp = makeRegistry(file.dir = NA, make.default = FALSE)
#' xs = 1:100
#' f = function(aggr, x) aggr + x
#'
#' # sum 5 numbers in each job, i.e. 20 jobs
#' chunks = chunk(xs, chunk.size = 5)
#' batchReduce(fun = f, 1:100, init = 0, chunks = chunks, reg = tmp)
#' submitJobs(reg = tmp)
#' waitForJobs(reg = tmp)
#'
#' # now reduce one final time on master
#' reduceResults(fun = function(aggr, job, res) f(aggr, res), reg = tmp)
batchReduce = function(fun, xs, init = NULL, chunks = seq_along(xs), more.args = list(), reg = getDefaultRegistry()) {
  assertRegistry(reg, class = "Registry", writeable = TRUE)
  if (nrow(reg$defs) > 0L) {
    stop("Registry must be empty")
  }
  assertFunction(fun, c("aggr", "x"))
  assertAtomicVector(xs)
  assertIntegerish(chunks, len = length(xs), any.missing = FALSE, lower = 0L)
  assertList(more.args, names = "strict")

  more.args = c(more.args, list(.fun = fun, .init = init))
  batchMap(batchReduceWrapper, unname(split(xs, chunks)), more.args = more.args, reg = reg)
}

batchReduceWrapper = function(xs.block, .fun, .init, ...) {
  fun = function(aggr, x) .fun(aggr, x, ...)
  Reduce(fun, xs.block, init = .init)
}

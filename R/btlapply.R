#' @title Synchronous Apply Functions
#'
#' @description
#' This is a set of functions acting as counterparts to the sequential popular apply functions in base R:
#' `btlapply` for [base::lapply()] and `btmapply` for [base::mapply()].
#'
#' Internally, jobs are created using [batchMap()] on the provided registry.
#' If no registry is provided, a temporary registry (see argument `file.dir` of [makeRegistry()]) and [batchMap()]
#' will be used.
#' After all jobs are terminated (see [waitForJobs()]), the results are collected and returned as a list.
#'
#' Note that these functions are only suitable for short and fail-safe operations
#' on batch systems. If some jobs fail, you have to retrieve partial results from the
#' registry directory yourself.
#'
#' @param X ([base::vector()])\cr
#'   Vector to apply over.
#' @param fun (`function`)\cr
#'   Function to apply.
#' @param more.args (`list`)\cr
#'   Additional arguments passed to `fun`.
#' @param ... (`ANY`)\cr
#'   Additional arguments passed to `fun` (`btlapply`) or vectors to map over (`btmapply`).
#' @inheritParams submitJobs
#' @param n.chunks (`integer(1)`)\cr
#'   Passed to [chunk()] before [submitJobs()].
#' @param chunk.size (`integer(1)`)\cr
#'   Passed to [chunk()] before [submitJobs()].
#' @template reg
#' @return (`list`) List with the results of the function call.
#' @export
#' @examples
#' \dontshow{ batchtools:::example_push_temp(1) }
#' btlapply(1:3, function(x) x^2)
#' btmapply(function(x, y, z) x + y + z, x = 1:3, y = 1:3, more.args = list(z = 1), simplify = TRUE)
btlapply = function(
  X,
  fun,
  ...,
  resources = list(),
  n.chunks = NULL,
  chunk.size = NULL,
  reg = makeRegistry(file.dir = NA)
) {
  assertVector(X)
  assertFunction(fun)
  assertRegistry(reg, class = "Registry", writeable = TRUE)

  ids = batchMap(fun, X, more.args = list(...), reg = reg)
  if (!is.null(n.chunks) || !is.null(chunk.size)) {
    ids$chunk = chunk(ids$job.id, n.chunks = n.chunks, chunk.size = chunk.size)
  }
  submitJobs(ids = ids, resources = resources, reg = reg)
  waitForJobs(ids = ids, reg = reg)
  reduceResultsList(ids = ids, reg = reg)
}

#' @export
#' @param simplify (`logical(1)`)\cr
#'   Simplify the results using [base::simplify2array()]?
#' @param use.names (`logical(1)`)\cr
#'   Use names of the input to name the output?
#' @rdname btlapply
btmapply = function(
  fun,
  ...,
  more.args = list(),
  simplify = FALSE,
  use.names = TRUE,
  resources = list(),
  n.chunks = NULL,
  chunk.size = NULL,
  reg = makeRegistry(file.dir = NA)
) {
  assertFunction(fun)
  assertFlag(simplify)
  assertFlag(use.names)
  assertRegistry(reg, class = "Registry", writeable = TRUE)

  ids = batchMap(fun, ..., more.args = more.args, reg = reg)
  if (!is.null(n.chunks) || !is.null(chunk.size)) {
    ids$chunk = chunk(ids$job.id, n.chunks = n.chunks, chunk.size = chunk.size)
  }
  submitJobs(ids = ids, resources = resources, reg = reg)
  waitForJobs(ids = ids, reg = reg)
  res = reduceResultsList(ids = ids, reg = reg)

  if (use.names) {
    x = head(list(...), 1L)
    if (length(x) > 0L) {
      x = x[[1L]]
      if (is.null(names(x))) {
        if (is.character(x)) {
          names(res) = x
        }
      } else {
        names(res) = names(x)
      }
    }
  }

  if (simplify) simplify2array(res) else res
}

#' @param ids ([base::data.frame()] or `integer`)\cr
#'   A [base::data.frame()] (or [data.table::data.table()])
#'   with a column named \dQuote{job.id}.
#'   Alternatively, you may also pass a vector of integerish job ids.
#'   If not set, defaults to <%= switch(ids.default, "all" = "all jobs", "none" = "no job", sprintf("the return value of [%s()]", ids.default)) %>.
#'   Invalid ids are ignored.

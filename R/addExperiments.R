#' @title Add Experiments to the Registry
#'
#' @description
#' Adds experiments (parametrized combinations of problems with algorithms) to the registry and thereby defines batch jobs.
#'
#' If multiple problem designs or algorithm designs are provided, they are combined via the Cartesian product.
#' E.g., if you have two problems `p1` and `p2` and three algorithms `a1`, `a2` and `a3`,
#' `addExperiments` creates experiments for all parameters for the combinations `(p1, a1)`, `(p1, a2)`,
#' `(p1, a3)`, `(p2, a1)`, `(p2, a2)` and `(p2, a3)`.
#'
#' @note
#' R's `data.frame` converts character vectors to factors by default in R versions prior to 4.0.0 which frequently resulted in problems using `addExperiments`.
#' Therefore, this function will warn about factor variables if the following conditions hold:
#' \enumerate{
#'   \item R version is < 4.0.0
#'   \item The design is passed as a `data.frame`, not a [data.table::data.table()] or [tibble::tibble()].
#'   \item The option \dQuote{stringsAsFactors} is not set or set to `TRUE`.
#' }
#'
#' @param prob.designs (named list of [base::data.frame()])\cr
#'   Named list of data frames (or [data.table::data.table()]).
#'   The name must match the problem name while the column names correspond to parameters of the problem.
#'   If `NULL`, experiments for all defined problems without any parameters are added.
#' @param algo.designs (named list of [data.table::data.table()] or [base::data.frame()])\cr
#'   Named list of data frames (or [data.table::data.table()]).
#'   The name must match the algorithm name while the column names correspond to parameters of the algorithm.
#'   If `NULL`, experiments for all defined algorithms without any parameters are added.
#' @param repls (`integer()`)\cr
#'   Number of replications for each problem design in `prob.designs` (automatically replicated to
#'   the correct length).
#' @param combine (`character(1)`)\cr
#'   How to combine the rows of a single problem design with the rows of a single algorithm design?
#'   Default is \dQuote{crossprod} which combines each row of the problem design with each row of the algorithm design
#'   in a cross-product fashion. Set to \dQuote{bind} to just [base::cbind()] the tables of
#'   problem and algorithm designs where the shorter table is repeated if necessary.
#' @template expreg
#' @param tags (`character`)\cr
#'   Tags to add to the newly created jobs, see [addJobTags()].
#'   Experiments skipped as duplicates are not tagged.
#'   Default is `character(0)` (no tags).
#' @return ([data.table::data.table()]) with ids of added jobs stored in column \dQuote{job.id}.
#' @export
#' @family Experiment
#' @examples
#' \dontshow{ batchtools:::example_push_temp(1) }
#' tmp = makeExperimentRegistry(file.dir = NA, make.default = FALSE)
#'
#' # add first problem
#' fun = function(job, data, n, mean, sd, ...) rnorm(n, mean = mean, sd = sd)
#' addProblem("rnorm", fun = fun, reg = tmp)
#'
#' # add second problem
#' fun = function(job, data, n, lambda, ...) rexp(n, rate = lambda)
#' addProblem("rexp", fun = fun, reg = tmp)
#'
#' # add first algorithm
#' fun = function(instance, method, ...) if (method == "mean") mean(instance) else median(instance)
#' addAlgorithm("average", fun = fun, reg = tmp)
#'
#' # add second algorithm
#' fun = function(instance, ...) sd(instance)
#' addAlgorithm("deviation", fun = fun, reg = tmp)
#'
#' # define problem and algorithm designs
#' library(data.table)
#' prob.designs = algo.designs = list()
#' prob.designs$rnorm = CJ(n = 100, mean = -1:1, sd = 1:5)
#' prob.designs$rexp = data.table(n = 100, lambda = 1:5)
#' algo.designs$average = data.table(method = c("mean", "median"))
#' algo.designs$deviation = data.table()
#'
#' # add experiments and submit
#' addExperiments(prob.designs, algo.designs, reg = tmp)
#'
#' # check what has been created
#' summarizeExperiments(reg = tmp)
#' unwrap(getJobPars(reg = tmp))
addExperiments = function(
  prob.designs = NULL,
  algo.designs = NULL,
  repls = 1L,
  combine = "crossprod",
  reg = getDefaultRegistry(),
  tags = character(0L)
) {
  convertDesigns = function(type, designs, keywords) {
    check.factors = getRversion() < "4.0.0" && default.stringsAsFactors()

    Map(
      function(id, design) {
        if (check.factors && identical(class(design)[1L], "data.frame")) {
          i = which(vlapply(design, is.factor))
          if (length(i) > 0L) {
            warningf(
              "%s design '%s' passed as 'data.frame' and 'stringsAsFactors' is TRUE. Column(s) '%s' may be encoded as factors accidentally.",
              type,
              id,
              stri_flatten(names(design)[i]),
              "','"
            )
          }
        }
        if (!is.data.table(design)) {
          design = as.data.table(design)
        }
        i = wf(keywords %chin% names(design))
        if (length(i) > 0L) {
          stopf("%s design %s contains reserved keyword '%s'", type, id, keywords[i])
        }
        design
      },
      id = names(designs),
      design = designs
    )
  }

  increment = function(ids, n = 1L) {
    if (length(ids) == 0L) seq_len(n) else max(ids) + seq_len(n)
  }

  assertRegistry(reg, class = "ExperimentRegistry", writeable = TRUE)
  if (is.null(prob.designs)) {
    prob.designs = replicate(length(reg$problems), data.table(), simplify = FALSE)
    names(prob.designs) = reg$problems
  } else {
    assertList(prob.designs, types = "data.frame", names = "named")
    assertSubset(names(prob.designs), reg$problems)
    prob.designs = convertDesigns("Problem", prob.designs, c("job", "data"))
  }
  if (is.null(algo.designs)) {
    algo.designs = replicate(length(reg$algorithms), data.table(), simplify = FALSE)
    names(algo.designs) = reg$algorithms
  } else {
    assertList(algo.designs, types = "data.frame", names = "named")
    assertSubset(names(algo.designs), reg$algorithms)
    algo.designs = convertDesigns("Algorithm", algo.designs, c("job", "data", "instance"))
  }
  repls = asInteger(repls, lower = 1L, any.missing = FALSE)
  repls = rep_len(repls, length(prob.designs))
  assertChoice(combine, c("crossprod", "bind"))
  assertCharacter(tags, any.missing = FALSE, pattern = "^[[:alnum:]_.]+$")

  all.ids = integer(0L)

  for (i in seq_along(prob.designs)) {
    pn = names(prob.designs)[i]
    pd = prob.designs[[i]]
    n.pd = max(nrow(pd), 1L)
    repls_cur = repls[i]

    for (j in seq_along(algo.designs)) {
      an = names(algo.designs)[j]
      ad = algo.designs[[j]]
      n.ad = max(nrow(ad), 1L)

      if (combine == "crossprod") {
        n.jobs = n.pd * n.ad * repls_cur
        info("Adding %i experiments ('%s'[%i] x '%s'[%i] x repls[%i]) ...", n.jobs, pn, n.pd, an, n.ad, repls_cur)
        idx = CJ(.i = seq_len(n.pd), .j = seq_len(n.ad))
      } else {
        recycle = max(n.pd, n.ad)
        n.jobs = recycle * repls_cur
        info("Adding %i experiments (('%s'[%i] | '%s'[%i]) x repls[%i]) ...", n.jobs, pn, n.pd, an, n.ad, repls_cur)
        idx = data.table(.i = rep_len(seq_len(n.pd), recycle), .j = rep_len(seq_len(n.ad), recycle))
      }

      # create temp tab with prob name, algo name and pars as list
      tab = data.table(
        problem = pn,
        algorithm = an,
        prob.pars = if (nrow(pd) > 0L) .mapply(list, pd[idx$.i], list()) else list(list()),
        algo.pars = if (nrow(ad) > 0L) .mapply(list, ad[idx$.j], list()) else list(list())
      )

      # create hash of each row of tab
      tab$pars.hash = calculateHash(tab)

      # merge with already defined experiments to get def.ids
      if (nrow(reg$defs) == 0L) {
        # this is no optimization, but fixes an strange error on r-devel/windows for merging empty data.tables
        tab$def.id = NA_integer_
      } else {
        tab = merge(
          reg$defs[, !c("problem", "algorithm", "prob.pars", "algo.pars")],
          tab,
          by = "pars.hash",
          all.x = FALSE,
          all.y = TRUE,
          sort = FALSE
        )
      }

      # generate def ids for new experiments
      w = which(is.na(tab$def.id))
      if (length(w) > 0L) {
        tab[w, "def.id" := increment(reg$defs$def.id, length(w))]
        reg$defs = rbind(reg$defs, tab[w])
      }

      # create rows in status table for new defs and each repl and filter for defined
      tab = CJ(def.id = tab$def.id, repl = seq_len(repls_cur))[!reg$status, on = c("def.id", "repl")]
      if (nrow(tab) < n.jobs) {
        info("Skipping %i duplicated experiments ...", n.jobs - nrow(tab))
      }

      if (nrow(tab) > 0L) {
        # rbind new status
        tab$job.id = increment(reg$status$job.id, nrow(tab))
        reg$status = rbind(reg$status, tab, fill = TRUE)
      }

      all.ids = c(all.ids, tab$job.id)
    }
  }

  all.ids = data.table(job.id = all.ids, key = "job.id")
  if (nrow(all.ids)) {
    setkeyv(reg$defs, "def.id")
    setkeyv(reg$status, "job.id")
    if (length(tags) > 0L) {
      insertJobTags(reg, all.ids, tags)
    }
    saveRegistry(reg)
  }
  invisible(all.ids)
}

calculateHash = function(tab) {
  cols = c("problem", "algorithm", "prob.pars", "algo.pars")
  unlist(.mapply(function(...) digest(list(...)), tab[, cols, with = FALSE], list()))
}

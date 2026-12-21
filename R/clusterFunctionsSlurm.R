#' @title ClusterFunctions for Slurm Systems
#'
#' @description
#' Cluster functions for Slurm (<https://slurm.schedmd.com/>).
#'
#' Job files are created based on the brew template `template`. This
#' file is processed with brew and then submitted to the queue using the
#' `sbatch` command. Jobs are killed using the `scancel` command and
#' the list of running jobs is retrieved using `squeue`. The user must
#' have the appropriate privileges to submit, delete and list jobs on the
#' cluster (this is usually the case).
#'
#' The template file can access all resources passed to [submitJobs()]
#' as well as all variables stored in the [JobCollection].
#' It is the template file's job to choose a queue for the job and handle the desired resource
#' allocations.
#'
#' Note that you might have to specify the cluster name here if you do not want to use the default,
#' otherwise the commands for listing and killing jobs will not work.
#'
#' The job state codes passed to `squeue --states` differ between Slurm releases.
#' If listing jobs fails with \dQuote{Invalid job state specified}, your Slurm version does not know one of the default codes.
#' Remove the offending code via `states`, e.g. in your configuration file (see [makeRegistry()]):
#' \preformatted{cluster.functions = makeClusterFunctionsSlurm("slurm-simple", states = list(
#'   running = c("R", "S", "CG", "RS", "SO", "ST")
#' ))}
#' The codes your site accepts are listed in that error message and in `man squeue`.
#'
#' `squeue` only lists jobs the controller currently knows about.
#' Jobs can be missing from its output, e.g. shortly after submission, after a controller timeout,
#' or once a finished job has been purged after `MinJobAge`.
#' Such jobs are counted as expired.
#' With `sacct = TRUE`, jobs which `squeue` does not list are looked up in the Slurm
#' accounting database with `sacct`, and reported as queued or running if the database says so.
#' Jobs in a terminal state (e.g. `COMPLETED`, `TIMEOUT`) are never reported as queued or running.
#' This requires job accounting (`slurmdbd`) on the site, check that `sacct` lists your jobs before enabling it.
#' If `sacct` fails, listing the jobs fails, as it does for `squeue`.
#'
#' @template template
#' @param array.jobs (`logical(1)`)\cr
#'  If array jobs are disabled on the computing site, set to `FALSE`.
#' @param states (`list`)\cr
#'  Named list with elements \dQuote{queued} and \dQuote{running}, each a character vector of Slurm job state codes.
#'  Jobs in these states are reported as queued or running, respectively.
#'  An element you leave out keeps its default.
#'  The defaults work with current Slurm releases, see the description above for older ones.
#' @template nodename
#' @param sacct (`logical(1)`)\cr
#'  Cross-check jobs missing from `squeue` with `sacct`, see Details.
#'  Default is `FALSE`.
#' @inheritParams makeClusterFunctions
#' @return ([ClusterFunctions]).
#' @family ClusterFunctions
#' @template cf-scheduler
#' @export
makeClusterFunctionsSlurm = function(
  template = "slurm",
  array.jobs = TRUE,
  nodename = "localhost",
  scheduler.latency = 1,
  fs.latency = 65,
  states = list(queued = c("PD", "CF", "RF", "RH", "RQ", "SE"), running = c("R", "S", "CG", "RS", "SI", "SO", "ST")),
  sacct = FALSE
) {
  # nocov start
  assertFlag(array.jobs)
  assertString(nodename)
  assertList(states, names = "unique")
  assertNames(names(states), subset.of = c("queued", "running"))
  # codes end up in a shell command line
  for (nm in names(states)) {
    assertCharacter(
      states[[nm]],
      any.missing = FALSE,
      min.len = 1L,
      pattern = "^[[:alnum:]_]+$",
      .var.name = sprintf("states$%s", nm)
    )
  }
  states = insert(eval(formals()$states), states)
  assertFlag(sacct)
  template = findTemplateFile(template)
  if (testScalarNA(template)) {
    stopf("Argument 'template' (=\"%s\") must point to a readable template file", template)
  }
  template = cfReadBrewTemplate(template, "##")
  quote = if (isLocalHost(nodename)) identity else shQuote

  getClusters = function(reg) {
    clusters = filterNull(lapply(reg$resources$resources, "[[", "cluster"))
    if (length(clusters)) {
      return(stri_flatten(unique(as.character(clusters)), ","))
    }
    return(character(0L))
  }

  submitJob = function(reg, jc) {
    assertRegistry(reg, writeable = TRUE)
    assertClass(jc, "JobCollection")

    if (jc$array.jobs) {
      logs = sprintf("%s_%i", fs::path_file(jc$log.file), seq_row(jc$jobs))
      jc$log.file = stri_join(jc$log.file, "_%a")
    }
    outfile = cfBrewTemplate(reg, template, jc)
    res = runOSCommand("sbatch", c("--parsable", shQuote(outfile)), stderr = NA, nodename = nodename)
    output = stri_flatten(stri_trim_both(c(res$output, res$stderr)), "\n")

    if (res$exit.code > 0L) {
      temp.errors = c(
        "Batch job submission failed: Job violates accounting policy (job submit limit, user's size and/or time limits)",
        "Socket timed out on send/recv operation",
        "Submission rate too high, suggest using job arrays"
      )
      i = wf(stri_detect_fixed(output, temp.errors))
      if (length(i) == 1L) {
        return(makeSubmitJobResult(status = i, batch.id = NA_character_, msg = temp.errors[i]))
      }
      return(cfHandleUnknownSubmitError("sbatch", res$exit.code, c(res$output, res$stderr)))
    }

    id = parseSlurmBatchId(res$output)
    if (is.na(id)) {
      return(cfHandleUnknownSubmitError("sbatch", res$exit.code, c(res$output, res$stderr)))
    }
    if (jc$array.jobs) {
      if (!array.jobs) {
        stop("Array jobs not supported by cluster function")
      }
      makeSubmitJobResult(status = 0L, batch.id = sprintf("%s_%i", id, seq_row(jc$jobs)), log.file = logs)
    } else {
      makeSubmitJobResult(status = 0L, batch.id = id)
    }
  }

  runSqueue = function(reg, states, format) {
    args = c(
      quote("--user=$USER"),
      sprintf("--states=%s", stri_flatten(states, ",")),
      "--noheader",
      sprintf("--format=%s", format)
    )
    if (array.jobs) {
      args = c(args, "-r")
    }
    clusters = getClusters(reg)
    if (length(clusters)) {
      args = c(args, sprintf("--clusters=%s", clusters))
    }
    res = runOSCommand("squeue", args, nodename = nodename)
    if (res$exit.code > 0L) {
      if (any(stri_detect_fixed(res$output, "Invalid job state specified"))) {
        OSError(
          "Listing of jobs failed, adapt argument 'states' of makeClusterFunctionsSlurm() to your Slurm version",
          res
        )
      }
      OSError("Listing of jobs failed", res)
    }
    res$output
  }

  listJobs = function(reg, which) {
    assertRegistry(reg, writeable = FALSE)
    if (sacct) {
      return(listJobsCrossChecked(reg, which))
    }
    output = runSqueue(reg, states[[which]], "%i")
    if (length(getClusters(reg))) tail(output, -1L) else output
  }

  # Full List of Slurm job state codes:
  # https://slurm.schedmd.com/squeue.html
  # BF,CA,CD,CF,CG,DL,F,NF,OOM,PD,PR,R,RD,RF,RH,RS,RV,SI,SE,SO,ST,S,TO
  # Querying by RD (RESV_DEL_HOLD) status throwing error on slurm v20.11.4

  listJobsQueued = function(reg) {
    listJobs(reg, "queued")
  }

  listJobsRunning = function(reg) {
    listJobs(reg, "running")
  }

  listJobsCrossChecked = function(reg, which) {
    # One squeue call for both state sets, so that sacct is only asked about ids squeue lists in neither
    codes = c(states$queued, states$running)
    output = runSqueue(reg, codes, "%i,%t")
    jobs = parseSlurmJobStates(output, ",")
    status = rep(c("queued", "running"), c(length(states$queued), length(states$running)))
    jobs$status = status[match(jobs$state, codes)]
    # squeue prints the short code, also if 'states' has the long name
    jobs$status = fcoalesce(jobs$status, unname(slurm.squeue.states[jobs$state]))

    submitted = done = batch.id = NULL
    missing = reg$status[!is.na(submitted) & is.na(done) & !is.na(batch.id) & batch.id %chnin% jobs$batch.id]
    if (nrow(missing) > 0L) {
      acct = querySacct(reg, missing, getClusters(reg))
      acct = acct[batch.id %chin% missing$batch.id]
      acct$status = slurm.sacct.states[acct$state]
      jobs = rbind(jobs, acct)
    }
    unique(jobs$batch.id[jobs$status %chin% which])
  }

  querySacct = function(reg, missing, clusters) {
    # Without an explicit start, sacct starts at midnight. 15 min allow for clock skew.
    # A relative start time avoids time zone differences with the host sacct runs on.
    since = ceiling(as.numeric(Sys.time()) - min(missing$submitted)) + 900L
    # No --array: it expands a stale array record into rows indistinguishable from the task rows
    args = c(
      quote("--user=$USER"),
      "--allocations",
      "--noheader",
      "--parsable2",
      "--format=JobID,State",
      sprintf("--starttime=now-%.0fseconds", since)
    )
    if (length(clusters)) {
      args = c(args, sprintf("--clusters=%s", clusters))
    }
    res = runOSCommand("sacct", args, nodename = nodename)
    if (res$exit.code > 0L) {
      OSError("Listing of jobs in the accounting database failed", res)
    }
    parseSlurmJobStates(res$output, "|")
  }

  # Slurm job state codes that will result in an expired status:
  # BF,CA,CD,DL,F,NF,OOM,PR,RV,TO,RD

  killJob = function(reg, batch.id) {
    assertRegistry(reg, writeable = TRUE)
    assertString(batch.id)
    cfKillJob(reg, "scancel", c(sprintf("--clusters=%s", getClusters(reg)), batch.id), nodename = nodename)
  }

  makeClusterFunctions(
    name = "Slurm",
    submitJob = submitJob,
    killJob = killJob,
    listJobsRunning = listJobsRunning,
    listJobsQueued = listJobsQueued,
    array.var = "SLURM_ARRAY_TASK_ID",
    store.job.collection = TRUE,
    store.job.files = !isLocalHost(nodename),
    scheduler.latency = scheduler.latency,
    fs.latency = fs.latency
  )
} # nocov end

# `sbatch --parsable` prints "<jobid>" or "<jobid>;<cluster>" on stdout
parseSlurmBatchId = function(output) {
  output = stri_trim_both(output)
  stri_extract_first_regex(output[stri_detect_regex(output, "^[0-9]+(;.*)?$")][1L], "^[0-9]+")
}

# squeue state codes (%t) and sacct states, mapped to what batchtools lists as queued or running.
# States not listed here are terminal, the job is no longer on the system.
slurm.squeue.states = c(
  PD = "queued",
  CF = "queued",
  RF = "queued",
  RH = "queued",
  RQ = "queued",
  SE = "queued",
  R = "running",
  S = "running",
  CG = "running",
  RS = "running",
  SI = "running",
  SO = "running",
  ST = "running"
)

slurm.sacct.states = c(
  PENDING = "queued",
  REQUEUED = "queued",
  REQUEUE_FED = "queued",
  REQUEUE_HOLD = "queued",
  CONFIGURING = "queued",
  SPECIAL_EXIT = "queued",
  RUNNING = "running",
  SUSPENDED = "running",
  COMPLETING = "running",
  RESIZING = "running",
  SIGNALING = "running",
  STAGE_OUT = "running",
  STOPPED = "running"
)

# Parses "<jobid><sep><state>" lines of squeue or sacct into data.table(batch.id, state).
# Other lines (cluster headers, banners) are dropped.
# A task's own line beats the grouped remainder "123_[2-5]" of its array, which sacct may not have updated yet.
# Otherwise the last line per job wins.
parseSlurmJobStates = function(output, sep) {
  re = sprintf("^([0-9]+(?:_(?:[0-9]+|\\[[^\\]]*\\]))?)\\Q%s\\E([A-Z_]+)", sep)
  m = stri_match_first_regex(stri_trim_both(output), re)
  m = m[!is.na(m[, 1L]), , drop = FALSE]
  ids = lapply(m[, 2L], expandSlurmArrayId)
  n = lengths(ids)
  tab = data.table(batch.id = as.character(unlist(ids, use.names = FALSE)), state = rep(m[, 3L], n))
  grouped = rep(stri_detect_fixed(m[, 2L], "["), n)
  tab = tab[order(!grouped)]
  tab[!duplicated(tab$batch.id, fromLast = TRUE)]
}

# "123_[1-3,7%2]" -> c("123_1", "123_2", "123_3", "123_7"), other ids are returned unchanged
expandSlurmArrayId = function(id) {
  m = stri_match_first_regex(id, "^([0-9]+)_\\[([0-9,-]+)(?:%[0-9]+)?\\]$")
  if (is.na(m[1L, 1L])) {
    return(id)
  }
  tasks = unlist(lapply(stri_split_fixed(m[1L, 3L], ",")[[1L]], function(r) {
    r = as.integer(stri_split_fixed(r, "-")[[1L]])
    if (length(r) == 2L) seq.int(r[1L], r[2L]) else r
  }))
  sprintf("%s_%i", m[1L, 2L], tasks)
}

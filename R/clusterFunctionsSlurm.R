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
#' @template template
#' @param array.jobs (`logical(1)`)\cr
#'  If array jobs are disabled on the computing site, set to `FALSE`.
#' @param states (`list`)\cr
#'  Named list with elements \dQuote{queued} and \dQuote{running}, each a character vector of Slurm job state codes.
#'  Jobs in these states are reported as queued or running, respectively.
#'  An element you leave out keeps its default.
#'  The defaults work with current Slurm releases, see the description above for older ones.
#' @template nodename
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
  states = list(queued = c("PD", "CF", "RF", "RH", "RQ", "SE"), running = c("R", "S", "CG", "RS", "SI", "SO", "ST"))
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
  template = findTemplateFile(template)
  if (testScalarNA(template)) {
    stopf("Argument 'template' (=\"%s\") must point to a readable template file", template)
  }
  template.file = template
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

  listJobs = function(reg, args) {
    assertRegistry(reg, writeable = FALSE)
    args = c(args, "--noheader", "--format=%i")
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
    if (length(clusters)) tail(res$output, -1L) else res$output
  }

  # Full List of Slurm job state codes:
  # https://slurm.schedmd.com/squeue.html
  # BF,CA,CD,CF,CG,DL,F,NF,OOM,PD,PR,R,RD,RF,RH,RS,RV,SI,SE,SO,ST,S,TO
  # Querying by RD (RESV_DEL_HOLD) status throwing error on slurm v20.11.4

  listJobsQueued = function(reg) {
    args = c(quote("--user=$USER"), sprintf("--states=%s", stri_flatten(states$queued, ",")))
    listJobs(reg, args)
  }

  listJobsRunning = function(reg) {
    args = c(quote("--user=$USER"), sprintf("--states=%s", stri_flatten(states$running, ",")))
    listJobs(reg, args)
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
    fs.latency = fs.latency,
    template = template.file
  )
} # nocov end

# `sbatch --parsable` prints "<jobid>" or "<jobid>;<cluster>" on stdout
parseSlurmBatchId = function(output) {
  output = stri_trim_both(output)
  stri_extract_first_regex(output[stri_detect_regex(output, "^[0-9]+(;.*)?$")][1L], "^[0-9]+")
}

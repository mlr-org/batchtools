# ClusterFunctions for LSF Systems

Cluster functions for LSF (<https://www.ibm.com/products/spectrum-lsf>).

Job files are created based on the brew template `template`. This file
is processed with brew and then submitted to the queue using the `bsub`
command. Jobs are killed using the `bkill` command and the list of
running jobs is retrieved using `bjobs -u $USER -w`. The user must have
the appropriate privileges to submit, delete and list jobs on the
cluster (this is usually the case).

The template file can access all resources passed to
[`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
as well as all variables stored in the
[JobCollection](https://batchtools.mlr-org.com/dev/reference/JobCollection.md).
It is the template file's job to choose a queue for the job and handle
the desired resource allocations.

## Usage

``` r
makeClusterFunctionsLSF(
  template = "lsf",
  scheduler.latency = 1,
  fs.latency = 65
)
```

## Arguments

- template:

  (`character(1)`)  
  Either a path to a brew template file (with extension “tmpl”), or a
  short descriptive name enabling the following heuristic for the file
  lookup:

  1.  `batchtools.[template].tmpl` in the path specified by the
      environment variable “R_BATCHTOOLS_SEARCH_PATH”.

  2.  `batchtools.[template].tmpl` in the current working directory.

  3.  `[template].tmpl` in the user config directory (see
      [`rappdirs::user_config_dir()`](https://rappdirs.r-lib.org/reference/user_data_dir.html));
      on linux this is usually `~/.config/batchtools/[template].tmpl`.

  4.  `.batchtools.[template].tmpl` in the home directory.

  5.  `[template].tmpl` in the site config directory (see
      [`rappdirs::site_config_dir()`](https://rappdirs.r-lib.org/reference/site_data_dir.html)).

  6.  `[template].tmpl` in the package installation directory in the
      subfolder “templates”.

  The template is plain text (usually a shell script) which is processed
  with [`brew::brew()`](https://rdrr.io/pkg/brew/man/brew.html) for each
  job and then passed to the scheduler. batchtools does not interpret
  scheduler directives such as “#SBATCH” itself. All fields of the
  [JobCollection](https://batchtools.mlr-org.com/dev/reference/JobCollection.md)
  are available as variables, including the named list `resources`
  passed to
  [`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md).
  Use `resources` to pass arbitrary values into the template, e.g. the
  name of a conda environment. See the section on template files in
  [`vignette("batchtools")`](https://batchtools.mlr-org.com/dev/articles/batchtools.md).

- scheduler.latency:

  (`numeric(1)`)  
  Time to sleep after important interactions with the scheduler to
  ensure a sane state. Currently only triggered after calling
  [`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md).

- fs.latency:

  (`numeric(1)`)  
  Expected maximum latency of the file system, in seconds. Set to a
  positive number for network file systems like NFS which enables more
  robust (but also more expensive) mechanisms to access files and
  directories. Usually safe to set to `0` to disable the heuristic, e.g.
  if you are working on a local file system.

## Value

([ClusterFunctions](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctions.md)).

## Note

Array jobs are currently not supported.

## Lifetime of jobs

[`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
hands the jobs to the queue of the scheduler, which starts them when
resources are free. Once
[`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
has returned, the R session can be closed and the jobs keep running.
Check on them later from a new session with
[`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md).

## See also

Other ClusterFunctions:
[`makeClusterFunctions()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctions.md),
[`makeClusterFunctionsDocker()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsDocker.md),
[`makeClusterFunctionsHyperQueue()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsHyperQueue.md),
[`makeClusterFunctionsInteractive()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsInteractive.md),
[`makeClusterFunctionsMulticore()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsMulticore.md),
[`makeClusterFunctionsOpenLava()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsOpenLava.md),
[`makeClusterFunctionsSGE()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSGE.md),
[`makeClusterFunctionsSSH()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSSH.md),
[`makeClusterFunctionsSlurm()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSlurm.md),
[`makeClusterFunctionsSocket()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSocket.md),
[`makeClusterFunctionsTORQUE()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsTORQUE.md)

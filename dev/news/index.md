# Changelog

## batchtools (development version)

- [`makeClusterFunctionsSlurm()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSlurm.md)
  gains argument `states` to set the job state codes passed to `squeue`,
  for Slurm versions that do not know all of the default codes
  ([\#300](https://github.com/mlr-org/batchtools/issues/300)).
- New function
  [`sitrep()`](https://batchtools.mlr-org.com/dev/reference/sitrep.md)
  shows which configuration file, cluster functions and template are in
  effect, and lists common problems, without submitting a job
  ([\#144](https://github.com/mlr-org/batchtools/issues/144)).
- Registries and cluster functions show the path of their configuration
  file and template when printed. The paths are stored in
  `reg$conf.file` and `reg$cluster.functions$template`, only as a
  record: changing them has no effect
  ([\#144](https://github.com/mlr-org/batchtools/issues/144)).
- [`makeRegistry()`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)
  and
  [`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md)
  warn if they skip a configuration file because it cannot be read, and
  use another one or the defaults instead.
- [`makeClusterFunctionsSlurm()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSlurm.md)
  and the other template-based cluster functions name the template in
  the error message if it cannot be found, instead of `NA`.

## batchtools 0.10.0

CRAN release: 2026-12-21

### Changes in behavior

- batchtools now requires R \>= 4.1.0 instead of R \>= 3.0.0. This only
  spells out what the dependencies already required
  ([\#332](https://github.com/mlr-org/batchtools/issues/332)).
- Job collection files (`jobs/*.rds`) and job scripts (`jobs/*.job`) are
  no longer deleted when a job starts, so jobs requeued by the scheduler
  (e.g. Slurm after a node failure) can start again
  ([\#280](https://github.com/mlr-org/batchtools/issues/280)). They take
  disk space until you run
  [`sweepRegistry()`](https://batchtools.mlr-org.com/dev/reference/sweepRegistry.md).
- The example templates for Slurm, SGE, LSF and OpenLava
  (`slurm-simple.tmpl` etc.) now stop with a clear error if a required
  resource like `walltime` is not set, instead of writing an empty
  directive that the scheduler rejects
  ([\#228](https://github.com/mlr-org/batchtools/issues/228)). Templates
  you copied and adapted are not affected.
- [`testJob()`](https://batchtools.mlr-org.com/dev/reference/testJob.md)
  no longer replaces an error handler set via `options(error = )` in
  interactive sessions, so e.g. `options(error = recover)` drops into
  the debugger
  ([\#289](https://github.com/mlr-org/batchtools/issues/289),
  [\#302](https://github.com/mlr-org/batchtools/issues/302)). Job logs
  on compute nodes still contain a traceback as before.

### New features

- New
  [`makeClusterFunctionsHyperQueue()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsHyperQueue.md)
  to submit jobs via the HyperQueue meta-scheduler
  ([\#322](https://github.com/mlr-org/batchtools/issues/322),
  [@be-marc](https://github.com/be-marc)).
- New example template `slurm-bips.tmpl`, a larger Slurm template that
  validates resources, derives the QoS from the walltime and supports
  throttling array jobs via the resource `array.throttle`.
- [`getLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md)
  gains argument `missing.as.empty` to return an empty character vector
  instead of an error if the log file is missing
  ([\#239](https://github.com/mlr-org/batchtools/issues/239)).
- [`runOSCommand()`](https://batchtools.mlr-org.com/dev/reference/runOSCommand.md)
  gains arguments `stdout` and `stderr`, passed to
  [`system2()`](https://rdrr.io/r/base/system2.html). With
  `stderr = NA`, standard error is returned separately as element
  `stderr` instead of being merged into `output`. The defaults keep the
  previous behavior
  ([\#331](https://github.com/mlr-org/batchtools/issues/331),
  [@HenrikBengtsson](https://github.com/HenrikBengtsson)).

### More robust on clusters and network file systems

- RDS files in the registry are now written to a temporary file and
  renamed, so the R session that submits the jobs never reads a
  partially written file on network file systems.
  [`sweepRegistry()`](https://batchtools.mlr-org.com/dev/reference/sweepRegistry.md)
  removes temporary files left by interrupted writes
  ([\#317](https://github.com/mlr-org/batchtools/issues/317),
  [\#316](https://github.com/mlr-org/batchtools/issues/316),
  [@HenrikBengtsson](https://github.com/HenrikBengtsson)).
- [`makeClusterFunctionsSlurm()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSlurm.md)
  now submits with `sbatch --parsable` and parses only stdout, so
  informational messages printed by `sbatch` no longer corrupt the batch
  id ([\#243](https://github.com/mlr-org/batchtools/issues/243),
  [\#314](https://github.com/mlr-org/batchtools/issues/314),
  [@bwcompton](https://github.com/bwcompton)).
- [`makeClusterFunctionsLSF()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsLSF.md)
  now extracts the batch id from the `Job <id>` part of the `bsub`
  output, ignoring messages on stderr
  ([\#244](https://github.com/mlr-org/batchtools/issues/244),
  [@michaelmayer2](https://github.com/michaelmayer2)).
- [`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
  now warns if the registry is in
  [`tempdir()`](https://rdrr.io/r/base/tempfile.html) and the cluster
  functions are LSF, OpenLava, SGE, Slurm or TORQUE, as the compute
  nodes usually cannot access it
  ([\#237](https://github.com/mlr-org/batchtools/issues/237)).

### Bug fixes

- Fixed
  [`reduceResults()`](https://batchtools.mlr-org.com/dev/reference/reduceResults.md)
  passing the wrong `job` to `fun` when `init` is omitted: result
  `i + 1` was paired with job `i`
  ([\#336](https://github.com/mlr-org/batchtools/issues/336),
  [@chenyangsu](https://github.com/chenyangsu)).
- Fixed the example templates for Slurm, SGE, LSF and OpenLava writing
  the `OMP_NUM_THREADS`, `OPENBLAS_NUM_THREADS` and `MKL_NUM_THREADS`
  exports and the `Rscript` call onto one line if `omp.threads` or
  `blas.threads` was set, so R never started and the job expired.
- Fixed `testJob(external = TRUE)` failing if the global environment
  contains an object named like a base function brew relies on,
  e.g. `eval`
  ([\#275](https://github.com/mlr-org/batchtools/issues/275)). For
  templates,
  [`cfBrewTemplate()`](https://batchtools.mlr-org.com/dev/reference/cfBrewTemplate.md)
  now stops with an error if the brewed job file is empty, which is what
  such an object causes there.
- Fixed `Worker` (used by
  [`makeClusterFunctionsSSH()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSSH.md))
  failing on registry paths containing spaces, and failing with a NULL
  argument in
  [`runOSCommand()`](https://batchtools.mlr-org.com/dev/reference/runOSCommand.md)
  for remote SSH hosts.
- Fixed a faulty length check on the output of `docker` in the
  `submitJob()` of `ClusterFunctionsDocker`
  ([\#328](https://github.com/mlr-org/batchtools/issues/328),
  [@sims1253](https://github.com/sims1253)).
- Fixed
  [`getLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md)
  and
  [`showLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md)
  failing with “cannot open the connection” instead of reporting a
  missing log file if `fs.latency` is 0.

### Clearer messages

- The “Work dir does not exist” error now includes the missing directory
  and the node name
  ([\#260](https://github.com/mlr-org/batchtools/issues/260)).
- Errors raised inside a template are now reported once and without a
  duplicated “Error :” prefix.

### Documentation

- Documented how templates are processed and how to pass arbitrary
  values, conda environments or environment modules via `resources`
  ([\#30](https://github.com/mlr-org/batchtools/issues/30),
  [\#181](https://github.com/mlr-org/batchtools/issues/181),
  [\#291](https://github.com/mlr-org/batchtools/issues/291)).
- The vignette and
  [`?makeRegistry`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)
  now explain that temporary registries (`file.dir = NA`) are only
  suitable for local backends: on a cluster, the registry must be on a
  file system shared with the compute nodes
  ([\#237](https://github.com/mlr-org/batchtools/issues/237)).
- The vignette now shows parameter grids with comparable seeds via
  [`batchMap()`](https://batchtools.mlr-org.com/dev/reference/batchMap.md)
  and
  [`makeExperimentRegistry()`](https://batchtools.mlr-org.com/dev/reference/makeExperimentRegistry.md)
  ([\#132](https://github.com/mlr-org/batchtools/issues/132)), and
  explains submitting jobs from inside a container
  ([\#294](https://github.com/mlr-org/batchtools/issues/294)).
- The vignette FAQ now explains why `batchMap(pkg::fun)` needs `pkg` in
  the R session that submits the jobs, and how to throttle tasks within
  a Slurm array job, which `max.concurrent.jobs` does not limit
  ([\#298](https://github.com/mlr-org/batchtools/issues/298),
  [\#198](https://github.com/mlr-org/batchtools/issues/198)).
- Documented that jobs in a chunk run in ascending order of their job id
  ([\#272](https://github.com/mlr-org/batchtools/issues/272)), and the
  columns `prob.pars` and `algo.pars` of
  [`getJobPars()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md)
  ([\#133](https://github.com/mlr-org/batchtools/issues/133)).
- Fixed documentation of the Slurm resource `cluster` in
  [`?submitJobs`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md),
  which was listed as `clusters`
  ([\#297](https://github.com/mlr-org/batchtools/issues/297)), and of
  `store.job.collection` in
  [`makeClusterFunctions()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctions.md)
  ([\#333](https://github.com/mlr-org/batchtools/issues/333),
  [@n3orma](https://github.com/n3orma)).
- Fixed typos and wording throughout the documentation, and corrected
  statements that no longer matched the code, e.g. the `writeable`
  advice in
  [`?loadRegistry`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md),
  the porting table in the vignette and the template search order.
- Cluster functions are grouped by what happens to running jobs when the
  R session that submitted them is closed, in the reference index, the
  vignette and a new section “Lifetime of jobs” on each help page.

## batchtools 0.9.18

CRAN release: 2025-08-20

- Fixed CRAN issues with documentation

## batchtools 0.9.17

CRAN release: 2023-04-20

- Fixed a bug in the finalizer of `ClusterFunctionsMulticore`.

## batchtools 0.9.16

CRAN release: 2023-02-03

- Fixed a bug in
  [`addExperiments()`](https://batchtools.mlr-org.com/dev/reference/addExperiments.md)
  in combination with combination method `"bind"` and repls \> 1 where
  experiments have been duplicated.
- [`addExperiments()`](https://batchtools.mlr-org.com/dev/reference/addExperiments.md)
  now also accepts a vector of replications (instead of a single scalar
  value) for argument `repls`.
- Improved handling of jobs in `ClusterFunctionsSlurm`.
- Fixed a bug in
  [`waitForJobs()`](https://batchtools.mlr-org.com/dev/reference/waitForJobs.md)
- Fixed some assertions.

## batchtools 0.9.15

CRAN release: 2021-01-11

- Maintenance update.

## batchtools 0.9.14

CRAN release: 2020-10-21

- [`batchMap()`](https://batchtools.mlr-org.com/dev/reference/batchMap.md)
  now supports unnamed `more.args`.
- Exports are now assigned with
  [`delayedAssign()`](https://rdrr.io/r/base/delayedAssign.html).
- Fix an option in the LSF template.

## batchtools 0.9.13

CRAN release: 2020-03-19

- Maintenance release for R-4.0.0.

## batchtools 0.9.12

CRAN release: 2020-01-10

- Moved `data.table` from `Depends` to `Imports`. User scripts might
  need to explicitly attach `data.table` via
  [`library()`](https://rdrr.io/r/base/library.html) now.
- Fixes for `ClusterFunctionsMulticore`.
- Removed a workaround for
  [`system2()`](https://rdrr.io/r/base/system2.html) for R-devel (to be
  released as R-4.0.0).
- New configuration option `compress` to select the compression
  algorithm (passed down to
  [`saveRDS()`](https://rdrr.io/r/base/readRDS.html)).

## batchtools 0.9.11

CRAN release: 2018-08-16

- Removed deprecated function `chunkIds()`.
- New default for argument `fs.timeout` in the cluster function
  constructor is `0` (was `NA` before).
- Fixed a unit test for OSX.
- Improved stability and documentation.
- Fixed memory usage calculation.

## batchtools 0.9.10

CRAN release: 2018-05-19

- Exported functions
  [`findConfFile()`](https://batchtools.mlr-org.com/dev/reference/findConfFile.md)
  and
  [`findTemplateFile()`](https://batchtools.mlr-org.com/dev/reference/findTemplateFile.md).
- Dropped support for providing a template file directly as string. A
  valid file is now always required.
- Fixed writing to `TMPDIR` instead of the R session’s temporary
  directory.

## batchtools 0.9.9

CRAN release: 2018-05-14

- RDS files are explicitly stored in version 2 to ensure backward
  compatibility with R versions prior to 3.5.0.
- Package `fs` is now used internally for all file system operations.
- Support for per-site configuration files and templates to be set up by
  system administrators.
- The print of
  [`getStatus()`](https://batchtools.mlr-org.com/dev/reference/getStatus.md)
  now includes a time stamp.
- [`chunk()`](https://batchtools.mlr-org.com/dev/reference/chunk.md) now
  optionally shuffles the ids before chunking.
- Support for setting per-job resources in
  [`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md).
- Example templates now include resources for `blas.threads` and
  `omp.threads`.
- Some bug fixes regarding read-only registries.

## batchtools 0.9.8

CRAN release: 2017-12-15

- Renamed column “memory” in the status table to “mem.used” to avoid
  name clashes with the resource specification.
- Exported function
  [`assertRegistry()`](https://batchtools.mlr-org.com/dev/reference/assertRegistry.md).
- New function
  [`unwrap()`](https://batchtools.mlr-org.com/dev/reference/unwrap.md)
  as alias to
  [`flatten()`](https://batchtools.mlr-org.com/dev/reference/unwrap.md).
  The latter causes a name clash with package `purrr` and will be
  deprecated in a future version.
- Registries now contain a unique hash which is updated each time the
  registry is altered. Can be utilized to invalidate caches, e.g. the
  cache of knitr.

## batchtools 0.9.7

CRAN release: 2017-11-15

- Added a workaround for a test to be compatible with testthat v2.0.0.
- Better and more customizable handling of expired jobs in
  [`waitForJobs()`](https://batchtools.mlr-org.com/dev/reference/waitForJobs.md).
- Package `foreach` is now supported for nested parallelization as an
  alternative to `parallelMap`.
- Depreciated argument flatten has been removed.
- New helper function
  [`flatten()`](https://batchtools.mlr-org.com/dev/reference/unwrap.md)
  to manually unnest/unwrap lists in data frames.
- Removed functions `getProblemIds()` and `getAlgorithmIds()`. Instead,
  you can just access `reg$problems` or `reg$algorithms`, respectively.
- The number of the maximum concurrent jobs can now also be controlled
  via setting resources.
- Internal data base changes to speed up some operations. Old registries
  are updated on first load by
  [`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md).
- Fixed a bug where the sleep mechanism between queries was not working.
- Fixed a bug where submit errors on SLURM and TORQUE were not detected
  as temporary.

## batchtools 0.9.6

CRAN release: 2017-09-06

- Fixed a bug where the wrong problem was retrieved from the cache. This
  was only triggered for chunked jobs in combination with an
  `ExperimentRegistry`.

## batchtools 0.9.5

CRAN release: 2017-08-18

- Added a missing routine to upgrade registries created with batchtools
  prior to v0.9.3.
- Fixed a bug where the registry could not be synced if jobs failed
  during initialization
  ([\#135](https://github.com/mlr-org/batchtools/issues/135)).
- The sleep duration for
  [`waitForJobs()`](https://batchtools.mlr-org.com/dev/reference/waitForJobs.md)
  and
  [`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
  can now be set via the configuration file.
- A new heuristic will try to detect if the registry has been altered by
  a simultaneously running R session. If this is detected, the registry
  in the current session will be set to a read-only state.
- [`waitForJobs()`](https://batchtools.mlr-org.com/dev/reference/waitForJobs.md)
  has been reworked to allow control over the heuristic to detect
  expired jobs. Jobs are treated as expired if they have been submitted
  but are not detected on the system for `expire.after` iterations
  (default 3 iterations, before 1 iteration).
- New argument `writeable` for
  [`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md)
  to allow loading registries explicitly as read-only.
- Removed argument `update.paths` from
  [`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md).
  Paths are always updated, but the registry on the file system remains
  unchanged unless loaded in read-write mode.
- `ClusterFunctionsSlurm` now come with an experimental nodename
  argument. If set, all communication with the master is handled via SSH
  which effectively allows you to submit jobs from your local machine
  instead of the head node. Note that mounting the file system (e.g.,
  via SSHFS) is mandatory.

## batchtools 0.9.4

CRAN release: 2017-08-07

- Fixed handling of `file.dir` with special chars like whitespace.
- All backward slashes will now be converted to forward slashes on
  windows.
- Fixed order of arguments in
  [`findExperiments()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  (argument `ids` is now first).
- Removed code to upgrade registries created with versions prior to
  v0.9.0 (first CRAN release).
- [`addExperiments()`](https://batchtools.mlr-org.com/dev/reference/addExperiments.md)
  now warns if a design is passed as `data.frame` with factor columns
  and `stringsAsFactors` is `TRUE`.
- Added functions
  [`setJobNames()`](https://batchtools.mlr-org.com/dev/reference/JobNames.md)
  and
  [`getJobNames()`](https://batchtools.mlr-org.com/dev/reference/JobNames.md)
  to control the name of jobs on batch systems. Templates should be
  adapted to use `job.name` instead of `job.hash` for naming.
- Argument `flatten` of
  [`getJobResources()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md),
  [`getJobPars()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md)
  and
  [`getJobTable()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md)
  is deprecated and will be removed. Future versions of the functions
  will behave like `flatten` is set to `FALSE` explicitly. Single
  resources/parameters must be extracted manually (or with
  `tidyr::unnest()`).

## batchtools 0.9.3

CRAN release: 2017-04-21

- Running jobs now are also included while querying for status
  “started”. This affects
  [`findStarted()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md),
  [`findNotStarted()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  and
  [`getStatus()`](https://batchtools.mlr-org.com/dev/reference/getStatus.md).
- [`findExperiments()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  now performs an exact string match (instead of matching substrings)
  for patterns specified via `prob.name` and `algo.name`. For substring
  matching, use `prob.pattern` or `algo.pattern`, respectively.
- Changed arguments for
  [`reduceResultsDataTable()`](https://batchtools.mlr-org.com/dev/reference/reduceResultsList.md)
  - Removed `fill`, now is always `TRUE`
  - Introduced `flatten` to control if the result should be represented
    as a column of lists or flattened as separate columns. Defaults to a
    backward-compatible heuristic, similar to `getJobPars`.
- Improved heuristic to lookup template files. Templates shipped with
  the package can now be used by providing just the file name (w/o
  extension).
- Updated CITATION

## batchtools 0.9.2

CRAN release: 2017-02-20

- Full support for array jobs on Slurm and TORQUE.
- Array jobs have been disabled for SGE and LSF (due to missing
  information about the output format) but will be re-enable in a future
  release. Note that the variable `n.array.jobs` has been removed from
  `JobCollection` in favor of the new variable `array.jobs` (logical).
- [`findExperiments()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  now has two additional arguments to match using regular expressions.
  The possibility to prefix a string with “~” to enable regular
  expression matching has been removed.
- New function
  [`batchReduce()`](https://batchtools.mlr-org.com/dev/reference/batchReduce.md).
- New function
  [`estimateRuntimes()`](https://batchtools.mlr-org.com/dev/reference/estimateRuntimes.md).
- New function
  [`removeRegistry()`](https://batchtools.mlr-org.com/dev/reference/removeRegistry.md).
- Missing result files are now handled more consistently, raising an
  exception in its defaults if the result is not available. The argument
  `missing.val` has been added to
  [`reduceResultsList()`](https://batchtools.mlr-org.com/dev/reference/reduceResultsList.md)
  and
  [`reduceResultsDataTable()`](https://batchtools.mlr-org.com/dev/reference/reduceResultsList.md)
  and removed from
  [`loadResult()`](https://batchtools.mlr-org.com/dev/reference/loadResult.md)
  and
  [`batchMapResults()`](https://batchtools.mlr-org.com/dev/reference/batchMapResults.md).
- Timestamps are now stored with sub-second accuracy.
- Renamed Torque to TORQUE. This especially affects the constructor
  `makeClusterFunctionsTorque` which now must be called via
  [`makeClusterFunctionsTORQUE()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsTORQUE.md)
- `chunkIds()` has been deprecated. Use
  [`chunk()`](https://batchtools.mlr-org.com/dev/reference/chunk.md),
  [`lpt()`](https://batchtools.mlr-org.com/dev/reference/chunk.md) or
  [`binpack()`](https://batchtools.mlr-org.com/dev/reference/chunk.md)
  instead.
- Fixed listing of jobs for `ClusterFunctionsLSF` and
  `ClusterFunctionsOpenLava` (thanks to
  [@phaverty](https://github.com/phaverty)).
- Job hashes are now prefixed with the literal string ‘job’ to ensure
  they start with a letter as required by some SGE systems.
- Fixed handling of `NULL` results in
  [`reduceResultsList()`](https://batchtools.mlr-org.com/dev/reference/reduceResultsList.md)
- Fixed key lookup heuristic join functions.
- Fixed a bug where
  [`getJobTable()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md)
  returned `difftimes` with the wrong unit (e.g., in minutes instead of
  seconds).
- Deactivated swap allocation for `ClusterFunctionsDocker`.
- The package is now more patient while communicating with the scheduler
  or file system by using a timeout-based approach. This should make the
  package more reliable and robust under heavy load.

## batchtools 0.9.0

CRAN release: 2016-11-08

Initial CRAN release. See the vignette for a brief comparison with
[BatchJobs](https://cran.r-project.org/package=BatchJobs)/[BatchExperiments](https://cran.r-project.org/package=BatchExperiments).

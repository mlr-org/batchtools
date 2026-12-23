# Situation Report: Check the Setup of batchtools

Shows which configuration file, cluster functions and template are in
effect, and what
[`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
would do now. Common problems are listed at the end, e.g. if jobs would
run on this machine although a scheduler is available. The output can be
pasted into bug reports, but check it for confidential paths or
resources first.

No job is submitted and nothing is written to the file system. Thus, a
setup without reported problems can still fail to run jobs, e.g. if the
compute nodes cannot access the registry.

The report covers two things:

- New registries:

  What
  [`makeRegistry()`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)
  would use if called now, from the current working directory. To find
  out, the configuration file is run, just like
  [`makeRegistry()`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)
  and
  [`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md)
  do. If it defines workers for
  [`makeClusterFunctionsSSH()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSSH.md),
  this includes connecting to them, and
  [`makeClusterFunctionsSocket()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSocket.md)
  starts its worker processes, which run until the next garbage
  collection (see [`gc()`](https://rdrr.io/r/base/gc.html)). A
  configuration file which cannot be run is reported as an error.

- Current registry:

  What `reg` uses. This is relevant for
  [`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
  if you already have a registry.

## Usage

``` r
sitrep(reg = NULL)
```

## Arguments

- reg:

  ([Registry](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md))  
  Registry to compare with the current configuration. Defaults to the
  default registry (see
  [`setDefaultRegistry()`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)).
  If there is none, only new registries are covered.

## Value

List of class “SetupInfo” with the reported values. The problems are in
the character vector `problems`. The character vector `notes` has
information which does not need any action, e.g. that
[`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md)
would use a different configuration file than the one the registry was
created with.

## See also

Other debug:
[`getErrorMessages()`](https://batchtools.mlr-org.com/dev/reference/getErrorMessages.md),
[`getStatus()`](https://batchtools.mlr-org.com/dev/reference/getStatus.md),
[`grepLogs()`](https://batchtools.mlr-org.com/dev/reference/grepLogs.md),
[`killJobs()`](https://batchtools.mlr-org.com/dev/reference/killJobs.md),
[`resetJobs()`](https://batchtools.mlr-org.com/dev/reference/resetJobs.md),
[`showLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md),
[`testJob()`](https://batchtools.mlr-org.com/dev/reference/testJob.md)

## Examples

``` r
sitrep()
#> Setup for new registries
#>   Config file: none found
#>   Backend    : Interactive, 1 job at a time on this machine, not on a cluster
#>   Template   : -
#>   Resources  : -
#> Current registry
#>   File dir   : /tmp/Rtmp0P3yg5/registry1b2c6114db73
#>   Config file: -
#>   Backend    : Interactive, 1 job at a time on this machine, not on a cluster
#>   Template   : -
#>   Resources  : -
#> System
#>   Scheduler  : no command found
#>   Versions   : batchtools 0.10.0.9000, R 4.6.2, Linux 7.0.0-1024-azure
#> Problems
#>   * No configuration file found, so new registries use the default: jobs run
#>     one after another in this R session. See vignette("batchtools"), section
#>     "Setup".
```

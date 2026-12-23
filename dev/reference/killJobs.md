# Kill Jobs

Kill jobs which are currently running on the batch system.

In case of an error when killing, the function tries - after a short
sleep - to kill the remaining batch jobs again. If this fails three
times for some jobs, the function gives up. Jobs that could be
successfully killed are reset in the
[Registry](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md).

## Usage

``` r
killJobs(ids = NULL, reg = getDefaultRegistry())
```

## Arguments

- ids:

  ([`base::data.frame()`](https://rdrr.io/r/base/data.frame.html) or
  `integer`)  
  A [`base::data.frame()`](https://rdrr.io/r/base/data.frame.html) (or
  [`data.table::data.table()`](https://rdrr.io/pkg/data.table/man/data.table.html))
  with a column named “job.id”. Alternatively, you may also pass a
  vector of integerish job ids. If not set, defaults to the return value
  of
  [`findOnSystem()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md).
  Invalid ids are ignored.

- reg:

  ([Registry](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md))  
  Registry. If not explicitly passed, uses the default registry (see
  [`setDefaultRegistry()`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)).

## Value

([`data.table::data.table()`](https://rdrr.io/pkg/data.table/man/data.table.html))
with columns “job.id”, the corresponding “batch.id” and the logical flag
“killed” indicating success.

## See also

Other debug:
[`getErrorMessages()`](https://batchtools.mlr-org.com/dev/reference/getErrorMessages.md),
[`getStatus()`](https://batchtools.mlr-org.com/dev/reference/getStatus.md),
[`grepLogs()`](https://batchtools.mlr-org.com/dev/reference/grepLogs.md),
[`resetJobs()`](https://batchtools.mlr-org.com/dev/reference/resetJobs.md),
[`showLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md),
[`sitrep()`](https://batchtools.mlr-org.com/dev/reference/sitrep.md),
[`testJob()`](https://batchtools.mlr-org.com/dev/reference/testJob.md)

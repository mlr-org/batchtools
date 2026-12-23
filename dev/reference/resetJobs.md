# Reset the Computational State of Jobs

Resets the computational state of jobs in the
[Registry](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md).
This function automatically checks if any of the jobs to reset is either
pending or running. However, if the implemented heuristic fails, this
can lead to inconsistencies in the data base. Use with care while jobs
are running.

## Usage

``` r
resetJobs(ids = NULL, reg = getDefaultRegistry())
```

## Arguments

- ids:

  ([`base::data.frame()`](https://rdrr.io/r/base/data.frame.html) or
  `integer`)  
  A [`base::data.frame()`](https://rdrr.io/r/base/data.frame.html) (or
  [`data.table::data.table()`](https://rdrr.io/pkg/data.table/man/data.table.html))
  with a column named “job.id”. Alternatively, you may also pass a
  vector of integerish job ids. If not set, defaults to no job. Invalid
  ids are ignored.

- reg:

  ([Registry](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md))  
  Registry. If not explicitly passed, uses the default registry (see
  [`setDefaultRegistry()`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)).

## Value

([`data.table::data.table()`](https://rdrr.io/pkg/data.table/man/data.table.html))
of job ids which have been reset. See
[JoinTables](https://batchtools.mlr-org.com/dev/reference/JoinTables.md)
for examples on working with job tables.

## See also

Other debug:
[`getErrorMessages()`](https://batchtools.mlr-org.com/dev/reference/getErrorMessages.md),
[`getStatus()`](https://batchtools.mlr-org.com/dev/reference/getStatus.md),
[`grepLogs()`](https://batchtools.mlr-org.com/dev/reference/grepLogs.md),
[`killJobs()`](https://batchtools.mlr-org.com/dev/reference/killJobs.md),
[`showLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md),
[`sitrep()`](https://batchtools.mlr-org.com/dev/reference/sitrep.md),
[`testJob()`](https://batchtools.mlr-org.com/dev/reference/testJob.md)

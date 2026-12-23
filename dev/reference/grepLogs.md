# Grep Log Files for a Pattern

Crawls through log files and reports jobs with lines matching the
`pattern`. See
[`showLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md)
for an example.

## Usage

``` r
grepLogs(
  ids = NULL,
  pattern,
  ignore.case = FALSE,
  fixed = FALSE,
  reg = getDefaultRegistry()
)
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
  [`findStarted()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md).
  Invalid ids are ignored.

- pattern:

  (`character(1L)`)  
  Regular expression or string (see `fixed`).

- ignore.case:

  (`logical(1L)`)  
  If `TRUE` the match will be performed case insensitively.

- fixed:

  (`logical(1L)`)  
  If `FALSE` (default), `pattern` is a regular expression and a fixed
  string otherwise.

- reg:

  ([Registry](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md))  
  Registry. If not explicitly passed, uses the default registry (see
  [`setDefaultRegistry()`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)).

## Value

([`data.table::data.table()`](https://rdrr.io/pkg/data.table/man/data.table.html))
with columns “job.id” and “message”.

## See also

Other debug:
[`getErrorMessages()`](https://batchtools.mlr-org.com/dev/reference/getErrorMessages.md),
[`getStatus()`](https://batchtools.mlr-org.com/dev/reference/getStatus.md),
[`killJobs()`](https://batchtools.mlr-org.com/dev/reference/killJobs.md),
[`resetJobs()`](https://batchtools.mlr-org.com/dev/reference/resetJobs.md),
[`showLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md),
[`sitrep()`](https://batchtools.mlr-org.com/dev/reference/sitrep.md),
[`testJob()`](https://batchtools.mlr-org.com/dev/reference/testJob.md)

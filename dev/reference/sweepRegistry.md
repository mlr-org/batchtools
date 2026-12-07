# Check Consistency and Remove Obsolete Information

Canceled jobs and jobs submitted multiple times may leave stray files
behind. Job collection files and job scripts in the “jobs” directory are
kept after the jobs ran, so that requeued jobs can read them again. This
function checks the registry for consistency and removes obsolete files
and redundant data base entries.

## Usage

``` r
sweepRegistry(reg = getDefaultRegistry())
```

## Arguments

- reg:

  \[[`Registry`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)\]  
  Registry. If not explicitly passed, uses the default registry (see
  [`setDefaultRegistry`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)).

## See also

Other Registry:
[`clearRegistry()`](https://batchtools.mlr-org.com/dev/reference/clearRegistry.md),
[`getDefaultRegistry()`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md),
[`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md),
[`makeRegistry()`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md),
[`removeRegistry()`](https://batchtools.mlr-org.com/dev/reference/removeRegistry.md),
[`saveRegistry()`](https://batchtools.mlr-org.com/dev/reference/saveRegistry.md),
[`syncRegistry()`](https://batchtools.mlr-org.com/dev/reference/syncRegistry.md)

# Remove All Jobs

Removes all jobs from a registry and calls
[`sweepRegistry`](https://batchtools.mlr-org.com/dev/reference/sweepRegistry.md).

## Usage

``` r
clearRegistry(reg = getDefaultRegistry())
```

## Arguments

- reg:

  \[[`Registry`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)\]  
  Registry. If not explicitly passed, uses the default registry (see
  [`setDefaultRegistry`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)).

## See also

Other Registry:
[`getDefaultRegistry()`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md),
[`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md),
[`makeRegistry()`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md),
[`removeRegistry()`](https://batchtools.mlr-org.com/dev/reference/removeRegistry.md),
[`saveRegistry()`](https://batchtools.mlr-org.com/dev/reference/saveRegistry.md),
[`sweepRegistry()`](https://batchtools.mlr-org.com/dev/reference/sweepRegistry.md),
[`syncRegistry()`](https://batchtools.mlr-org.com/dev/reference/syncRegistry.md)

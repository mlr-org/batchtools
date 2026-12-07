# Get and Set the Default Registry

`getDefaultRegistry` returns the registry currently set as default (or
stops with an exception if none is set). `setDefaultRegistry` sets a
registry as default.

## Usage

``` r
getDefaultRegistry()

setDefaultRegistry(reg)
```

## Arguments

- reg:

  \[[`Registry`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)\]  
  Registry. If not explicitly passed, uses the default registry (see
  `setDefaultRegistry`).

## See also

Other Registry:
[`clearRegistry()`](https://batchtools.mlr-org.com/dev/reference/clearRegistry.md),
[`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md),
[`makeRegistry()`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md),
[`removeRegistry()`](https://batchtools.mlr-org.com/dev/reference/removeRegistry.md),
[`saveRegistry()`](https://batchtools.mlr-org.com/dev/reference/saveRegistry.md),
[`sweepRegistry()`](https://batchtools.mlr-org.com/dev/reference/sweepRegistry.md),
[`syncRegistry()`](https://batchtools.mlr-org.com/dev/reference/syncRegistry.md)

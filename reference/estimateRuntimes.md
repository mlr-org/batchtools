# Estimate Remaining Runtimes

Estimates the runtimes of jobs using the random forest implemented in
ranger. Observed runtimes are retrieved from the
[`Registry`](https://batchtools.mlr-org.com/reference/makeRegistry.md)
and runtimes are predicted for unfinished jobs.

The estimated remaining time is calculated in the `print` method. You
may also pass `n` here to determine the number of parallel jobs which is
then used in a simple Longest Processing Time (LPT) algorithm to give an
estimate for the parallel runtime.

## Usage

``` r
estimateRuntimes(tab, ..., reg = getDefaultRegistry())

# S3 method for class 'RuntimeEstimate'
print(x, n = 1L, ...)
```

## Arguments

- tab:

  \[[`data.table`](https://rdrr.io/pkg/data.table/man/data.table.html)\]  
  Table with column “job.id” and additional columns to predict the
  runtime. Observed runtimes will be looked up in the registry and serve
  as dependent variable. All columns in `tab` except “job.id” will be
  passed to
  [`ranger`](http://imbs-hl.github.io/ranger/reference/ranger.md) as
  independent variables to fit the model.

- ...:

  \[ANY\]  
  Additional parameters passed to
  [`ranger`](http://imbs-hl.github.io/ranger/reference/ranger.md).
  Ignored for the `print` method.

- reg:

  \[[`Registry`](https://batchtools.mlr-org.com/reference/makeRegistry.md)\]  
  Registry. If not explicitly passed, uses the default registry (see
  [`setDefaultRegistry`](https://batchtools.mlr-org.com/reference/getDefaultRegistry.md)).

- x:

  \[`RuntimeEstimate`\]  
  Object to print.

- n:

  \[`integer(1)`\]  
  Number of parallel jobs to assume for runtime estimation.

## Value

\[`RuntimeEstimate`\] which is a `list` with two named elements:
“runtimes” is a
[`data.table`](https://rdrr.io/pkg/data.table/man/data.table.html) with
columns “job.id”, “runtime” (in seconds) and “type” (“estimated” if
runtime is estimated, “observed” if runtime was observed). The other
element of the list named “model”\] contains the fitted random forest
object.

## See also

[`binpack`](https://batchtools.mlr-org.com/reference/chunk.md) and
[`lpt`](https://batchtools.mlr-org.com/reference/chunk.md) to chunk jobs
according to their estimated runtimes.

## Examples

``` r
# Create a simple toy registry
set.seed(1)
tmp = makeExperimentRegistry(file.dir = NA, make.default = FALSE, seed = 1)
#> No readable configuration file found
#> Created registry in '/tmp/batchtools-example/reg' using cluster functions 'Interactive'
addProblem(name = "iris", data = iris, fun = function(data, ...) nrow(data), reg = tmp)
#> Adding problem 'iris'
addAlgorithm(name = "nrow", function(instance, ...) nrow(instance), reg = tmp)
#> Adding algorithm 'nrow'
addAlgorithm(name = "ncol", function(instance, ...) ncol(instance), reg = tmp)
#> Adding algorithm 'ncol'
addExperiments(algo.designs = list(nrow = data.table::CJ(x = 1:50, y = letters[1:5])), reg = tmp)
#> Adding 250 experiments ('iris'[1] x 'nrow'[250] x repls[1]) ...
addExperiments(algo.designs = list(ncol = data.table::CJ(x = 1:50, y = letters[1:5])), reg = tmp)
#> Adding 250 experiments ('iris'[1] x 'ncol'[250] x repls[1]) ...

# We use the job parameters to predict runtimes
tab = unwrap(getJobPars(reg = tmp))

# First we need to submit some jobs so that the forest can train on some data.
# Thus, we just sample some jobs from the registry while grouping by factor variables.
library(data.table)
ids = tab[, .SD[sample(nrow(.SD), 5)], by = c("problem", "algorithm", "y")]
setkeyv(ids, "job.id")
submitJobs(ids, reg = tmp)
#> Submitting 50 jobs in 50 chunks using cluster functions 'Interactive' ...
waitForJobs(reg = tmp)
#> [1] TRUE

# We "simulate" some more realistic runtimes here to demonstrate the functionality:
# - Algorithm "ncol" is 5 times more expensive than "nrow"
# - x has no effect on the runtime
# - If y is "a" or "b", the runtimes are really high
runtime = function(algorithm, x, y) {
  ifelse(algorithm == "nrow", 100L, 500L) + 1000L * (y %in% letters[1:2])
}
tmp$status[ids, done := done + tab[ids, runtime(algorithm, x, y)]]
#> Key: <job.id>
#>      job.id def.id  submitted    started       done  error mem.used resource.id
#>       <int>  <int>      <num>      <num>      <num> <char>    <num>       <int>
#>   1:      1      1         NA         NA         NA   <NA>       NA          NA
#>   2:      2      2         NA         NA         NA   <NA>       NA          NA
#>   3:      3      3         NA         NA         NA   <NA>       NA          NA
#>   4:      4      4         NA         NA         NA   <NA>       NA          NA
#>   5:      5      5         NA         NA         NA   <NA>       NA          NA
#>  ---                                                                           
#> 496:    496    496         NA         NA         NA   <NA>       NA          NA
#> 497:    497    497         NA         NA         NA   <NA>       NA          NA
#> 498:    498    498         NA         NA         NA   <NA>       NA          NA
#> 499:    499    499 1796569604 1796569604 1796570104   <NA>       NA           1
#> 500:    500    500         NA         NA         NA   <NA>       NA          NA
#>           batch.id log.file                            job.hash job.name  repl
#>             <char>   <char>                              <char>   <char> <int>
#>   1:          <NA>     <NA>                                <NA>     <NA>     1
#>   2:          <NA>     <NA>                                <NA>     <NA>     1
#>   3:          <NA>     <NA>                                <NA>     <NA>     1
#>   4:          <NA>     <NA>                                <NA>     <NA>     1
#>   5:          <NA>     <NA>                                <NA>     <NA>     1
#>  ---                                                                          
#> 496:          <NA>     <NA>                                <NA>     <NA>     1
#> 497:          <NA>     <NA>                                <NA>     <NA>     1
#> 498:          <NA>     <NA>                                <NA>     <NA>     1
#> 499: cfInteractive     <NA> job80379a0b1823219c15ee60dedee4da6c     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0351 secs
#>  2:     42    iris      nrow     9      b 1100.0402 secs
#>  3:     47    iris      nrow    10      b 1100.0359 secs
#>  4:     66    iris      nrow    14      a 1100.0364 secs
#>  5:     73    iris      nrow    15      c  100.0355 secs
#>  6:     75    iris      nrow    15      e  100.0353 secs
#>  7:     86    iris      nrow    18      a 1100.0353 secs
#>  8:    100    iris      nrow    20      e  100.0354 secs
#>  9:    101    iris      nrow    21      a 1100.0355 secs
#> 10:    103    iris      nrow    21      c  100.0355 secs
#> 11:    123    iris      nrow    25      c  100.0357 secs
#> 12:    125    iris      nrow    25      e  100.0355 secs
#> 13:    161    iris      nrow    33      a 1100.0394 secs
#> 14:    165    iris      nrow    33      e  100.0355 secs
#> 15:    169    iris      nrow    34      d  100.0363 secs
#> 16:    183    iris      nrow    37      c  100.0358 secs
#> 17:    184    iris      nrow    37      d  100.0357 secs
#> 18:    203    iris      nrow    41      c  100.0358 secs
#> 19:    207    iris      nrow    42      b 1100.0355 secs
#> 20:    209    iris      nrow    42      d  100.0351 secs
#> 21:    220    iris      nrow    44      e  100.0361 secs
#> 22:    227    iris      nrow    46      b 1100.0357 secs
#> 23:    229    iris      nrow    46      d  100.0357 secs
#> 24:    231    iris      nrow    47      a 1100.0400 secs
#> 25:    244    iris      nrow    49      d  100.0356 secs
#> 26:    260    iris      ncol     2      e  500.0358 secs
#> 27:    276    iris      ncol     6      a 1500.0354 secs
#> 28:    278    iris      ncol     6      c  500.0355 secs
#> 29:    279    iris      ncol     6      d  500.0396 secs
#> 30:    296    iris      ncol    10      a 1500.0358 secs
#> 31:    320    iris      ncol    14      e  500.0360 secs
#> 32:    340    iris      ncol    18      e  500.0358 secs
#> 33:    347    iris      ncol    20      b 1500.0359 secs
#> 34:    363    iris      ncol    23      c  500.0400 secs
#> 35:    369    iris      ncol    24      d  500.0360 secs
#> 36:    373    iris      ncol    25      c  500.0357 secs
#> 37:    387    iris      ncol    28      b 1500.0353 secs
#> 38:    410    iris      ncol    32      e  500.0355 secs
#> 39:    421    iris      ncol    35      a 1500.0496 secs
#> 40:    436    iris      ncol    38      a 1500.0361 secs
#> 41:    444    iris      ncol    39      d  500.0350 secs
#> 42:    448    iris      ncol    40      c  500.0357 secs
#> 43:    456    iris      ncol    42      a 1500.0356 secs
#> 44:    459    iris      ncol    42      d  500.0354 secs
#> 45:    467    iris      ncol    44      b 1500.0429 secs
#> 46:    468    iris      ncol    44      c  500.0366 secs
#> 47:    475    iris      ncol    45      e  500.0355 secs
#> 48:    482    iris      ncol    47      b 1500.0352 secs
#> 49:    492    iris      ncol    49      b 1500.0360 secs
#> 50:    499    iris      ncol    50      d  500.0358 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 35m 22.0s
#>   Total    : 4d 03h 18m 43.9s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1104.0506
#>   2:      2    iris      nrow     1      b estimated 1088.0048
#>   3:      3    iris      nrow     1      c estimated  337.8027
#>   4:      4    iris      nrow     1      d estimated  319.8684
#>   5:      5    iris      nrow     1      e estimated  318.8456
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1386.9518
#> 497:    497    iris      ncol    50      b estimated 1393.4809
#> 498:    498    iris      ncol    50      c estimated  614.7336
#> 499:    499    iris      ncol    50      d  observed  500.0358
#> 500:    500    iris      ncol    50      e estimated  576.2854
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 35m 22.0s
#>   Parallel : 0d 08h 58m 13.8s
#>   Total    : 4d 03h 18m 43.9s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.4129
#>   2:    461 estimated 1420.0194
#>   3:    462 estimated 1416.1179
#>   4:    472 estimated 1416.1114
#>   5:    457 estimated 1415.3179
#>  ---                           
#> 446:    199 estimated  133.1053
#> 447:    194 estimated  132.9454
#> 448:    204 estimated  132.1950
#> 449:    174 estimated  131.6233
#> 450:    179 estimated  130.4766
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.0506    48
#>   2:      2 estimated 1088.0048    52
#>   3:      3 estimated  337.8027    54
#>   4:      4 estimated  319.8684    33
#>   5:      5 estimated  318.8456    70
#>  ---                                 
#> 446:    495 estimated  581.2200    16
#> 447:    496 estimated 1386.9518    18
#> 448:    497 estimated 1393.4809    13
#> 449:    498 estimated  614.7336     4
#> 450:    500 estimated  576.2854    26
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.0506    48
#>   2:      2 estimated 1088.0048    52
#>   3:      3 estimated  337.8027    54
#>   4:      4 estimated  319.8684    33
#>   5:      5 estimated  318.8456    70
#>  ---                                 
#> 446:    495 estimated  581.2200    16
#> 447:    496 estimated 1386.9518    18
#> 448:    497 estimated 1393.4809    13
#> 449:    498 estimated  614.7336     4
#> 450:    500 estimated  576.2854    26
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3486.875
#>  2:    52 3599.667
#>  3:    54 3588.323
#>  4:    33 3596.241
#>  5:    70 3492.311
#>  6:    49 3480.513
#>  7:    55 3582.197
#>  8:    67 3498.420
#>  9:    71 3490.420
#> 10:    53 3599.233
#> 11:    56 3573.704
#> 12:    68 3496.322
#> 13:    72 3484.269
#> 14:    57 3564.925
#> 15:    69 3495.420
#> 16:    73 3479.044
#> 17:    46 3518.863
#> 18:    50 3599.672
#> 19:    38 3594.297
#> 20:    62 3523.789
#> 21:    65 3511.929
#> 22:    43 3566.772
#> 23:    63 3520.805
#> 24:    66 3508.141
#> 25:    42 3576.795
#> 26:    60 3536.304
#> 27:    35 3599.585
#> 28:    47 3494.492
#> 29:    39 3593.195
#> 30:    37 3593.875
#> 31:    41 3581.950
#> 32:    36 3599.711
#> 33:    40 3585.062
#> 34:    58 3553.073
#> 35:    59 3543.917
#> 36:    44 3530.810
#> 37:    61 3526.545
#> 38:    64 3517.241
#> 39:    45 3530.010
#> 40:    34 3599.471
#> 41:    51 3599.791
#> 42:    27 3597.175
#> 43:    25 3592.531
#> 44:    24 3599.141
#> 45:    26 3599.740
#> 46:    29 3565.838
#> 47:    28 3571.106
#> 48:    75 3599.449
#> 49:     6 3593.513
#> 50:    74 3471.301
#> 51:     8 3594.631
#> 52:    20 3522.627
#> 53:    31 3599.886
#> 54:     7 3595.897
#> 55:     5 3596.333
#> 56:    12 3562.987
#> 57:    11 3572.288
#> 58:    10 3577.015
#> 59:    32 3599.753
#> 60:     4 3598.278
#> 61:    79 3495.938
#> 62:    81 3474.953
#> 63:    82 3599.632
#> 64:    78 3506.739
#> 65:     3 3596.882
#> 66:    85 3583.301
#> 67:    88 3561.154
#> 68:    91 2029.167
#> 69:    80 3484.445
#> 70:    87 3569.432
#> 71:    86 3576.867
#> 72:    77 3523.667
#> 73:    76 3582.770
#> 74:    83 3599.665
#> 75:    89 3550.182
#> 76:     2 3599.907
#> 77:    90 3523.738
#> 78:    84 3592.621
#> 79:     1 3598.937
#> 80:     9 3585.218
#> 81:    22 3596.988
#> 82:    18 3576.563
#> 83:    13 3599.008
#> 84:    23 3591.273
#> 85:    19 3572.438
#> 86:    14 3595.006
#> 87:    21 3597.997
#> 88:    17 3582.717
#> 89:    30 3562.097
#> 90:    16 3593.391
#> 91:    15 3595.883
#>     chunk  runtime
#>     <int>    <num>
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into 10 chunks with similar runtime
ids = est$runtimes[type == "estimated"]
ids[, chunk := lpt(runtime, 10)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.0506     5
#>   2:      2 estimated 1088.0048     4
#>   3:      3 estimated  337.8027     3
#>   4:      4 estimated  319.8684     4
#>   5:      5 estimated  318.8456     2
#>  ---                                 
#> 446:    495 estimated  581.2200     5
#> 447:    496 estimated 1386.9518     2
#> 448:    497 estimated 1393.4809     3
#> 449:    498 estimated  614.7336     9
#> 450:    500 estimated  576.2854     5
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     5 32214.26
#>  2:     4 32222.52
#>  3:     3 32215.22
#>  4:     2 32279.72
#>  5:     1 32279.81
#>  6:     8 32293.01
#>  7:     6 32293.80
#>  8:     7 32293.68
#>  9:    10 32214.24
#> 10:     9 32215.78
```

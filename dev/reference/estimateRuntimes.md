# Estimate Remaining Runtimes

Estimates the runtimes of jobs using the random forest implemented in
ranger. Observed runtimes are retrieved from the
[`Registry`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)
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

  \[[`Registry`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)\]  
  Registry. If not explicitly passed, uses the default registry (see
  [`setDefaultRegistry`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)).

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

[`binpack`](https://batchtools.mlr-org.com/dev/reference/chunk.md) and
[`lpt`](https://batchtools.mlr-org.com/dev/reference/chunk.md) to chunk
jobs according to their estimated runtimes.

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
#> 499:    499    499 1796604070 1796604070 1796604570   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job056719e7a71a6bef1c16570b8a2252c7     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0355 secs
#>  2:     42    iris      nrow     9      b 1100.0354 secs
#>  3:     47    iris      nrow    10      b 1100.0362 secs
#>  4:     66    iris      nrow    14      a 1100.0350 secs
#>  5:     73    iris      nrow    15      c  100.0359 secs
#>  6:     75    iris      nrow    15      e  100.0360 secs
#>  7:     86    iris      nrow    18      a 1100.0390 secs
#>  8:    100    iris      nrow    20      e  100.0351 secs
#>  9:    101    iris      nrow    21      a 1100.0353 secs
#> 10:    103    iris      nrow    21      c  100.0355 secs
#> 11:    123    iris      nrow    25      c  100.0354 secs
#> 12:    125    iris      nrow    25      e  100.0353 secs
#> 13:    161    iris      nrow    33      a 1100.0392 secs
#> 14:    165    iris      nrow    33      e  100.0348 secs
#> 15:    169    iris      nrow    34      d  100.0349 secs
#> 16:    183    iris      nrow    37      c  100.0348 secs
#> 17:    184    iris      nrow    37      d  100.0349 secs
#> 18:    203    iris      nrow    41      c  100.0350 secs
#> 19:    207    iris      nrow    42      b 1100.0348 secs
#> 20:    209    iris      nrow    42      d  100.0350 secs
#> 21:    220    iris      nrow    44      e  100.0348 secs
#> 22:    227    iris      nrow    46      b 1100.0352 secs
#> 23:    229    iris      nrow    46      d  100.0350 secs
#> 24:    231    iris      nrow    47      a 1100.0389 secs
#> 25:    244    iris      nrow    49      d  100.0347 secs
#> 26:    260    iris      ncol     2      e  500.0353 secs
#> 27:    276    iris      ncol     6      a 1500.0351 secs
#> 28:    278    iris      ncol     6      c  500.0349 secs
#> 29:    279    iris      ncol     6      d  500.0350 secs
#> 30:    296    iris      ncol    10      a 1500.0353 secs
#> 31:    320    iris      ncol    14      e  500.0358 secs
#> 32:    340    iris      ncol    18      e  500.0358 secs
#> 33:    347    iris      ncol    20      b 1500.0365 secs
#> 34:    363    iris      ncol    23      c  500.0362 secs
#> 35:    369    iris      ncol    24      d  500.0386 secs
#> 36:    373    iris      ncol    25      c  500.0359 secs
#> 37:    387    iris      ncol    28      b 1500.0356 secs
#> 38:    410    iris      ncol    32      e  500.0356 secs
#> 39:    421    iris      ncol    35      a 1500.0353 secs
#> 40:    436    iris      ncol    38      a 1500.0400 secs
#> 41:    444    iris      ncol    39      d  500.0350 secs
#> 42:    448    iris      ncol    40      c  500.0350 secs
#> 43:    456    iris      ncol    42      a 1500.0364 secs
#> 44:    459    iris      ncol    42      d  500.0351 secs
#> 45:    467    iris      ncol    44      b 1500.0352 secs
#> 46:    468    iris      ncol    44      c  500.0349 secs
#> 47:    475    iris      ncol    45      e  500.0357 secs
#> 48:    482    iris      ncol    47      b 1500.0355 secs
#> 49:    492    iris      ncol    49      b 1500.0386 secs
#> 50:    499    iris      ncol    50      d  500.0354 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 35m 22.5s
#>   Total    : 4d 03h 18m 44.3s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1103.4900
#>   2:      2    iris      nrow     1      b estimated 1087.2838
#>   3:      3    iris      nrow     1      c estimated  337.5622
#>   4:      4    iris      nrow     1      d estimated  318.9078
#>   5:      5    iris      nrow     1      e estimated  317.7519
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.7559
#> 497:    497    iris      ncol    50      b estimated 1394.6454
#> 498:    498    iris      ncol    50      c estimated  616.2179
#> 499:    499    iris      ncol    50      d  observed  500.0354
#> 500:    500    iris      ncol    50      e estimated  576.8101
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 35m 22.5s
#>   Parallel : 0d 08h 58m 13.2s
#>   Total    : 4d 03h 18m 44.3s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.5361
#>   2:    461 estimated 1422.1428
#>   3:    462 estimated 1418.0414
#>   4:    457 estimated 1418.0414
#>   5:    472 estimated 1416.9948
#>  ---                           
#> 446:    194 estimated  133.0780
#> 447:    185 estimated  133.0621
#> 448:    174 estimated  131.6225
#> 449:    204 estimated  131.5277
#> 450:    179 estimated  130.4758
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4900    48
#>   2:      2 estimated 1087.2838    52
#>   3:      3 estimated  337.5622    53
#>   4:      4 estimated  318.9078    33
#>   5:      5 estimated  317.7519    70
#>  ---                                 
#> 446:    495 estimated  582.5447    15
#> 447:    496 estimated 1387.7559    18
#> 448:    497 estimated 1394.6454    13
#> 449:    498 estimated  616.2179     4
#> 450:    500 estimated  576.8101    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4900    48
#>   2:      2 estimated 1087.2838    52
#>   3:      3 estimated  337.5622    53
#>   4:      4 estimated  318.9078    33
#>   5:      5 estimated  317.7519    70
#>  ---                                 
#> 446:    495 estimated  582.5447    15
#> 447:    496 estimated 1387.7559    18
#> 448:    497 estimated 1394.6454    13
#> 449:    498 estimated  616.2179     4
#> 450:    500 estimated  576.8101    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3487.089
#>  2:    52 3597.326
#>  3:    53 3597.598
#>  4:    33 3598.173
#>  5:    70 3491.882
#>  6:    49 3478.031
#>  7:    54 3587.650
#>  8:    34 3595.040
#>  9:    71 3490.764
#> 10:    55 3585.162
#> 11:    68 3498.746
#> 12:    72 3487.505
#> 13:    56 3578.351
#> 14:    69 3495.140
#> 15:    73 3479.965
#> 16:    46 3518.249
#> 17:    50 3597.486
#> 18:    38 3599.214
#> 19:    63 3516.563
#> 20:    66 3507.424
#> 21:    43 3559.588
#> 22:    64 3513.870
#> 23:    67 3505.193
#> 24:    42 3569.388
#> 25:    36 3599.954
#> 26:    61 3530.412
#> 27:    47 3494.866
#> 28:    39 3598.311
#> 29:    37 3599.667
#> 30:    58 3552.475
#> 31:    41 3577.003
#> 32:    57 3564.341
#> 33:    60 3538.039
#> 34:    40 3580.583
#> 35:    59 3545.061
#> 36:    44 3525.811
#> 37:    35 3596.348
#> 38:    51 3599.016
#> 39:    45 3524.708
#> 40:    62 3520.750
#> 41:    65 3511.587
#> 42:    28 3598.059
#> 43:    25 3594.765
#> 44:    26 3593.016
#> 45:    29 3587.691
#> 46:    24 3599.036
#> 47:    27 3587.016
#> 48:    75 3599.661
#> 49:    20 3523.093
#> 50:    74 3475.650
#> 51:     9 3589.386
#> 52:    21 3518.811
#> 53:    12 3560.761
#> 54:     8 3597.808
#> 55:     5 3599.414
#> 56:     6 3595.780
#> 57:    10 3579.635
#> 58:    32 3599.314
#> 59:    11 3575.034
#> 60:    80 3479.084
#> 61:     3 3599.928
#> 62:    82 3599.566
#> 63:    78 3503.655
#> 64:    81 3473.377
#> 65:    77 3519.228
#> 66:    84 3587.364
#> 67:    88 3555.150
#> 68:    91 2161.320
#> 69:    83 3599.760
#> 70:    87 3563.731
#> 71:    79 3490.845
#> 72:    76 3583.456
#> 73:    90 3528.575
#> 74:    85 3576.867
#> 75:    86 3569.512
#> 76:    89 3546.235
#> 77:     1 3599.131
#> 78:     2 3599.923
#> 79:     4 3597.692
#> 80:     7 3599.058
#> 81:    22 3599.247
#> 82:    18 3574.822
#> 83:    13 3598.665
#> 84:    23 3592.348
#> 85:    19 3572.362
#> 86:    14 3593.615
#> 87:    31 3548.008
#> 88:    17 3580.711
#> 89:    30 3570.799
#> 90:    15 3596.851
#> 91:    16 3593.349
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
#>   1:      1 estimated 1103.4900     9
#>   2:      2 estimated 1087.2838     4
#>   3:      3 estimated  337.5622     8
#>   4:      4 estimated  318.9078     7
#>   5:      5 estimated  317.7519     2
#>  ---                                 
#> 446:    495 estimated  582.5447     6
#> 447:    496 estimated 1387.7559     9
#> 448:    497 estimated 1394.6454     5
#> 449:    498 estimated  616.2179     7
#> 450:    500 estimated  576.8101    10
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     9 32213.99
#>  2:     4 32293.24
#>  3:     8 32214.73
#>  4:     7 32221.35
#>  5:     2 32280.88
#>  6:    10 32217.18
#>  7:     3 32292.88
#>  8:     1 32280.22
#>  9:     6 32293.11
#> 10:     5 32214.92
```

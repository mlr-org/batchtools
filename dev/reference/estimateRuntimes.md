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
element of the list named “model” contains the fitted random forest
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
#> 499:    499    499 1796749086 1796749086 1796749586   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job6d133afbb077f1d04ac43fcf7da1734f     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0350 secs
#>  2:     42    iris      nrow     9      b 1100.0348 secs
#>  3:     47    iris      nrow    10      b 1100.0354 secs
#>  4:     66    iris      nrow    14      a 1100.0352 secs
#>  5:     73    iris      nrow    15      c  100.0360 secs
#>  6:     75    iris      nrow    15      e  100.0359 secs
#>  7:     86    iris      nrow    18      a 1100.0391 secs
#>  8:    100    iris      nrow    20      e  100.0347 secs
#>  9:    101    iris      nrow    21      a 1100.0356 secs
#> 10:    103    iris      nrow    21      c  100.0349 secs
#> 11:    123    iris      nrow    25      c  100.0353 secs
#> 12:    125    iris      nrow    25      e  100.0406 secs
#> 13:    161    iris      nrow    33      a 1100.0394 secs
#> 14:    165    iris      nrow    33      e  100.0351 secs
#> 15:    169    iris      nrow    34      d  100.0352 secs
#> 16:    183    iris      nrow    37      c  100.0351 secs
#> 17:    184    iris      nrow    37      d  100.0350 secs
#> 18:    203    iris      nrow    41      c  100.0350 secs
#> 19:    207    iris      nrow    42      b 1100.0352 secs
#> 20:    209    iris      nrow    42      d  100.0353 secs
#> 21:    220    iris      nrow    44      e  100.0350 secs
#> 22:    227    iris      nrow    46      b 1100.0351 secs
#> 23:    229    iris      nrow    46      d  100.0348 secs
#> 24:    231    iris      nrow    47      a 1100.0392 secs
#> 25:    244    iris      nrow    49      d  100.0350 secs
#> 26:    260    iris      ncol     2      e  500.0353 secs
#> 27:    276    iris      ncol     6      a 1500.0350 secs
#> 28:    278    iris      ncol     6      c  500.0360 secs
#> 29:    279    iris      ncol     6      d  500.0348 secs
#> 30:    296    iris      ncol    10      a 1500.0347 secs
#> 31:    320    iris      ncol    14      e  500.0351 secs
#> 32:    340    iris      ncol    18      e  500.0349 secs
#> 33:    347    iris      ncol    20      b 1500.0354 secs
#> 34:    363    iris      ncol    23      c  500.0348 secs
#> 35:    369    iris      ncol    24      d  500.0383 secs
#> 36:    373    iris      ncol    25      c  500.0353 secs
#> 37:    387    iris      ncol    28      b 1500.0350 secs
#> 38:    410    iris      ncol    32      e  500.0352 secs
#> 39:    421    iris      ncol    35      a 1500.0349 secs
#> 40:    436    iris      ncol    38      a 1500.0401 secs
#> 41:    444    iris      ncol    39      d  500.0351 secs
#> 42:    448    iris      ncol    40      c  500.0353 secs
#> 43:    456    iris      ncol    42      a 1500.0354 secs
#> 44:    459    iris      ncol    42      d  500.0351 secs
#> 45:    467    iris      ncol    44      b 1500.0366 secs
#> 46:    468    iris      ncol    44      c  500.0352 secs
#> 47:    475    iris      ncol    45      e  500.0350 secs
#> 48:    482    iris      ncol    47      b 1500.0374 secs
#> 49:    492    iris      ncol    49      b 1500.0390 secs
#> 50:    499    iris      ncol    50      d  500.0353 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 33m 30.5s
#>   Total    : 4d 03h 16m 52.3s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1103.4898
#>   2:      2    iris      nrow     1      b estimated 1087.2835
#>   3:      3    iris      nrow     1      c estimated  336.2422
#>   4:      4    iris      nrow     1      d estimated  316.1079
#>   5:      5    iris      nrow     1      e estimated  315.2189
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1388.6310
#> 497:    497    iris      ncol    50      b estimated 1395.7208
#> 498:    498    iris      ncol    50      c estimated  617.0929
#> 499:    499    iris      ncol    50      d  observed  500.0353
#> 500:    500    iris      ncol    50      e estimated  577.6849
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 33m 30.5s
#>   Parallel : 0d 08h 58m 6.0s
#>   Total    : 4d 03h 16m 52.3s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1424.2111
#>   2:    461 estimated 1420.8177
#>   3:    472 estimated 1417.8702
#>   4:    462 estimated 1416.9168
#>   5:    457 estimated 1416.9167
#>  ---                           
#> 446:    204 estimated  133.5279
#> 447:    194 estimated  133.0782
#> 448:    185 estimated  133.0627
#> 449:    174 estimated  131.6227
#> 450:    179 estimated  130.4760
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4898    48
#>   2:      2 estimated 1087.2835    52
#>   3:      3 estimated  336.2422    35
#>   4:      4 estimated  316.1079    32
#>   5:      5 estimated  315.2189    31
#>  ---                                 
#> 446:    495 estimated  582.6195    15
#> 447:    496 estimated 1388.6310    15
#> 448:    497 estimated 1395.7208    13
#> 449:    498 estimated  617.0929     4
#> 450:    500 estimated  577.6849    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4898    48
#>   2:      2 estimated 1087.2835    52
#>   3:      3 estimated  336.2422    35
#>   4:      4 estimated  316.1079    32
#>   5:      5 estimated  315.2189    31
#>  ---                                 
#> 446:    495 estimated  582.6195    15
#> 447:    496 estimated 1388.6310    15
#> 448:    497 estimated 1395.7208    13
#> 449:    498 estimated  617.0929     4
#> 450:    500 estimated  577.6849    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3486.527
#>  2:    52 3598.776
#>  3:    35 3599.881
#>  4:    32 3599.364
#>  5:    31 3599.708
#>  6:    49 3481.601
#>  7:    36 3597.811
#>  8:    66 3498.463
#>  9:    69 3490.823
#> 10:    53 3592.266
#> 11:    37 3594.024
#> 12:    67 3496.622
#> 13:    70 3488.798
#> 14:    68 3495.356
#> 15:    71 3487.734
#> 16:    46 3520.087
#> 17:    50 3599.591
#> 18:    42 3570.519
#> 19:    61 3519.751
#> 20:    64 3509.781
#> 21:    43 3566.631
#> 22:    62 3517.049
#> 23:    65 3507.802
#> 24:    41 3579.655
#> 25:    59 3536.715
#> 26:    34 3599.262
#> 27:    47 3494.304
#> 28:    38 3598.036
#> 29:    56 3569.630
#> 30:    40 3586.778
#> 31:    55 3577.324
#> 32:    58 3543.885
#> 33:    39 3591.879
#> 34:    54 3581.403
#> 35:    57 3559.869
#> 36:    44 3531.957
#> 37:    51 3597.172
#> 38:    60 3523.156
#> 39:    45 3531.157
#> 40:    33 3599.919
#> 41:    63 3513.697
#> 42:    27 3595.227
#> 43:    23 3599.282
#> 44:    24 3593.431
#> 45:    25 3596.800
#> 46:    29 3562.009
#> 47:    26 3582.717
#> 48:    75 3599.874
#> 49:    20 3520.484
#> 50:    74 3472.216
#> 51:     8 3594.975
#> 52:     6 3591.655
#> 53:    72 3501.327
#> 54:     7 3596.191
#> 55:    12 3558.491
#> 56:     5 3593.676
#> 57:    10 3578.079
#> 58:    11 3572.423
#> 59:    80 3481.731
#> 60:    82 3598.698
#> 61:    79 3492.533
#> 62:    73 3484.697
#> 63:    78 3506.764
#> 64:    81 3475.388
#> 65:    76 3578.478
#> 66:    87 3572.390
#> 67:    90 3538.724
#> 68:    91 2037.906
#> 69:    77 3523.036
#> 70:    89 3554.510
#> 71:    88 3562.919
#> 72:     4 3595.216
#> 73:    85 3585.561
#> 74:    83 3599.792
#> 75:     3 3599.526
#> 76:    86 3579.205
#> 77:     1 3599.703
#> 78:    84 3594.130
#> 79:     2 3599.723
#> 80:     9 3588.236
#> 81:    22 3598.004
#> 82:    18 3575.187
#> 83:    13 3599.828
#> 84:    21 3598.885
#> 85:    19 3570.494
#> 86:    16 3584.727
#> 87:    30 3549.385
#> 88:    17 3579.761
#> 89:    28 3570.624
#> 90:    14 3597.987
#> 91:    15 3593.166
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
#>   1:      1 estimated 1103.4898     7
#>   2:      2 estimated 1087.2835     1
#>   3:      3 estimated  336.2422     4
#>   4:      4 estimated  316.1079     8
#>   5:      5 estimated  315.2189     7
#>  ---                                 
#> 446:    495 estimated  582.6195    10
#> 447:    496 estimated 1388.6310     1
#> 448:    497 estimated 1395.7208     6
#> 449:    498 estimated  617.0929     5
#> 450:    500 estimated  577.6849     2
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32268.74
#>  2:     1 32286.00
#>  3:     4 32202.06
#>  4:     8 32208.51
#>  5:     3 32201.25
#>  6:     6 32203.08
#>  7:     2 32203.26
#>  8:    10 32285.15
#>  9:     5 32284.15
#> 10:     9 32268.34
```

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
#> 499:    499    499 1796603858 1796603858 1796604358   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobb1feda69b46ccdfbfb5f6402335a593d     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0366 secs
#>  2:     42    iris      nrow     9      b 1100.0374 secs
#>  3:     47    iris      nrow    10      b 1100.0413 secs
#>  4:     66    iris      nrow    14      a 1100.0368 secs
#>  5:     73    iris      nrow    15      c  100.0407 secs
#>  6:     75    iris      nrow    15      e  100.0362 secs
#>  7:     86    iris      nrow    18      a 1100.0368 secs
#>  8:    100    iris      nrow    20      e  100.0364 secs
#>  9:    101    iris      nrow    21      a 1100.0365 secs
#> 10:    103    iris      nrow    21      c  100.0364 secs
#> 11:    123    iris      nrow    25      c  100.0407 secs
#> 12:    125    iris      nrow    25      e  100.0366 secs
#> 13:    161    iris      nrow    33      a 1100.0367 secs
#> 14:    165    iris      nrow    33      e  100.0362 secs
#> 15:    169    iris      nrow    34      d  100.0363 secs
#> 16:    183    iris      nrow    37      c  100.0364 secs
#> 17:    184    iris      nrow    37      d  100.0411 secs
#> 18:    203    iris      nrow    41      c  100.0368 secs
#> 19:    207    iris      nrow    42      b 1100.0368 secs
#> 20:    209    iris      nrow    42      d  100.0368 secs
#> 21:    220    iris      nrow    44      e  100.0371 secs
#> 22:    227    iris      nrow    46      b 1100.0441 secs
#> 23:    229    iris      nrow    46      d  100.0418 secs
#> 24:    231    iris      nrow    47      a 1100.0387 secs
#> 25:    244    iris      nrow    49      d  100.0368 secs
#> 26:    260    iris      ncol     2      e  500.0370 secs
#> 27:    276    iris      ncol     6      a 1500.0414 secs
#> 28:    278    iris      ncol     6      c  500.0379 secs
#> 29:    279    iris      ncol     6      d  500.0383 secs
#> 30:    296    iris      ncol    10      a 1500.0370 secs
#> 31:    320    iris      ncol    14      e  500.0373 secs
#> 32:    340    iris      ncol    18      e  500.0406 secs
#> 33:    347    iris      ncol    20      b 1500.0363 secs
#> 34:    363    iris      ncol    23      c  500.0376 secs
#> 35:    369    iris      ncol    24      d  500.0369 secs
#> 36:    373    iris      ncol    25      c  500.0370 secs
#> 37:    387    iris      ncol    28      b 1500.0387 secs
#> 38:    410    iris      ncol    32      e  500.0381 secs
#> 39:    421    iris      ncol    35      a 1500.0373 secs
#> 40:    436    iris      ncol    38      a 1500.0369 secs
#> 41:    444    iris      ncol    39      d  500.0405 secs
#> 42:    448    iris      ncol    40      c  500.0375 secs
#> 43:    456    iris      ncol    42      a 1500.0373 secs
#> 44:    459    iris      ncol    42      d  500.0365 secs
#> 45:    467    iris      ncol    44      b 1500.0411 secs
#> 46:    468    iris      ncol    44      c  500.0368 secs
#> 47:    475    iris      ncol    45      e  500.0365 secs
#> 48:    482    iris      ncol    47      b 1500.0364 secs
#> 49:    492    iris      ncol    49      b 1500.0411 secs
#> 50:    499    iris      ncol    50      d  500.0365 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.9s
#>   Remaining: 3d 17h 38m 5.1s
#>   Total    : 4d 03h 21m 27.0s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1107.6517
#>   2:      2    iris      nrow     1      b estimated 1091.6066
#>   3:      3    iris      nrow     1      c estimated  338.6049
#>   4:      4    iris      nrow     1      d estimated  319.6037
#>   5:      5    iris      nrow     1      e estimated  317.9138
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1383.5574
#> 497:    497    iris      ncol    50      b estimated 1391.0077
#> 498:    498    iris      ncol    50      c estimated  616.6597
#> 499:    499    iris      ncol    50      d  observed  500.0365
#> 500:    500    iris      ncol    50      e estimated  577.0118
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.9s
#>   Remaining: 3d 17h 38m 5.1s
#>   Parallel : 0d 08h 58m 29.6s
#>   Total    : 4d 03h 21m 27.0s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.0542
#>   2:    461 estimated 1420.6606
#>   3:    462 estimated 1417.6746
#>   4:    457 estimated 1417.6745
#>   5:    487 estimated 1416.5262
#>  ---                           
#> 446:    164 estimated  133.5573
#> 447:    185 estimated  133.4642
#> 448:    204 estimated  131.6061
#> 449:    174 estimated  131.2073
#> 450:    179 estimated  130.0611
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.6517    47
#>   2:      2 estimated 1091.6066    50
#>   3:      3 estimated  338.6049    53
#>   4:      4 estimated  319.6037    33
#>   5:      5 estimated  317.9138    32
#>  ---                                 
#> 446:    495 estimated  583.9464    15
#> 447:    496 estimated 1383.5574    20
#> 448:    497 estimated 1391.0077    14
#> 449:    498 estimated  616.6597     4
#> 450:    500 estimated  577.0118    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.6517    47
#>   2:      2 estimated 1091.6066    50
#>   3:      3 estimated  338.6049    53
#>   4:      4 estimated  319.6037    33
#>   5:      5 estimated  317.9138    32
#>  ---                                 
#> 446:    495 estimated  583.9464    15
#> 447:    496 estimated 1383.5574    20
#> 448:    497 estimated 1391.0077    14
#> 449:    498 estimated  616.6597     4
#> 450:    500 estimated  577.0118    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3495.805
#>  2:    50 3599.982
#>  3:    53 3592.829
#>  4:    33 3598.957
#>  5:    32 3599.893
#>  6:    51 3594.423
#>  7:    54 3584.595
#>  8:    34 3594.178
#>  9:    70 3491.856
#> 10:    48 3494.255
#> 11:    55 3574.861
#> 12:    71 3490.666
#> 13:    56 3566.654
#> 14:    69 3494.589
#> 15:    72 3486.355
#> 16:    46 3521.382
#> 17:    38 3597.859
#> 18:    52 3598.697
#> 19:    67 3507.775
#> 20:    43 3569.326
#> 21:    63 3516.033
#> 22:    68 3504.160
#> 23:    42 3579.126
#> 24:    60 3534.746
#> 25:    62 3523.584
#> 26:    39 3598.721
#> 27:    57 3558.717
#> 28:    59 3540.771
#> 29:    49 3488.182
#> 30:    41 3588.700
#> 31:    37 3599.658
#> 32:    36 3599.527
#> 33:    40 3596.775
#> 34:    58 3544.181
#> 35:    61 3528.417
#> 36:    44 3539.301
#> 37:    35 3594.911
#> 38:    65 3511.969
#> 39:    45 3538.501
#> 40:    64 3512.626
#> 41:    66 3509.780
#> 42:    28 3592.007
#> 43:    25 3594.734
#> 44:    26 3591.294
#> 45:    27 3595.370
#> 46:    24 3598.075
#> 47:    29 3570.406
#> 48:    74 3475.552
#> 49:    75 3599.990
#> 50:    20 3523.117
#> 51:     8 3599.824
#> 52:    31 3599.393
#> 53:    12 3564.504
#> 54:    10 3584.647
#> 55:     5 3599.564
#> 56:     6 3597.805
#> 57:     7 3598.148
#> 58:    11 3575.629
#> 59:    81 3480.466
#> 60:    84 3596.580
#> 61:     4 3598.902
#> 62:    82 3470.578
#> 63:    83 3599.463
#> 64:    73 3490.996
#> 65:    79 3497.859
#> 66:    80 3486.285
#> 67:    76 3584.085
#> 68:    85 3588.102
#> 69:    86 3580.375
#> 70:    91 2307.525
#> 71:    77 3522.128
#> 72:    90 3542.503
#> 73:    89 3556.894
#> 74:    88 3566.322
#> 75:     3 3599.374
#> 76:    78 3508.556
#> 77:    87 3574.089
#> 78:     2 3599.994
#> 79:     9 3594.423
#> 80:    22 3596.604
#> 81:    18 3572.227
#> 82:    13 3597.835
#> 83:    30 3556.935
#> 84:    19 3566.924
#> 85:    16 3586.239
#> 86:    21 3599.375
#> 87:    17 3577.484
#> 88:    23 3598.666
#> 89:    14 3598.898
#> 90:    15 3594.696
#> 91:     1 3470.333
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
#>   1:      1 estimated 1107.6517     1
#>   2:      2 estimated 1091.6066     3
#>   3:      3 estimated  338.6049     1
#>   4:      4 estimated  319.6037     3
#>   5:      5 estimated  317.9138     7
#>  ---                                 
#> 446:    495 estimated  583.9464     7
#> 447:    496 estimated 1383.5574     9
#> 448:    497 estimated 1391.0077     7
#> 449:    498 estimated  616.6597     2
#> 450:    500 estimated  577.0118     6
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32231.99
#>  2:     3 32235.74
#>  3:     7 32297.90
#>  4:     2 32309.63
#>  5:     6 32231.30
#>  6:     4 32231.84
#>  7:    10 32297.68
#>  8:     8 32308.49
#>  9:     5 32309.29
#> 10:     9 32231.24
```

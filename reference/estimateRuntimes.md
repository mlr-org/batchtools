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
#> 499:    499    499 1796512433 1796512433 1796512933   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobbb08b83809fadd1017aa5e62faa0b967     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0345 secs
#>  2:     42    iris      nrow     9      b 1100.0339 secs
#>  3:     47    iris      nrow    10      b 1100.0377 secs
#>  4:     66    iris      nrow    14      a 1100.0350 secs
#>  5:     73    iris      nrow    15      c  100.0349 secs
#>  6:     75    iris      nrow    15      e  100.0337 secs
#>  7:     86    iris      nrow    18      a 1100.0322 secs
#>  8:    100    iris      nrow    20      e  100.0318 secs
#>  9:    101    iris      nrow    21      a 1100.0331 secs
#> 10:    103    iris      nrow    21      c  100.0349 secs
#> 11:    123    iris      nrow    25      c  100.0336 secs
#> 12:    125    iris      nrow    25      e  100.0322 secs
#> 13:    161    iris      nrow    33      a 1100.0317 secs
#> 14:    165    iris      nrow    33      e  100.0366 secs
#> 15:    169    iris      nrow    34      d  100.0348 secs
#> 16:    183    iris      nrow    37      c  100.0353 secs
#> 17:    184    iris      nrow    37      d  100.0338 secs
#> 18:    203    iris      nrow    41      c  100.0327 secs
#> 19:    207    iris      nrow    42      b 1100.0322 secs
#> 20:    209    iris      nrow    42      d  100.0333 secs
#> 21:    220    iris      nrow    44      e  100.0349 secs
#> 22:    227    iris      nrow    46      b 1100.0351 secs
#> 23:    229    iris      nrow    46      d  100.0327 secs
#> 24:    231    iris      nrow    47      a 1100.0337 secs
#> 25:    244    iris      nrow    49      d  100.0365 secs
#> 26:    260    iris      ncol     2      e  500.0355 secs
#> 27:    276    iris      ncol     6      a 1500.0346 secs
#> 28:    278    iris      ncol     6      c  500.0338 secs
#> 29:    279    iris      ncol     6      d  500.0326 secs
#> 30:    296    iris      ncol    10      a 1500.0317 secs
#> 31:    320    iris      ncol    14      e  500.0341 secs
#> 32:    340    iris      ncol    18      e  500.0348 secs
#> 33:    347    iris      ncol    20      b 1500.0340 secs
#> 34:    363    iris      ncol    23      c  500.0323 secs
#> 35:    369    iris      ncol    24      d  500.0319 secs
#> 36:    373    iris      ncol    25      c  500.0345 secs
#> 37:    387    iris      ncol    28      b 1500.0359 secs
#> 38:    410    iris      ncol    32      e  500.0345 secs
#> 39:    421    iris      ncol    35      a 1500.0327 secs
#> 40:    436    iris      ncol    38      a 1500.0323 secs
#> 41:    444    iris      ncol    39      d  500.0361 secs
#> 42:    448    iris      ncol    40      c  500.0345 secs
#> 43:    456    iris      ncol    42      a 1500.0356 secs
#> 44:    459    iris      ncol    42      d  500.0339 secs
#> 45:    467    iris      ncol    44      b 1500.0320 secs
#> 46:    468    iris      ncol    44      c  500.0313 secs
#> 47:    475    iris      ncol    45      e  500.0343 secs
#> 48:    482    iris      ncol    47      b 1500.0344 secs
#> 49:    492    iris      ncol    49      b 1500.0336 secs
#> 50:    499    iris      ncol    50      d  500.0324 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 39m 26.0s
#>   Total    : 4d 03h 22m 47.7s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1107.6480
#>   2:      2    iris      nrow     1      b estimated 1091.6028
#>   3:      3    iris      nrow     1      c estimated  338.7608
#>   4:      4    iris      nrow     1      d estimated  318.7998
#>   5:      5    iris      nrow     1      e estimated  319.0837
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1382.7525
#> 497:    497    iris      ncol    50      b estimated 1389.4424
#> 498:    498    iris      ncol    50      c estimated  618.8154
#> 499:    499    iris      ncol    50      d  observed  500.0324
#> 500:    500    iris      ncol    50      e estimated  579.8081
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 39m 26.0s
#>   Parallel : 0d 08h 58m 38.4s
#>   Total    : 4d 03h 22m 47.7s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.2496
#>   2:    461 estimated 1420.8564
#>   3:    462 estimated 1417.9556
#>   4:    457 estimated 1417.9556
#>   5:    472 estimated 1415.9088
#>  ---                           
#> 446:    185 estimated  132.9613
#> 447:    204 estimated  132.3084
#> 448:    189 estimated  132.2990
#> 449:    174 estimated  130.8818
#> 450:    179 estimated  129.7350
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.6480    47
#>   2:      2 estimated 1091.6028    51
#>   3:      3 estimated  338.7608    54
#>   4:      4 estimated  318.7998    70
#>   5:      5 estimated  319.0837    33
#>  ---                                 
#> 446:    495 estimated  586.7428    14
#> 447:    496 estimated 1382.7525    20
#> 448:    497 estimated 1389.4424    16
#> 449:    498 estimated  618.8154     4
#> 450:    500 estimated  579.8081    18
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.6480    47
#>   2:      2 estimated 1091.6028    51
#>   3:      3 estimated  338.7608    54
#>   4:      4 estimated  318.7998    70
#>   5:      5 estimated  319.0837    33
#>  ---                                 
#> 446:    495 estimated  586.7428    14
#> 447:    496 estimated 1382.7525    20
#> 448:    497 estimated 1389.4424    16
#> 449:    498 estimated  618.8154     4
#> 450:    500 estimated  579.8081    18
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3495.124
#>  2:    51 3596.554
#>  3:    54 3589.734
#>  4:    70 3494.339
#>  5:    33 3598.642
#>  6:    55 3582.266
#>  7:    71 3492.024
#>  8:    34 3593.005
#>  9:    48 3493.618
#> 10:    52 3599.993
#> 11:    56 3569.771
#> 12:    72 3489.453
#> 13:    57 3560.622
#> 14:    73 3484.129
#> 15:    69 3498.308
#> 16:    46 3521.340
#> 17:    50 3599.481
#> 18:    38 3598.608
#> 19:    65 3515.287
#> 20:    35 3595.085
#> 21:    43 3573.116
#> 22:    66 3512.051
#> 23:    36 3593.652
#> 24:    39 3598.994
#> 25:    63 3526.204
#> 26:    53 3599.725
#> 27:    40 3599.375
#> 28:    58 3549.843
#> 29:    37 3599.957
#> 30:    49 3484.992
#> 31:    42 3584.259
#> 32:    60 3537.754
#> 33:    62 3527.175
#> 34:    41 3588.330
#> 35:    59 3540.992
#> 36:    61 3532.904
#> 37:    44 3543.615
#> 38:    64 3516.801
#> 39:    67 3509.333
#> 40:    45 3542.815
#> 41:    68 3507.182
#> 42:    28 3593.127
#> 43:    25 3593.379
#> 44:    26 3590.267
#> 45:    27 3595.341
#> 46:    29 3568.524
#> 47:    24 3599.100
#> 48:    74 3478.436
#> 49:    75 3599.644
#> 50:    20 3521.877
#> 51:    10 3584.140
#> 52:    21 3516.607
#> 53:     5 3599.191
#> 54:     9 3592.722
#> 55:    12 3566.784
#> 56:     6 3597.692
#> 57:    11 3578.156
#> 58:     7 3598.456
#> 59:    32 3599.730
#> 60:    81 3476.247
#> 61:    85 3588.225
#> 62:    84 3599.392
#> 63:    76 3594.625
#> 64:    83 3599.903
#> 65:    79 3497.310
#> 66:    80 3486.701
#> 67:     4 3594.801
#> 68:    87 3569.432
#> 69:    91 2299.331
#> 70:    82 3599.816
#> 71:    78 3507.868
#> 72:    89 3550.459
#> 73:    90 3528.689
#> 74:    86 3576.389
#> 75:    77 3529.095
#> 76:    88 3560.259
#> 77:     3 3599.729
#> 78:     2 3599.924
#> 79:     8 3598.346
#> 80:    22 3599.527
#> 81:    18 3573.570
#> 82:    14 3597.097
#> 83:    30 3558.817
#> 84:    19 3569.063
#> 85:    17 3582.347
#> 86:    31 3550.097
#> 87:    13 3599.201
#> 88:    23 3599.887
#> 89:    15 3599.791
#> 90:    16 3597.552
#> 91:     1 3472.880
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
#>   1:      1 estimated 1107.6480     8
#>   2:      2 estimated 1091.6028     2
#>   3:      3 estimated  338.7608     4
#>   4:      4 estimated  318.7998     6
#>   5:      5 estimated  319.0837     5
#>  ---                                 
#> 446:    495 estimated  586.7428     1
#> 447:    496 estimated 1382.7525     8
#> 448:    497 estimated 1389.4424     1
#> 449:    498 estimated  618.8154     8
#> 450:    500 estimated  579.8081     5
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     8 32317.20
#>  2:     2 32301.23
#>  3:     4 32242.76
#>  4:     6 32301.64
#>  5:     5 32244.94
#>  6:     1 32316.30
#>  7:     3 32318.40
#>  8:     9 32241.23
#>  9:     7 32241.24
#> 10:    10 32241.06
```

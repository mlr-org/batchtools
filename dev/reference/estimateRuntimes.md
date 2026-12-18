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
#> 499:    499    499 1797614944 1797614944 1797615444   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobf5e5ac0e42d8e06b7e8eb8e0e7eab73b     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0254 secs
#>  2:     42    iris      nrow     9      b 1100.0253 secs
#>  3:     47    iris      nrow    10      b 1100.0251 secs
#>  4:     66    iris      nrow    14      a 1100.0252 secs
#>  5:     73    iris      nrow    15      c  100.0254 secs
#>  6:     75    iris      nrow    15      e  100.0252 secs
#>  7:     86    iris      nrow    18      a 1100.0251 secs
#>  8:    100    iris      nrow    20      e  100.0251 secs
#>  9:    101    iris      nrow    21      a 1100.0249 secs
#> 10:    103    iris      nrow    21      c  100.0252 secs
#> 11:    123    iris      nrow    25      c  100.0255 secs
#> 12:    125    iris      nrow    25      e  100.0251 secs
#> 13:    161    iris      nrow    33      a 1100.0248 secs
#> 14:    165    iris      nrow    33      e  100.0289 secs
#> 15:    169    iris      nrow    34      d  100.0251 secs
#> 16:    183    iris      nrow    37      c  100.0252 secs
#> 17:    184    iris      nrow    37      d  100.0251 secs
#> 18:    203    iris      nrow    41      c  100.0249 secs
#> 19:    207    iris      nrow    42      b 1100.0248 secs
#> 20:    209    iris      nrow    42      d  100.0289 secs
#> 21:    220    iris      nrow    44      e  100.0249 secs
#> 22:    227    iris      nrow    46      b 1100.0251 secs
#> 23:    229    iris      nrow    46      d  100.0250 secs
#> 24:    231    iris      nrow    47      a 1100.0250 secs
#> 25:    244    iris      nrow    49      d  100.0249 secs
#> 26:    260    iris      ncol     2      e  500.0251 secs
#> 27:    276    iris      ncol     6      a 1500.0252 secs
#> 28:    278    iris      ncol     6      c  500.0250 secs
#> 29:    279    iris      ncol     6      d  500.0250 secs
#> 30:    296    iris      ncol    10      a 1500.0249 secs
#> 31:    320    iris      ncol    14      e  500.0281 secs
#> 32:    340    iris      ncol    18      e  500.0250 secs
#> 33:    347    iris      ncol    20      b 1500.0252 secs
#> 34:    363    iris      ncol    23      c  500.0250 secs
#> 35:    369    iris      ncol    24      d  500.0250 secs
#> 36:    373    iris      ncol    25      c  500.0250 secs
#> 37:    387    iris      ncol    28      b 1500.0250 secs
#> 38:    410    iris      ncol    32      e  500.0251 secs
#> 39:    421    iris      ncol    35      a 1500.0252 secs
#> 40:    436    iris      ncol    38      a 1500.0250 secs
#> 41:    444    iris      ncol    39      d  500.0249 secs
#> 42:    448    iris      ncol    40      c  500.0282 secs
#> 43:    456    iris      ncol    42      a 1500.0252 secs
#> 44:    459    iris      ncol    42      d  500.0250 secs
#> 45:    467    iris      ncol    44      b 1500.0251 secs
#> 46:    468    iris      ncol    44      c  500.0248 secs
#> 47:    475    iris      ncol    45      e  500.0295 secs
#> 48:    482    iris      ncol    47      b 1500.0251 secs
#> 49:    492    iris      ncol    49      b 1500.0250 secs
#> 50:    499    iris      ncol    50      d  500.0250 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 38m 35.5s
#>   Total    : 4d 03h 21m 56.8s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1107.6389
#>   2:      2    iris      nrow     1      b estimated 1091.5933
#>   3:      3    iris      nrow     1      c estimated  338.5920
#>   4:      4    iris      nrow     1      d estimated  318.2311
#>   5:      5    iris      nrow     1      e estimated  318.0353
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1381.9390
#> 497:    497    iris      ncol    50      b estimated 1388.8287
#> 498:    498    iris      ncol    50      c estimated  617.7232
#> 499:    499    iris      ncol    50      d  observed  500.0250
#> 500:    500    iris      ncol    50      e estimated  579.0091
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 38m 35.5s
#>   Parallel : 0d 08h 58m 33.5s
#>   Total    : 4d 03h 21m 56.8s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1420.1162
#>   2:    461 estimated 1418.7229
#>   3:    462 estimated 1415.7362
#>   4:    457 estimated 1414.9362
#>   5:    487 estimated 1413.1475
#>  ---                           
#> 446:    204 estimated  133.5204
#> 447:    185 estimated  133.4262
#> 448:    189 estimated  132.8705
#> 449:    174 estimated  131.8531
#> 450:    179 estimated  130.7064
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.6389    47
#>   2:      2 estimated 1091.5933    51
#>   3:      3 estimated  338.5920    37
#>   4:      4 estimated  318.2311    34
#>   5:      5 estimated  318.0353    71
#>  ---                                 
#> 446:    495 estimated  585.9437    15
#> 447:    496 estimated 1381.9390    20
#> 448:    497 estimated 1388.8287    16
#> 449:    498 estimated  617.7232     4
#> 450:    500 estimated  579.0091    18
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.6389    47
#>   2:      2 estimated 1091.5933    51
#>   3:      3 estimated  338.5920    37
#>   4:      4 estimated  318.2311    34
#>   5:      5 estimated  318.0353    71
#>  ---                                 
#> 446:    495 estimated  585.9437    15
#> 447:    496 estimated 1381.9390    20
#> 448:    497 estimated 1388.8287    16
#> 449:    498 estimated  617.7232     4
#> 450:    500 estimated  579.0091    18
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3494.129
#>  2:    51 3593.327
#>  3:    37 3598.624
#>  4:    34 3593.434
#>  5:    71 3491.684
#>  6:    53 3595.166
#>  7:    72 3489.202
#>  8:    48 3491.662
#>  9:    52 3598.994
#> 10:    54 3588.019
#> 11:    69 3495.194
#> 12:    73 3483.304
#> 13:    55 3579.919
#> 14:    70 3493.497
#> 15:    74 3476.647
#> 16:    46 3519.705
#> 17:    50 3599.854
#> 18:    38 3597.834
#> 19:    36 3593.947
#> 20:    65 3513.875
#> 21:    43 3572.681
#> 22:    66 3511.719
#> 23:    39 3598.773
#> 24:    62 3526.747
#> 25:    63 3524.947
#> 26:    41 3589.202
#> 27:    56 3567.832
#> 28:    57 3561.123
#> 29:    49 3480.490
#> 30:    42 3583.824
#> 31:    59 3541.238
#> 32:    61 3529.507
#> 33:    40 3599.790
#> 34:    58 3546.344
#> 35:    60 3537.433
#> 36:    44 3542.882
#> 37:    35 3596.023
#> 38:    64 3515.747
#> 39:    45 3542.060
#> 40:    67 3509.519
#> 41:    68 3507.273
#> 42:    27 3599.290
#> 43:    25 3591.919
#> 44:    26 3588.846
#> 45:    28 3587.382
#> 46:    23 3598.703
#> 47:    24 3598.314
#> 48:    75 3469.520
#> 49:    20 3518.224
#> 50:     9 3586.080
#> 51:    31 3599.913
#> 52:    11 3566.577
#> 53:     8 3592.371
#> 54:    12 3563.267
#> 55:     5 3592.077
#> 56:     6 3596.766
#> 57:    32 3599.495
#> 58:    10 3579.193
#> 59:    33 3599.401
#> 60:     4 3597.691
#> 61:    81 3482.511
#> 62:    84 3599.815
#> 63:    76 3597.373
#> 64:    82 3472.417
#> 65:    83 3599.926
#> 66:    80 3488.581
#> 67:     3 3599.660
#> 68:    77 3529.075
#> 69:    86 3584.387
#> 70:    87 3574.477
#> 71:    91 2310.923
#> 72:    78 3513.152
#> 73:    90 3527.527
#> 74:    89 3551.527
#> 75:    79 3503.503
#> 76:    85 3592.314
#> 77:     2 3599.424
#> 78:    88 3564.679
#> 79:     1 3599.374
#> 80:     7 3594.224
#> 81:    30 3560.911
#> 82:    18 3573.049
#> 83:    14 3596.735
#> 84:    22 3596.725
#> 85:    19 3566.271
#> 86:    17 3581.905
#> 87:    21 3598.147
#> 88:    13 3598.141
#> 89:    29 3566.980
#> 90:    15 3598.230
#> 91:    16 3595.378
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
#>   1:      1 estimated 1107.6389     8
#>   2:      2 estimated 1091.5933    10
#>   3:      3 estimated  338.5920     2
#>   4:      4 estimated  318.2311     4
#>   5:      5 estimated  318.0353     3
#>  ---                                 
#> 446:    495 estimated  585.9437     7
#> 447:    496 estimated 1381.9390     7
#> 448:    497 estimated 1388.8287     4
#> 449:    498 estimated  617.7232     3
#> 450:    500 estimated  579.0091     8
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     8 32295.44
#>  2:    10 32236.67
#>  3:     2 32236.81
#>  4:     4 32240.10
#>  5:     3 32313.52
#>  6:     6 32311.60
#>  7:     7 32236.66
#>  8:     9 32312.56
#>  9:     1 32295.12
#> 10:     5 32237.06
```

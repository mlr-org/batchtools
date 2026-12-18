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
#> 499:    499    499 1797614748 1797614748 1797615248   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job189fa31eba4bab8cd32ac6a4295a649c     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0286 secs
#>  2:     42    iris      nrow     9      b 1100.0273 secs
#>  3:     47    iris      nrow    10      b 1100.0274 secs
#>  4:     66    iris      nrow    14      a 1100.0318 secs
#>  5:     73    iris      nrow    15      c  100.0275 secs
#>  6:     75    iris      nrow    15      e  100.0277 secs
#>  7:     86    iris      nrow    18      a 1100.0274 secs
#>  8:    100    iris      nrow    20      e  100.0274 secs
#>  9:    101    iris      nrow    21      a 1100.0273 secs
#> 10:    103    iris      nrow    21      c  100.0282 secs
#> 11:    123    iris      nrow    25      c  100.0274 secs
#> 12:    125    iris      nrow    25      e  100.0274 secs
#> 13:    161    iris      nrow    33      a 1100.0272 secs
#> 14:    165    iris      nrow    33      e  100.0325 secs
#> 15:    169    iris      nrow    34      d  100.0276 secs
#> 16:    183    iris      nrow    37      c  100.0279 secs
#> 17:    184    iris      nrow    37      d  100.0275 secs
#> 18:    203    iris      nrow    41      c  100.0275 secs
#> 19:    207    iris      nrow    42      b 1100.0275 secs
#> 20:    209    iris      nrow    42      d  100.0317 secs
#> 21:    220    iris      nrow    44      e  100.0279 secs
#> 22:    227    iris      nrow    46      b 1100.0282 secs
#> 23:    229    iris      nrow    46      d  100.0278 secs
#> 24:    231    iris      nrow    47      a 1100.0277 secs
#> 25:    244    iris      nrow    49      d  100.0276 secs
#> 26:    260    iris      ncol     2      e  500.0274 secs
#> 27:    276    iris      ncol     6      a 1500.0281 secs
#> 28:    278    iris      ncol     6      c  500.0280 secs
#> 29:    279    iris      ncol     6      d  500.0276 secs
#> 30:    296    iris      ncol    10      a 1500.0274 secs
#> 31:    320    iris      ncol    14      e  500.0313 secs
#> 32:    340    iris      ncol    18      e  500.0275 secs
#> 33:    347    iris      ncol    20      b 1500.0278 secs
#> 34:    363    iris      ncol    23      c  500.0277 secs
#> 35:    369    iris      ncol    24      d  500.0285 secs
#> 36:    373    iris      ncol    25      c  500.0279 secs
#> 37:    387    iris      ncol    28      b 1500.0280 secs
#> 38:    410    iris      ncol    32      e  500.0284 secs
#> 39:    421    iris      ncol    35      a 1500.0286 secs
#> 40:    436    iris      ncol    38      a 1500.0280 secs
#> 41:    444    iris      ncol    39      d  500.0276 secs
#> 42:    448    iris      ncol    40      c  500.0312 secs
#> 43:    456    iris      ncol    42      a 1500.0285 secs
#> 44:    459    iris      ncol    42      d  500.0286 secs
#> 45:    467    iris      ncol    44      b 1500.0281 secs
#> 46:    468    iris      ncol    44      c  500.0277 secs
#> 47:    475    iris      ncol    45      e  500.0320 secs
#> 48:    482    iris      ncol    47      b 1500.0280 secs
#> 49:    492    iris      ncol    49      b 1500.0275 secs
#> 50:    499    iris      ncol    50      d  500.0281 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.4s
#>   Remaining: 3d 17h 36m 56.4s
#>   Total    : 4d 03h 20m 17.8s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.4823
#>   2:      2    iris      nrow     1      b estimated 1089.4363
#>   3:      3    iris      nrow     1      c estimated  338.4746
#>   4:      4    iris      nrow     1      d estimated  317.7004
#>   5:      5    iris      nrow     1      e estimated  317.5046
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1385.9419
#> 497:    497    iris      ncol    50      b estimated 1392.4715
#> 498:    498    iris      ncol    50      c estimated  617.7261
#> 499:    499    iris      ncol    50      d  observed  500.0281
#> 500:    500    iris      ncol    50      e estimated  578.2120
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.4s
#>   Remaining: 3d 17h 36m 56.4s
#>   Parallel : 0d 08h 58m 24.6s
#>   Total    : 4d 03h 20m 17.8s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1421.2026
#>   2:    461 estimated 1419.8093
#>   3:    462 estimated 1416.6625
#>   4:    457 estimated 1415.8625
#>   5:    472 estimated 1414.0158
#>  ---                           
#> 446:    204 estimated  133.0230
#> 447:    185 estimated  132.9290
#> 448:    189 estimated  132.3730
#> 449:    174 estimated  131.3557
#> 450:    179 estimated  130.2089
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.4823    48
#>   2:      2 estimated 1089.4363    52
#>   3:      3 estimated  338.4746    54
#>   4:      4 estimated  317.7004    34
#>   5:      5 estimated  317.5046    71
#>  ---                                 
#> 446:    495 estimated  583.9466    15
#> 447:    496 estimated 1385.9419    18
#> 448:    497 estimated 1392.4715    13
#> 449:    498 estimated  617.7261     4
#> 450:    500 estimated  578.2120    18
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.4823    48
#>   2:      2 estimated 1089.4363    52
#>   3:      3 estimated  338.4746    54
#>   4:      4 estimated  317.7004    34
#>   5:      5 estimated  317.5046    71
#>  ---                                 
#> 446:    495 estimated  583.9466    15
#> 447:    496 estimated 1385.9419    18
#> 448:    497 estimated 1392.4715    13
#> 449:    498 estimated  617.7261     4
#> 450:    500 estimated  578.2120    18
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3487.258
#>  2:    52 3595.030
#>  3:    54 3591.472
#>  4:    34 3593.401
#>  5:    71 3488.655
#>  6:    49 3480.077
#>  7:    55 3590.027
#>  8:    51 3598.536
#>  9:    72 3485.004
#> 10:    56 3576.936
#> 11:    69 3495.228
#> 12:    73 3477.580
#> 13:    53 3593.158
#> 14:    57 3568.074
#> 15:    70 3491.643
#> 16:    74 3599.828
#> 17:    46 3519.798
#> 18:    50 3599.849
#> 19:    43 3567.997
#> 20:    64 3519.230
#> 21:    67 3506.597
#> 22:    44 3533.557
#> 23:    65 3515.640
#> 24:    68 3505.222
#> 25:    42 3577.797
#> 26:    63 3528.545
#> 27:    36 3599.901
#> 28:    47 3493.549
#> 29:    39 3599.161
#> 30:    37 3598.558
#> 31:    58 3554.606
#> 32:    41 3582.987
#> 33:    60 3536.641
#> 34:    62 3531.364
#> 35:    40 3587.789
#> 36:    59 3548.135
#> 37:    61 3534.089
#> 38:    38 3598.761
#> 39:    35 3595.565
#> 40:    45 3530.717
#> 41:    66 3509.850
#> 42:    28 3593.311
#> 43:    25 3594.308
#> 44:    26 3591.395
#> 45:    27 3595.956
#> 46:    24 3597.841
#> 47:    29 3571.077
#> 48:    75 3599.817
#> 49:    20 3520.153
#> 50:     8 3591.550
#> 51:    21 3515.677
#> 52:    11 3565.102
#> 53:     7 3593.481
#> 54:    12 3561.669
#> 55:     5 3592.925
#> 56:    10 3577.162
#> 57:     6 3597.788
#> 58:    33 3599.782
#> 59:     4 3599.189
#> 60:    32 3599.798
#> 61:    83 3598.739
#> 62:    76 3589.870
#> 63:    81 3471.367
#> 64:    82 3599.984
#> 65:    80 3481.136
#> 66:    77 3522.803
#> 67:    87 3566.281
#> 68:    88 3558.089
#> 69:    91 2026.775
#> 70:    79 3494.658
#> 71:    89 3549.468
#> 72:    78 3505.576
#> 73:     3 3598.542
#> 74:    85 3581.398
#> 75:    90 3526.520
#> 76:    84 3590.807
#> 77:    86 3573.693
#> 78:     2 3599.821
#> 79:     1 3599.403
#> 80:     9 3584.147
#> 81:    23 3597.706
#> 82:    13 3598.211
#> 83:    14 3599.632
#> 84:    22 3599.054
#> 85:    19 3573.199
#> 86:    15 3595.206
#> 87:    31 3551.661
#> 88:    18 3578.221
#> 89:    30 3569.737
#> 90:    16 3599.835
#> 91:    17 3589.034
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
#>   1:      1 estimated 1105.4823     1
#>   2:      2 estimated 1089.4363     4
#>   3:      3 estimated  338.4746     6
#>   4:      4 estimated  317.7004     1
#>   5:      5 estimated  317.5046     4
#>  ---                                 
#> 446:    495 estimated  583.9466     6
#> 447:    496 estimated 1385.9419     2
#> 448:    497 estimated 1392.4715     6
#> 449:    498 estimated  617.7261     9
#> 450:    500 estimated  578.2120     1
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32230.38
#>  2:     4 32283.78
#>  3:     6 32226.13
#>  4:     7 32226.07
#>  5:    10 32226.93
#>  6:     5 32304.19
#>  7:     8 32226.17
#>  8:     9 32283.67
#>  9:     3 32304.48
#> 10:     2 32304.56
```

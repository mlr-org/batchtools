# Estimate Remaining Runtimes

Estimates the runtimes of jobs using the random forest implemented in
ranger. Observed runtimes are retrieved from the
[Registry](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)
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

  ([`data.table::data.table()`](https://rdrr.io/pkg/data.table/man/data.table.html))  
  Table with column “job.id” and additional columns to predict the
  runtime. Observed runtimes will be looked up in the registry and serve
  as dependent variable. All columns in `tab` except “job.id” will be
  passed to
  [`ranger::ranger()`](http://imbs-hl.github.io/ranger/reference/ranger.md)
  as independent variables to fit the model.

- ...:

  (ANY)  
  Additional parameters passed to
  [`ranger::ranger()`](http://imbs-hl.github.io/ranger/reference/ranger.md).
  Ignored for the `print` method.

- reg:

  ([Registry](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md))  
  Registry. If not explicitly passed, uses the default registry (see
  [`setDefaultRegistry()`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)).

- x:

  (`RuntimeEstimate`)  
  Object to print.

- n:

  (`integer(1)`)  
  Number of parallel jobs to assume for runtime estimation.

## Value

(`RuntimeEstimate`) which is a `list` with two named elements:
“runtimes” is a
[`data.table::data.table()`](https://rdrr.io/pkg/data.table/man/data.table.html)
with columns “job.id”, “runtime” (in seconds) and “type” (“estimated” if
runtime is estimated, “observed” if runtime was observed). The other
element of the list named “model” contains the fitted random forest
object.

## See also

[`binpack()`](https://batchtools.mlr-org.com/dev/reference/chunk.md) and
[`lpt()`](https://batchtools.mlr-org.com/dev/reference/chunk.md) to
chunk jobs according to their estimated runtimes.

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
#> 499:    499    499 1797993350 1797993350 1797993850   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobb3c12e493529c7831d83c07216de854c     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0332 secs
#>  2:     42    iris      nrow     9      b 1100.0326 secs
#>  3:     47    iris      nrow    10      b 1100.0317 secs
#>  4:     66    iris      nrow    14      a 1100.0345 secs
#>  5:     73    iris      nrow    15      c  100.0346 secs
#>  6:     75    iris      nrow    15      e  100.0331 secs
#>  7:     86    iris      nrow    18      a 1100.0335 secs
#>  8:    100    iris      nrow    20      e  100.0323 secs
#>  9:    101    iris      nrow    21      a 1100.0324 secs
#> 10:    103    iris      nrow    21      c  100.0358 secs
#> 11:    123    iris      nrow    25      c  100.0332 secs
#> 12:    125    iris      nrow    25      e  100.0325 secs
#> 13:    161    iris      nrow    33      a 1100.0330 secs
#> 14:    165    iris      nrow    33      e  100.0327 secs
#> 15:    169    iris      nrow    34      d  100.0320 secs
#> 16:    183    iris      nrow    37      c  100.0358 secs
#> 17:    184    iris      nrow    37      d  100.0338 secs
#> 18:    203    iris      nrow    41      c  100.0335 secs
#> 19:    207    iris      nrow    42      b 1100.0321 secs
#> 20:    209    iris      nrow    42      d  100.0324 secs
#> 21:    220    iris      nrow    44      e  100.0325 secs
#> 22:    227    iris      nrow    46      b 1100.0352 secs
#> 23:    229    iris      nrow    46      d  100.0342 secs
#> 24:    231    iris      nrow    47      a 1100.0330 secs
#> 25:    244    iris      nrow    49      d  100.0318 secs
#> 26:    260    iris      ncol     2      e  500.0310 secs
#> 27:    276    iris      ncol     6      a 1500.0318 secs
#> 28:    278    iris      ncol     6      c  500.0352 secs
#> 29:    279    iris      ncol     6      d  500.0332 secs
#> 30:    296    iris      ncol    10      a 1500.0327 secs
#> 31:    320    iris      ncol    14      e  500.0335 secs
#> 32:    340    iris      ncol    18      e  500.0313 secs
#> 33:    347    iris      ncol    20      b 1500.0321 secs
#> 34:    363    iris      ncol    23      c  500.0380 secs
#> 35:    369    iris      ncol    24      d  500.0345 secs
#> 36:    373    iris      ncol    25      c  500.0330 secs
#> 37:    387    iris      ncol    28      b 1500.0332 secs
#> 38:    410    iris      ncol    32      e  500.0325 secs
#> 39:    421    iris      ncol    35      a 1500.0325 secs
#> 40:    436    iris      ncol    38      a 1500.0358 secs
#> 41:    444    iris      ncol    39      d  500.0342 secs
#> 42:    448    iris      ncol    40      c  500.0333 secs
#> 43:    456    iris      ncol    42      a 1500.0322 secs
#> 44:    459    iris      ncol    42      d  500.0338 secs
#> 45:    467    iris      ncol    44      b 1500.0345 secs
#> 46:    468    iris      ncol    44      c  500.0355 secs
#> 47:    475    iris      ncol    45      e  500.0337 secs
#> 48:    482    iris      ncol    47      b 1500.0329 secs
#> 49:    492    iris      ncol    49      b 1500.0329 secs
#> 50:    499    iris      ncol    50      d  500.0342 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 34m 24.1s
#>   Total    : 4d 03h 17m 45.8s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1103.4867
#>   2:      2    iris      nrow     1      b estimated 1087.2808
#>   3:      3    iris      nrow     1      c estimated  337.4005
#>   4:      4    iris      nrow     1      d estimated  317.8389
#>   5:      5    iris      nrow     1      e estimated  317.5094
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1386.9472
#> 497:    497    iris      ncol    50      b estimated 1393.6370
#> 498:    498    iris      ncol    50      c estimated  615.9315
#> 499:    499    iris      ncol    50      d  observed  500.0342
#> 500:    500    iris      ncol    50      e estimated  577.0829
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 34m 24.1s
#>   Parallel : 0d 08h 58m 6.4s
#>   Total    : 4d 03h 17m 45.8s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.4078
#>   2:    461 estimated 1420.0144
#>   3:    472 estimated 1417.1812
#>   4:    462 estimated 1416.0278
#>   5:    457 estimated 1415.2278
#>  ---                           
#> 446:    164 estimated  133.9705
#> 447:    185 estimated  133.4600
#> 448:    204 estimated  132.3524
#> 449:    174 estimated  131.6204
#> 450:    179 estimated  130.4740
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4867    48
#>   2:      2 estimated 1087.2808    52
#>   3:      3 estimated  337.4005    37
#>   4:      4 estimated  317.8389    33
#>   5:      5 estimated  317.5094    70
#>  ---                                 
#> 446:    495 estimated  582.8174    15
#> 447:    496 estimated 1386.9472    18
#> 448:    497 estimated 1393.6370    13
#> 449:    498 estimated  615.9315     4
#> 450:    500 estimated  577.0829    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4867    48
#>   2:      2 estimated 1087.2808    52
#>   3:      3 estimated  337.4005    37
#>   4:      4 estimated  317.8389    33
#>   5:      5 estimated  317.5094    70
#>  ---                                 
#> 446:    495 estimated  582.8174    15
#> 447:    496 estimated 1386.9472    18
#> 448:    497 estimated 1393.6370    13
#> 449:    498 estimated  615.9315     4
#> 450:    500 estimated  577.0829    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3485.582
#>  2:    52 3599.926
#>  3:    37 3596.718
#>  4:    33 3599.644
#>  5:    70 3491.585
#>  6:    49 3478.419
#>  7:    67 3498.033
#>  8:    71 3489.922
#>  9:    53 3597.546
#> 10:    68 3495.820
#> 11:    72 3484.923
#> 12:    54 3587.679
#> 13:    69 3494.119
#> 14:    73 3478.416
#> 15:    46 3517.569
#> 16:    50 3599.379
#> 17:    42 3570.628
#> 18:    34 3599.981
#> 19:    65 3512.458
#> 20:    43 3566.548
#> 21:    64 3515.504
#> 22:    66 3508.201
#> 23:    38 3598.662
#> 24:    60 3539.317
#> 25:    35 3599.738
#> 26:    47 3493.359
#> 27:    39 3592.383
#> 28:    36 3599.798
#> 29:    56 3576.761
#> 30:    41 3581.849
#> 31:    58 3554.471
#> 32:    59 3546.962
#> 33:    40 3587.644
#> 34:    55 3583.031
#> 35:    57 3566.579
#> 36:    44 3531.971
#> 37:    61 3526.654
#> 38:    51 3598.925
#> 39:    45 3530.701
#> 40:    63 3518.051
#> 41:    62 3522.605
#> 42:    27 3597.728
#> 43:    26 3585.683
#> 44:    24 3596.261
#> 45:    25 3598.078
#> 46:    23 3598.282
#> 47:    28 3575.345
#> 48:    75 3599.935
#> 49:    20 3522.344
#> 50:    74 3475.308
#> 51:     8 3592.665
#> 52:    31 3599.191
#> 53:    11 3563.002
#> 54:     7 3594.685
#> 55:    12 3559.898
#> 56:     5 3594.680
#> 57:    10 3576.442
#> 58:     6 3599.011
#> 59:    32 3599.470
#> 60:    81 3473.265
#> 61:    83 3598.786
#> 62:     2 3599.807
#> 63:    82 3599.825
#> 64:     4 3599.278
#> 65:    79 3492.297
#> 66:     3 3599.744
#> 67:    86 3571.524
#> 68:    91 2031.940
#> 69:    77 3520.769
#> 70:    89 3547.823
#> 71:    87 3563.329
#> 72:    76 3582.935
#> 73:    78 3504.650
#> 74:    84 3588.588
#> 75:    80 3479.098
#> 76:    85 3580.502
#> 77:    88 3555.284
#> 78:    90 3527.502
#> 79:     1 3599.265
#> 80:     9 3587.272
#> 81:    22 3599.168
#> 82:    18 3573.018
#> 83:    13 3597.481
#> 84:    30 3552.858
#> 85:    19 3570.084
#> 86:    16 3586.145
#> 87:    21 3598.305
#> 88:    17 3578.945
#> 89:    29 3566.019
#> 90:    14 3599.168
#> 91:    15 3593.402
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
#>   1:      1 estimated 1103.4867     7
#>   2:      2 estimated 1087.2808     6
#>   3:      3 estimated  337.4005     8
#>   4:      4 estimated  317.8389     2
#>   5:      5 estimated  317.5094     5
#>  ---                                 
#> 446:    495 estimated  582.8174     4
#> 447:    496 estimated 1386.9472     6
#> 448:    497 estimated 1393.6370     6
#> 449:    498 estimated  615.9315     8
#> 450:    500 estimated  577.0829     4
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32286.28
#>  2:     6 32275.13
#>  3:     8 32209.95
#>  4:     2 32215.03
#>  5:     5 32275.26
#>  6:     9 32210.68
#>  7:    10 32209.28
#>  8:     1 32286.38
#>  9:     4 32209.75
#> 10:     3 32286.40
```

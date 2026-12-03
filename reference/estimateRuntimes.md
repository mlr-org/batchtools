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
#> 499:    499    499 1796259009 1796259009 1796259509   <NA>       NA           1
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
#> 499: cfInteractive     <NA> joba7fa4bc9f524f76b9bad68aa76ac3553     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0348 secs
#>  2:     42    iris      nrow     9      b 1100.0348 secs
#>  3:     47    iris      nrow    10      b 1100.0381 secs
#>  4:     66    iris      nrow    14      a 1100.0347 secs
#>  5:     73    iris      nrow    15      c  100.0345 secs
#>  6:     75    iris      nrow    15      e  100.0340 secs
#>  7:     86    iris      nrow    18      a 1100.0331 secs
#>  8:    100    iris      nrow    20      e  100.0328 secs
#>  9:    101    iris      nrow    21      a 1100.0342 secs
#> 10:    103    iris      nrow    21      c  100.0350 secs
#> 11:    123    iris      nrow    25      c  100.0345 secs
#> 12:    125    iris      nrow    25      e  100.0332 secs
#> 13:    161    iris      nrow    33      a 1100.0332 secs
#> 14:    165    iris      nrow    33      e  100.0330 secs
#> 15:    169    iris      nrow    34      d  100.0344 secs
#> 16:    183    iris      nrow    37      c  100.0352 secs
#> 17:    184    iris      nrow    37      d  100.0346 secs
#> 18:    203    iris      nrow    41      c  100.0334 secs
#> 19:    207    iris      nrow    42      b 1100.0329 secs
#> 20:    209    iris      nrow    42      d  100.0383 secs
#> 21:    220    iris      nrow    44      e  100.0351 secs
#> 22:    227    iris      nrow    46      b 1100.0346 secs
#> 23:    229    iris      nrow    46      d  100.0340 secs
#> 24:    231    iris      nrow    47      a 1100.0330 secs
#> 25:    244    iris      nrow    49      d  100.0328 secs
#> 26:    260    iris      ncol     2      e  500.0345 secs
#> 27:    276    iris      ncol     6      a 1500.0345 secs
#> 28:    278    iris      ncol     6      c  500.0348 secs
#> 29:    279    iris      ncol     6      d  500.0335 secs
#> 30:    296    iris      ncol    10      a 1500.0339 secs
#> 31:    320    iris      ncol    14      e  500.0379 secs
#> 32:    340    iris      ncol    18      e  500.0348 secs
#> 33:    347    iris      ncol    20      b 1500.0352 secs
#> 34:    363    iris      ncol    23      c  500.0342 secs
#> 35:    369    iris      ncol    24      d  500.0334 secs
#> 36:    373    iris      ncol    25      c  500.0387 secs
#> 37:    387    iris      ncol    28      b 1500.0352 secs
#> 38:    410    iris      ncol    32      e  500.0350 secs
#> 39:    421    iris      ncol    35      a 1500.0332 secs
#> 40:    436    iris      ncol    38      a 1500.0333 secs
#> 41:    444    iris      ncol    39      d  500.0386 secs
#> 42:    448    iris      ncol    40      c  500.0347 secs
#> 43:    456    iris      ncol    42      a 1500.0346 secs
#> 44:    459    iris      ncol    42      d  500.0336 secs
#> 45:    467    iris      ncol    44      b 1500.0331 secs
#> 46:    468    iris      ncol    44      c  500.0392 secs
#> 47:    475    iris      ncol    45      e  500.0344 secs
#> 48:    482    iris      ncol    47      b 1500.0340 secs
#> 49:    492    iris      ncol    49      b 1500.0331 secs
#> 50:    499    iris      ncol    50      d  500.0378 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 37m 36.2s
#>   Total    : 4d 03h 20m 57.9s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6485
#>   2:      2    iris      nrow     1      b estimated 1089.6033
#>   3:      3    iris      nrow     1      c estimated  337.8012
#>   4:      4    iris      nrow     1      d estimated  318.5069
#>   5:      5    iris      nrow     1      e estimated  318.7106
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1386.9478
#> 497:    497    iris      ncol    50      b estimated 1393.4775
#> 498:    498    iris      ncol    50      c estimated  617.7335
#> 499:    499    iris      ncol    50      d  observed  500.0378
#> 500:    500    iris      ncol    50      e estimated  578.3519
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 37m 36.2s
#>   Parallel : 0d 08h 58m 26.6s
#>   Total    : 4d 03h 20m 57.9s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.4083
#>   2:    461 estimated 1421.0150
#>   3:    462 estimated 1417.9542
#>   4:    457 estimated 1417.9542
#>   5:    472 estimated 1415.9075
#>  ---                           
#> 446:    189 estimated  133.6795
#> 447:    185 estimated  133.5677
#> 448:    204 estimated  132.6893
#> 449:    174 estimated  131.8620
#> 450:    179 estimated  130.7154
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6485    48
#>   2:      2 estimated 1089.6033    51
#>   3:      3 estimated  337.8012    37
#>   4:      4 estimated  318.5069    70
#>   5:      5 estimated  318.7106    33
#>  ---                                 
#> 446:    495 estimated  584.0863    15
#> 447:    496 estimated 1386.9478    17
#> 448:    497 estimated 1393.4775    13
#> 449:    498 estimated  617.7335     4
#> 450:    500 estimated  578.3519    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6485    48
#>   2:      2 estimated 1089.6033    51
#>   3:      3 estimated  337.8012    37
#>   4:      4 estimated  318.5069    70
#>   5:      5 estimated  318.7106    33
#>  ---                                 
#> 446:    495 estimated  584.0863    15
#> 447:    496 estimated 1386.9478    17
#> 448:    497 estimated 1393.4775    13
#> 449:    498 estimated  617.7335     4
#> 450:    500 estimated  578.3519    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3488.137
#>  2:    51 3599.155
#>  3:    37 3595.111
#>  4:    70 3494.932
#>  5:    33 3598.561
#>  6:    49 3485.839
#>  7:    53 3596.481
#>  8:    71 3492.662
#>  9:    34 3592.162
#> 10:    52 3594.994
#> 11:    54 3588.114
#> 12:    72 3489.947
#> 13:    68 3500.950
#> 14:    55 3580.968
#> 15:    73 3483.802
#> 16:    69 3497.271
#> 17:    46 3521.635
#> 18:    50 3599.910
#> 19:    38 3598.713
#> 20:    66 3513.071
#> 21:    63 3519.760
#> 22:    43 3568.782
#> 23:    67 3510.708
#> 24:    64 3517.378
#> 25:    42 3578.467
#> 26:    62 3530.744
#> 27:    36 3599.951
#> 28:    47 3494.268
#> 29:    39 3597.611
#> 30:    57 3564.444
#> 31:    56 3570.221
#> 32:    41 3582.767
#> 33:    60 3539.446
#> 34:    61 3536.264
#> 35:    40 3586.485
#> 36:    58 3551.024
#> 37:    59 3546.935
#> 38:    44 3532.219
#> 39:    35 3594.811
#> 40:    45 3531.419
#> 41:    65 3515.774
#> 42:    27 3597.011
#> 43:    26 3589.955
#> 44:    25 3594.062
#> 45:    28 3584.562
#> 46:    30 3563.781
#> 47:    29 3568.376
#> 48:    75 3598.461
#> 49:    31 3599.906
#> 50:    74 3480.383
#> 51:     9 3587.051
#> 52:     5 3599.234
#> 53:    12 3563.924
#> 54:     8 3597.642
#> 55:    20 3521.085
#> 56:     6 3599.308
#> 57:    11 3574.452
#> 58:     7 3599.678
#> 59:    32 3599.089
#> 60:    81 3475.194
#> 61:    83 3599.464
#> 62:     4 3599.940
#> 63:    82 3599.839
#> 64:    79 3495.727
#> 65:    80 3482.995
#> 66:    77 3523.353
#> 67:     2 3599.886
#> 68:    87 3564.971
#> 69:    91 2040.914
#> 70:     3 3599.614
#> 71:    89 3546.485
#> 72:    88 3556.622
#> 73:    76 3586.744
#> 74:    78 3507.881
#> 75:    90 3529.133
#> 76:    84 3592.910
#> 77:    86 3578.895
#> 78:     1 3599.778
#> 79:    85 3586.325
#> 80:    10 3581.350
#> 81:    22 3598.187
#> 82:    18 3574.721
#> 83:    14 3597.403
#> 84:    21 3599.862
#> 85:    19 3571.090
#> 86:    17 3582.806
#> 87:    23 3589.606
#> 88:    13 3598.086
#> 89:    24 3599.079
#> 90:    16 3597.965
#> 91:    15 3599.513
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
#>   1:      1 estimated 1105.6485     1
#>   2:      2 estimated 1089.6033     1
#>   3:      3 estimated  337.8012     2
#>   4:      4 estimated  318.5069     3
#>   5:      5 estimated  318.7106     7
#>  ---                                 
#> 446:    495 estimated  584.0863     1
#> 447:    496 estimated 1386.9478     2
#> 448:    497 estimated 1393.4775     5
#> 449:    498 estimated  617.7335     9
#> 450:    500 estimated  578.3519     8
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32291.51
#>  2:     2 32230.08
#>  3:     3 32291.98
#>  4:     7 32235.63
#>  5:     4 32229.33
#>  6:     8 32306.00
#>  7:    10 32229.23
#>  8:     6 32230.04
#>  9:     5 32306.59
#> 10:     9 32305.79
```

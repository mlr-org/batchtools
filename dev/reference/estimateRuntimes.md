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
#> 499:    499    499 1797888854 1797888854 1797889354   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job325b15e77b1bdefb2139aa039b4f26d7     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0296 secs
#>  2:     42    iris      nrow     9      b 1100.0295 secs
#>  3:     47    iris      nrow    10      b 1100.0301 secs
#>  4:     66    iris      nrow    14      a 1100.0317 secs
#>  5:     73    iris      nrow    15      c  100.0297 secs
#>  6:     75    iris      nrow    15      e  100.0303 secs
#>  7:     86    iris      nrow    18      a 1100.0294 secs
#>  8:    100    iris      nrow    20      e  100.0288 secs
#>  9:    101    iris      nrow    21      a 1100.0288 secs
#> 10:    103    iris      nrow    21      c  100.0306 secs
#> 11:    123    iris      nrow    25      c  100.0303 secs
#> 12:    125    iris      nrow    25      e  100.0296 secs
#> 13:    161    iris      nrow    33      a 1100.0283 secs
#> 14:    165    iris      nrow    33      e  100.0305 secs
#> 15:    169    iris      nrow    34      d  100.0289 secs
#> 16:    183    iris      nrow    37      c  100.0316 secs
#> 17:    184    iris      nrow    37      d  100.0299 secs
#> 18:    203    iris      nrow    41      c  100.0294 secs
#> 19:    207    iris      nrow    42      b 1100.0303 secs
#> 20:    209    iris      nrow    42      d  100.0288 secs
#> 21:    220    iris      nrow    44      e  100.0289 secs
#> 22:    227    iris      nrow    46      b 1100.0306 secs
#> 23:    229    iris      nrow    46      d  100.0300 secs
#> 24:    231    iris      nrow    47      a 1100.0295 secs
#> 25:    244    iris      nrow    49      d  100.0284 secs
#> 26:    260    iris      ncol     2      e  500.0284 secs
#> 27:    276    iris      ncol     6      a 1500.0285 secs
#> 28:    278    iris      ncol     6      c  500.0315 secs
#> 29:    279    iris      ncol     6      d  500.0306 secs
#> 30:    296    iris      ncol    10      a 1500.0291 secs
#> 31:    320    iris      ncol    14      e  500.0294 secs
#> 32:    340    iris      ncol    18      e  500.0285 secs
#> 33:    347    iris      ncol    20      b 1500.0282 secs
#> 34:    363    iris      ncol    23      c  500.0310 secs
#> 35:    369    iris      ncol    24      d  500.0297 secs
#> 36:    373    iris      ncol    25      c  500.0291 secs
#> 37:    387    iris      ncol    28      b 1500.0290 secs
#> 38:    410    iris      ncol    32      e  500.0284 secs
#> 39:    421    iris      ncol    35      a 1500.0295 secs
#> 40:    436    iris      ncol    38      a 1500.0310 secs
#> 41:    444    iris      ncol    39      d  500.0305 secs
#> 42:    448    iris      ncol    40      c  500.0297 secs
#> 43:    456    iris      ncol    42      a 1500.0290 secs
#> 44:    459    iris      ncol    42      d  500.0289 secs
#> 45:    467    iris      ncol    44      b 1500.0289 secs
#> 46:    468    iris      ncol    44      c  500.0354 secs
#> 47:    475    iris      ncol    45      e  500.0307 secs
#> 48:    482    iris      ncol    47      b 1500.0297 secs
#> 49:    492    iris      ncol    49      b 1500.0293 secs
#> 50:    499    iris      ncol    50      d  500.0285 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 36m 28.5s
#>   Total    : 4d 03h 19m 50.0s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1103.8835
#>   2:      2    iris      nrow     1      b estimated 1087.8379
#>   3:      3    iris      nrow     1      c estimated  337.7967
#>   4:      4    iris      nrow     1      d estimated  319.5955
#>   5:      5    iris      nrow     1      e estimated  317.9061
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1386.5484
#> 497:    497    iris      ncol    50      b estimated 1393.4380
#> 498:    498    iris      ncol    50      c estimated  615.6530
#> 499:    499    iris      ncol    50      d  observed  500.0285
#> 500:    500    iris      ncol    50      e estimated  575.2042
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 36m 28.5s
#>   Parallel : 0d 08h 58m 17.0s
#>   Total    : 4d 03h 19m 50.0s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1424.5289
#>   2:    461 estimated 1421.1356
#>   3:    472 estimated 1417.3021
#>   4:    462 estimated 1416.9488
#>   5:    457 estimated 1416.1488
#>  ---                           
#> 446:    164 estimated  133.9671
#> 447:    185 estimated  133.2967
#> 448:    174 estimated  131.6170
#> 449:    204 estimated  131.2154
#> 450:    179 estimated  130.4704
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.8835    48
#>   2:      2 estimated 1087.8379    52
#>   3:      3 estimated  337.7967    37
#>   4:      4 estimated  319.5955    33
#>   5:      5 estimated  317.9061    70
#>  ---                                 
#> 446:    495 estimated  580.9389    15
#> 447:    496 estimated 1386.5484    19
#> 448:    497 estimated 1393.4380    13
#> 449:    498 estimated  615.6530     4
#> 450:    500 estimated  575.2042    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.8835    48
#>   2:      2 estimated 1087.8379    52
#>   3:      3 estimated  337.7967    37
#>   4:      4 estimated  319.5955    33
#>   5:      5 estimated  317.9061    70
#>  ---                                 
#> 446:    495 estimated  580.9389    15
#> 447:    496 estimated 1386.5484    19
#> 448:    497 estimated 1393.4380    13
#> 449:    498 estimated  615.6530     4
#> 450:    500 estimated  575.2042    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3486.795
#>  2:    52 3599.986
#>  3:    37 3599.653
#>  4:    33 3599.790
#>  5:    70 3493.963
#>  6:    49 3479.606
#>  7:    53 3598.733
#>  8:    34 3595.467
#>  9:    71 3491.493
#> 10:    54 3589.186
#> 11:    68 3501.307
#> 12:    72 3489.150
#> 13:    55 3585.574
#> 14:    69 3497.046
#> 15:    73 3482.845
#> 16:    46 3517.823
#> 17:    50 3599.689
#> 18:    38 3595.287
#> 19:    63 3519.357
#> 20:    66 3511.039
#> 21:    43 3572.944
#> 22:    64 3516.867
#> 23:    67 3509.363
#> 24:    42 3582.174
#> 25:    61 3537.883
#> 26:    62 3530.688
#> 27:    47 3494.572
#> 28:    39 3595.624
#> 29:    56 3578.917
#> 30:    59 3547.949
#> 31:    41 3586.114
#> 32:    58 3555.896
#> 33:    60 3541.653
#> 34:    40 3591.155
#> 35:    57 3570.454
#> 36:    44 3538.367
#> 37:    35 3597.326
#> 38:    65 3515.303
#> 39:    45 3537.561
#> 40:    36 3594.463
#> 41:    51 3599.751
#> 42:    27 3599.286
#> 43:    24 3598.986
#> 44:    25 3589.746
#> 45:    26 3598.513
#> 46:    29 3568.545
#> 47:    28 3576.015
#> 48:    75 3599.912
#> 49:    12 3563.493
#> 50:    74 3478.139
#> 51:     8 3593.358
#> 52:    31 3597.998
#> 53:    20 3523.335
#> 54:     7 3594.579
#> 55:     6 3592.489
#> 56:     5 3595.493
#> 57:    11 3573.761
#> 58:    10 3578.848
#> 59:    32 3599.671
#> 60:    80 3482.505
#> 61:    82 3599.821
#> 62:     2 3599.688
#> 63:    83 3597.949
#> 64:     4 3598.971
#> 65:    78 3507.168
#> 66:    79 3493.898
#> 67:    76 3582.463
#> 68:    84 3585.026
#> 69:    87 3565.237
#> 70:    91 2039.688
#> 71:    81 3473.698
#> 72:    77 3520.702
#> 73:    88 3554.149
#> 74:     3 3599.577
#> 75:    86 3574.877
#> 76:    90 3521.759
#> 77:    85 3579.770
#> 78:    89 3544.783
#> 79:     1 3599.893
#> 80:     9 3587.575
#> 81:    22 3594.643
#> 82:    18 3571.806
#> 83:    13 3597.041
#> 84:    21 3598.326
#> 85:    19 3569.526
#> 86:    16 3584.305
#> 87:    30 3550.748
#> 88:    17 3578.980
#> 89:    23 3595.043
#> 90:    14 3596.767
#> 91:    15 3591.162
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
#>   1:      1 estimated 1103.8835     1
#>   2:      2 estimated 1087.8379     5
#>   3:      3 estimated  337.7967     1
#>   4:      4 estimated  319.5955     2
#>   5:      5 estimated  317.9061     6
#>  ---                                 
#> 446:    495 estimated  580.9389     3
#> 447:    496 estimated 1386.5484     7
#> 448:    497 estimated 1393.4380     9
#> 449:    498 estimated  615.6530     7
#> 450:    500 estimated  575.2042     9
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32222.45
#>  2:     5 32296.98
#>  3:     2 32229.08
#>  4:     6 32289.84
#>  5:     4 32222.19
#>  6:     9 32221.96
#>  7:     7 32222.42
#>  8:     8 32290.45
#>  9:    10 32296.65
#> 10:     3 32296.49
```

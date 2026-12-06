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
#> 499:    499    499 1796581232 1796581232 1796581732   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job6a483d5ff8c7f79606daddf95b02a039     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0340 secs
#>  2:     42    iris      nrow     9      b 1100.0331 secs
#>  3:     47    iris      nrow    10      b 1100.0332 secs
#>  4:     66    iris      nrow    14      a 1100.0333 secs
#>  5:     73    iris      nrow    15      c  100.0331 secs
#>  6:     75    iris      nrow    15      e  100.0333 secs
#>  7:     86    iris      nrow    18      a 1100.0336 secs
#>  8:    100    iris      nrow    20      e  100.0373 secs
#>  9:    101    iris      nrow    21      a 1100.0334 secs
#> 10:    103    iris      nrow    21      c  100.0332 secs
#> 11:    123    iris      nrow    25      c  100.0331 secs
#> 12:    125    iris      nrow    25      e  100.0333 secs
#> 13:    161    iris      nrow    33      a 1100.0331 secs
#> 14:    165    iris      nrow    33      e  100.0387 secs
#> 15:    169    iris      nrow    34      d  100.0334 secs
#> 16:    183    iris      nrow    37      c  100.0335 secs
#> 17:    184    iris      nrow    37      d  100.0332 secs
#> 18:    203    iris      nrow    41      c  100.0334 secs
#> 19:    207    iris      nrow    42      b 1100.0332 secs
#> 20:    209    iris      nrow    42      d  100.0368 secs
#> 21:    220    iris      nrow    44      e  100.0331 secs
#> 22:    227    iris      nrow    46      b 1100.0336 secs
#> 23:    229    iris      nrow    46      d  100.0338 secs
#> 24:    231    iris      nrow    47      a 1100.0334 secs
#> 25:    244    iris      nrow    49      d  100.0334 secs
#> 26:    260    iris      ncol     2      e  500.0332 secs
#> 27:    276    iris      ncol     6      a 1500.0332 secs
#> 28:    278    iris      ncol     6      c  500.0334 secs
#> 29:    279    iris      ncol     6      d  500.0332 secs
#> 30:    296    iris      ncol    10      a 1500.0335 secs
#> 31:    320    iris      ncol    14      e  500.0372 secs
#> 32:    340    iris      ncol    18      e  500.0333 secs
#> 33:    347    iris      ncol    20      b 1500.0335 secs
#> 34:    363    iris      ncol    23      c  500.0333 secs
#> 35:    369    iris      ncol    24      d  500.0333 secs
#> 36:    373    iris      ncol    25      c  500.0379 secs
#> 37:    387    iris      ncol    28      b 1500.0333 secs
#> 38:    410    iris      ncol    32      e  500.0334 secs
#> 39:    421    iris      ncol    35      a 1500.0332 secs
#> 40:    436    iris      ncol    38      a 1500.0333 secs
#> 41:    444    iris      ncol    39      d  500.0377 secs
#> 42:    448    iris      ncol    40      c  500.0357 secs
#> 43:    456    iris      ncol    42      a 1500.0333 secs
#> 44:    459    iris      ncol    42      d  500.0338 secs
#> 45:    467    iris      ncol    44      b 1500.0334 secs
#> 46:    468    iris      ncol    44      c  500.0375 secs
#> 47:    475    iris      ncol    45      e  500.0339 secs
#> 48:    482    iris      ncol    47      b 1500.0331 secs
#> 49:    492    iris      ncol    49      b 1500.0335 secs
#> 50:    499    iris      ncol    50      d  500.0417 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 33m 53.8s
#>   Total    : 4d 03h 17m 15.5s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1103.6472
#>   2:      2    iris      nrow     1      b estimated 1087.4416
#>   3:      3    iris      nrow     1      c estimated  337.2803
#>   4:      4    iris      nrow     1      d estimated  317.3062
#>   5:      5    iris      nrow     1      e estimated  317.1107
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.8275
#> 497:    497    iris      ncol    50      b estimated 1394.1573
#> 498:    498    iris      ncol    50      c estimated  615.7344
#> 499:    499    iris      ncol    50      d  observed  500.0417
#> 500:    500    iris      ncol    50      e estimated  577.0194
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 33m 53.8s
#>   Parallel : 0d 08h 58m 4.7s
#>   Total    : 4d 03h 17m 15.5s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.4079
#>   2:    461 estimated 1421.0145
#>   3:    457 estimated 1417.0279
#>   4:    462 estimated 1417.0279
#>   5:    472 estimated 1415.6212
#>  ---                           
#> 446:    199 estimated  132.3993
#> 447:    194 estimated  132.2391
#> 448:    204 estimated  131.4890
#> 449:    174 estimated  131.1836
#> 450:    179 estimated  130.0369
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.6472    48
#>   2:      2 estimated 1087.4416    52
#>   3:      3 estimated  337.2803    37
#>   4:      4 estimated  317.3062    33
#>   5:      5 estimated  317.1107    70
#>  ---                                 
#> 446:    495 estimated  582.7536    15
#> 447:    496 estimated 1387.8275    17
#> 448:    497 estimated 1394.1573    13
#> 449:    498 estimated  615.7344     4
#> 450:    500 estimated  577.0194    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.6472    48
#>   2:      2 estimated 1087.4416    52
#>   3:      3 estimated  337.2803    37
#>   4:      4 estimated  317.3062    33
#>   5:      5 estimated  317.1107    70
#>  ---                                 
#> 446:    495 estimated  582.7536    15
#> 447:    496 estimated 1387.8275    17
#> 448:    497 estimated 1394.1573    13
#> 449:    498 estimated  615.7344     4
#> 450:    500 estimated  577.0194    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3484.793
#>  2:    52 3597.126
#>  3:    37 3599.803
#>  4:    33 3598.631
#>  5:    70 3491.757
#>  6:    49 3478.878
#>  7:    53 3599.605
#>  8:    51 3596.999
#>  9:    71 3489.061
#> 10:    54 3590.587
#> 11:    68 3496.731
#> 12:    72 3484.883
#> 13:    55 3583.992
#> 14:    69 3495.749
#> 15:    73 3478.140
#> 16:    46 3516.185
#> 17:    50 3599.873
#> 18:    38 3599.600
#> 19:    63 3517.796
#> 20:    66 3505.139
#> 21:    43 3564.917
#> 22:    64 3516.358
#> 23:    67 3503.245
#> 24:    42 3575.117
#> 25:    59 3537.569
#> 26:    60 3530.352
#> 27:    47 3492.410
#> 28:    39 3598.384
#> 29:    56 3569.881
#> 30:    41 3580.129
#> 31:    36 3599.623
#> 32:    35 3599.965
#> 33:    40 3583.732
#> 34:    57 3561.101
#> 35:    58 3548.467
#> 36:    44 3529.203
#> 37:    34 3599.993
#> 38:    61 3522.537
#> 39:    45 3528.403
#> 40:    62 3519.842
#> 41:    65 3511.208
#> 42:    28 3593.425
#> 43:    25 3593.451
#> 44:    26 3591.024
#> 45:    27 3596.229
#> 46:    30 3563.935
#> 47:    24 3599.846
#> 48:    75 3597.586
#> 49:    20 3519.169
#> 50:    74 3471.644
#> 51:     9 3585.978
#> 52:    21 3514.530
#> 53:    12 3555.806
#> 54:     8 3595.759
#> 55:     6 3592.464
#> 56:     5 3598.339
#> 57:    11 3571.281
#> 58:    32 3599.938
#> 59:     7 3597.584
#> 60:     4 3599.993
#> 61:    83 3597.586
#> 62:    82 3599.402
#> 63:    81 3474.992
#> 64:    80 3482.388
#> 65:    79 3492.998
#> 66:    76 3581.494
#> 67:    85 3576.934
#> 68:    88 3555.781
#> 69:    91 2154.605
#> 70:    78 3502.892
#> 71:    89 3548.236
#> 72:    77 3519.833
#> 73:    87 3563.514
#> 74:     3 3597.827
#> 75:    90 3520.779
#> 76:    84 3585.959
#> 77:     2 3598.992
#> 78:    86 3569.376
#> 79:     1 3599.488
#> 80:    10 3578.454
#> 81:    23 3597.556
#> 82:    18 3573.329
#> 83:    13 3598.484
#> 84:    22 3597.857
#> 85:    19 3569.589
#> 86:    16 3586.002
#> 87:    31 3549.511
#> 88:    17 3579.357
#> 89:    29 3569.877
#> 90:    15 3596.659
#> 91:    14 3598.290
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
#>   1:      1 estimated 1103.6472     5
#>   2:      2 estimated 1087.4416    10
#>   3:      3 estimated  337.2803    10
#>   4:      4 estimated  317.3062     9
#>   5:      5 estimated  317.1107     6
#>  ---                                 
#> 446:    495 estimated  582.7536     4
#> 447:    496 estimated 1387.8275    10
#> 448:    497 estimated 1394.1573     5
#> 449:    498 estimated  615.7344     5
#> 450:    500 estimated  577.0194    10
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     5 32268.00
#>  2:    10 32208.59
#>  3:     9 32212.85
#>  4:     6 32268.04
#>  5:     3 32207.57
#>  6:     4 32208.77
#>  7:     8 32283.65
#>  8:     1 32206.95
#>  9:     7 32284.63
#> 10:     2 32284.74
```

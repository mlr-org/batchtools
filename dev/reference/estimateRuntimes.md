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
#> 499:    499    499 1796831036 1796831036 1796831536   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job4cbdc7b4e17c54420354228bd988581c     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0343 secs
#>  2:     42    iris      nrow     9      b 1100.0297 secs
#>  3:     47    iris      nrow    10      b 1100.0291 secs
#>  4:     66    iris      nrow    14      a 1100.0326 secs
#>  5:     73    iris      nrow    15      c  100.0411 secs
#>  6:     75    iris      nrow    15      e  100.0319 secs
#>  7:     86    iris      nrow    18      a 1100.0299 secs
#>  8:    100    iris      nrow    20      e  100.0302 secs
#>  9:    101    iris      nrow    21      a 1100.0291 secs
#> 10:    103    iris      nrow    21      c  100.0296 secs
#> 11:    123    iris      nrow    25      c  100.0368 secs
#> 12:    125    iris      nrow    25      e  100.0332 secs
#> 13:    161    iris      nrow    33      a 1100.0302 secs
#> 14:    165    iris      nrow    33      e  100.0303 secs
#> 15:    169    iris      nrow    34      d  100.0286 secs
#> 16:    183    iris      nrow    37      c  100.0286 secs
#> 17:    184    iris      nrow    37      d  100.0367 secs
#> 18:    203    iris      nrow    41      c  100.0304 secs
#> 19:    207    iris      nrow    42      b 1100.0299 secs
#> 20:    209    iris      nrow    42      d  100.0291 secs
#> 21:    220    iris      nrow    44      e  100.0278 secs
#> 22:    227    iris      nrow    46      b 1100.0338 secs
#> 23:    229    iris      nrow    46      d  100.0322 secs
#> 24:    231    iris      nrow    47      a 1100.0312 secs
#> 25:    244    iris      nrow    49      d  100.0305 secs
#> 26:    260    iris      ncol     2      e  500.0286 secs
#> 27:    276    iris      ncol     6      a 1500.0347 secs
#> 28:    278    iris      ncol     6      c  500.0312 secs
#> 29:    279    iris      ncol     6      d  500.0302 secs
#> 30:    296    iris      ncol    10      a 1500.0300 secs
#> 31:    320    iris      ncol    14      e  500.0286 secs
#> 32:    340    iris      ncol    18      e  500.0344 secs
#> 33:    347    iris      ncol    20      b 1500.0294 secs
#> 34:    363    iris      ncol    23      c  500.0296 secs
#> 35:    369    iris      ncol    24      d  500.0288 secs
#> 36:    373    iris      ncol    25      c  500.0338 secs
#> 37:    387    iris      ncol    28      b 1500.0308 secs
#> 38:    410    iris      ncol    32      e  500.0302 secs
#> 39:    421    iris      ncol    35      a 1500.0300 secs
#> 40:    436    iris      ncol    38      a 1500.0341 secs
#> 41:    444    iris      ncol    39      d  500.0304 secs
#> 42:    448    iris      ncol    40      c  500.0300 secs
#> 43:    456    iris      ncol    42      a 1500.0292 secs
#> 44:    459    iris      ncol    42      d  500.0348 secs
#> 45:    467    iris      ncol    44      b 1500.0296 secs
#> 46:    468    iris      ncol    44      c  500.0299 secs
#> 47:    475    iris      ncol    45      e  500.0292 secs
#> 48:    482    iris      ncol    47      b 1500.0313 secs
#> 49:    492    iris      ncol    49      b 1500.0298 secs
#> 50:    499    iris      ncol    50      d  500.0293 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.6s
#>   Remaining: 3d 17h 35m 59.2s
#>   Total    : 4d 03h 19m 20.7s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.2454
#>   2:      2    iris      nrow     1      b estimated 1089.1998
#>   3:      3    iris      nrow     1      c estimated  338.1999
#>   4:      4    iris      nrow     1      d estimated  319.1981
#>   5:      5    iris      nrow     1      e estimated  317.5084
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1386.5497
#> 497:    497    iris      ncol    50      b estimated 1393.4391
#> 498:    498    iris      ncol    50      c estimated  615.8528
#> 499:    499    iris      ncol    50      d  observed  500.0293
#> 500:    500    iris      ncol    50      e estimated  577.0048
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.6s
#>   Remaining: 3d 17h 35m 59.2s
#>   Parallel : 0d 08h 58m 17.3s
#>   Total    : 4d 03h 19m 20.7s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.5301
#>   2:    461 estimated 1422.1368
#>   3:    457 estimated 1418.7898
#>   4:    462 estimated 1418.7898
#>   5:    472 estimated 1416.9032
#>  ---                           
#> 446:    164 estimated  133.7909
#> 447:    185 estimated  133.2981
#> 448:    204 estimated  131.8391
#> 449:    174 estimated  131.4408
#> 450:    179 estimated  130.2948
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.2454    48
#>   2:      2 estimated 1089.1998    51
#>   3:      3 estimated  338.1999    53
#>   4:      4 estimated  319.1981    34
#>   5:      5 estimated  317.5084    33
#>  ---                                 
#> 446:    495 estimated  582.7394    15
#> 447:    496 estimated 1386.5497    18
#> 448:    497 estimated 1393.4391    13
#> 449:    498 estimated  615.8528     4
#> 450:    500 estimated  577.0048    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.2454    48
#>   2:      2 estimated 1089.1998    51
#>   3:      3 estimated  338.1999    53
#>   4:      4 estimated  319.1981    34
#>   5:      5 estimated  317.5084    33
#>  ---                                 
#> 446:    495 estimated  582.7394    15
#> 447:    496 estimated 1386.5497    18
#> 448:    497 estimated 1393.4391    13
#> 449:    498 estimated  615.8528     4
#> 450:    500 estimated  577.0048    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3488.150
#>  2:    51 3596.120
#>  3:    53 3593.279
#>  4:    34 3596.867
#>  5:    33 3599.158
#>  6:    49 3484.035
#>  7:    54 3583.968
#>  8:    68 3495.921
#>  9:    71 3488.408
#> 10:    52 3599.611
#> 11:    55 3575.134
#> 12:    69 3494.956
#> 13:    72 3484.457
#> 14:    56 3565.567
#> 15:    70 3492.779
#> 16:    73 3478.430
#> 17:    46 3520.914
#> 18:    50 3599.910
#> 19:    43 3569.341
#> 20:    66 3507.202
#> 21:    44 3534.901
#> 22:    63 3517.579
#> 23:    67 3504.237
#> 24:    42 3578.768
#> 25:    62 3526.600
#> 26:    47 3494.281
#> 27:    40 3587.723
#> 28:    57 3559.168
#> 29:    60 3533.281
#> 30:    39 3599.734
#> 31:    59 3538.805
#> 32:    37 3599.858
#> 33:    41 3583.868
#> 34:    58 3545.393
#> 35:    61 3530.596
#> 36:    45 3533.324
#> 37:    35 3599.240
#> 38:    64 3515.636
#> 39:    38 3599.334
#> 40:    36 3595.666
#> 41:    65 3511.130
#> 42:    28 3595.201
#> 43:    25 3598.436
#> 44:    26 3594.056
#> 45:    27 3596.428
#> 46:    30 3570.234
#> 47:    29 3574.016
#> 48:    75 3599.567
#> 49:    12 3564.538
#> 50:    74 3474.800
#> 51:     8 3596.415
#> 52:    31 3469.935
#> 53:    20 3521.971
#> 54:     7 3599.985
#> 55:     6 3596.762
#> 56:     5 3599.001
#> 57:    10 3579.784
#> 58:    32 3599.365
#> 59:    11 3575.936
#> 60:    80 3482.033
#> 61:    82 3599.798
#> 62:    83 3598.254
#> 63:    76 3584.660
#> 64:    79 3493.065
#> 65:    81 3474.148
#> 66:    86 3572.836
#> 67:    89 3547.506
#> 68:    91 2167.176
#> 69:    77 3518.287
#> 70:    88 3556.103
#> 71:    87 3563.044
#> 72:    78 3504.496
#> 73:    84 3588.648
#> 74:     3 3599.622
#> 75:    85 3580.512
#> 76:     1 3599.919
#> 77:    90 3530.412
#> 78:     4 3598.913
#> 79:     2 3599.870
#> 80:     9 3587.710
#> 81:    22 3599.909
#> 82:    18 3573.734
#> 83:    14 3598.325
#> 84:    23 3593.234
#> 85:    19 3570.072
#> 86:    13 3599.408
#> 87:    21 3599.264
#> 88:    17 3578.623
#> 89:    24 3598.694
#> 90:    15 3597.245
#> 91:    16 3593.900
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
#>   1:      1 estimated 1105.2454     7
#>   2:      2 estimated 1089.1998     5
#>   3:      3 estimated  338.1999     9
#>   4:      4 estimated  319.1981     1
#>   5:      5 estimated  317.5084     5
#>  ---                                 
#> 446:    495 estimated  582.7394     6
#> 447:    496 estimated 1386.5497     7
#> 448:    497 estimated 1393.4391     7
#> 449:    498 estimated  615.8528     4
#> 450:    500 estimated  577.0048     1
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32297.29
#>  2:     5 32284.79
#>  3:     9 32218.71
#>  4:     1 32224.23
#>  5:     8 32218.21
#>  6:     2 32218.98
#>  7:     3 32284.56
#>  8:    10 32296.91
#>  9:     4 32296.16
#> 10:     6 32219.33
```

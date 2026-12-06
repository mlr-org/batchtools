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
#> 499:    499    499 1796581805 1796581805 1796582305   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job06b76f44308ec2d9d8070ff99a132e43     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0333 secs
#>  2:     42    iris      nrow     9      b 1100.0277 secs
#>  3:     47    iris      nrow    10      b 1100.0275 secs
#>  4:     66    iris      nrow    14      a 1100.0277 secs
#>  5:     73    iris      nrow    15      c  100.0275 secs
#>  6:     75    iris      nrow    15      e  100.0283 secs
#>  7:     86    iris      nrow    18      a 1100.0323 secs
#>  8:    100    iris      nrow    20      e  100.0277 secs
#>  9:    101    iris      nrow    21      a 1100.0277 secs
#> 10:    103    iris      nrow    21      c  100.0273 secs
#> 11:    123    iris      nrow    25      c  100.0276 secs
#> 12:    125    iris      nrow    25      e  100.0274 secs
#> 13:    161    iris      nrow    33      a 1100.0314 secs
#> 14:    165    iris      nrow    33      e  100.0274 secs
#> 15:    169    iris      nrow    34      d  100.0277 secs
#> 16:    183    iris      nrow    37      c  100.0279 secs
#> 17:    184    iris      nrow    37      d  100.0278 secs
#> 18:    203    iris      nrow    41      c  100.0275 secs
#> 19:    207    iris      nrow    42      b 1100.0318 secs
#> 20:    209    iris      nrow    42      d  100.0276 secs
#> 21:    220    iris      nrow    44      e  100.0286 secs
#> 22:    227    iris      nrow    46      b 1100.0279 secs
#> 23:    229    iris      nrow    46      d  100.0278 secs
#> 24:    231    iris      nrow    47      a 1100.0278 secs
#> 25:    244    iris      nrow    49      d  100.0277 secs
#> 26:    260    iris      ncol     2      e  500.0282 secs
#> 27:    276    iris      ncol     6      a 1500.0280 secs
#> 28:    278    iris      ncol     6      c  500.0279 secs
#> 29:    279    iris      ncol     6      d  500.0280 secs
#> 30:    296    iris      ncol    10      a 1500.0324 secs
#> 31:    320    iris      ncol    14      e  500.0277 secs
#> 32:    340    iris      ncol    18      e  500.0281 secs
#> 33:    347    iris      ncol    20      b 1500.0287 secs
#> 34:    363    iris      ncol    23      c  500.0276 secs
#> 35:    369    iris      ncol    24      d  500.0277 secs
#> 36:    373    iris      ncol    25      c  500.0385 secs
#> 37:    387    iris      ncol    28      b 1500.0458 secs
#> 38:    410    iris      ncol    32      e  500.0282 secs
#> 39:    421    iris      ncol    35      a 1500.0282 secs
#> 40:    436    iris      ncol    38      a 1500.0284 secs
#> 41:    444    iris      ncol    39      d  500.0322 secs
#> 42:    448    iris      ncol    40      c  500.0278 secs
#> 43:    456    iris      ncol    42      a 1500.0281 secs
#> 44:    459    iris      ncol    42      d  500.0282 secs
#> 45:    467    iris      ncol    44      b 1500.0281 secs
#> 46:    468    iris      ncol    44      c  500.0279 secs
#> 47:    475    iris      ncol    45      e  500.0283 secs
#> 48:    482    iris      ncol    47      b 1500.0280 secs
#> 49:    492    iris      ncol    49      b 1500.0281 secs
#> 50:    499    iris      ncol    50      d  500.0277 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.4s
#>   Remaining: 3d 17h 37m 11.5s
#>   Total    : 4d 03h 20m 32.9s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6434
#>   2:      2    iris      nrow     1      b estimated 1089.5980
#>   3:      3    iris      nrow     1      c estimated  336.2347
#>   4:      4    iris      nrow     1      d estimated  316.6604
#>   5:      5    iris      nrow     1      e estimated  316.0111
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1382.2677
#> 497:    497    iris      ncol    50      b estimated 1388.7580
#> 498:    498    iris      ncol    50      c estimated  614.0112
#> 499:    499    iris      ncol    50      d  observed  500.0277
#> 500:    500    iris      ncol    50      e estimated  574.8696
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.4s
#>   Remaining: 3d 17h 37m 11.5s
#>   Parallel : 0d 08h 58m 26.5s
#>   Total    : 4d 03h 20m 32.9s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.6452
#>   2:    461 estimated 1421.2519
#>   3:    457 estimated 1417.4263
#>   4:    462 estimated 1417.4263
#>   5:    472 estimated 1415.2194
#>  ---                           
#> 446:    164 estimated  133.2874
#> 447:    204 estimated  132.9360
#> 448:    185 estimated  132.6615
#> 449:    174 estimated  130.9375
#> 450:    179 estimated  129.7908
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6434    47
#>   2:      2 estimated 1089.5980    51
#>   3:      3 estimated  336.2347    37
#>   4:      4 estimated  316.6604    32
#>   5:      5 estimated  316.0111    69
#>  ---                                 
#> 446:    495 estimated  581.0042    19
#> 447:    496 estimated 1382.2677    21
#> 448:    497 estimated 1388.7580    16
#> 449:    498 estimated  614.0112     4
#> 450:    500 estimated  574.8696    26
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6434    47
#>   2:      2 estimated 1089.5980    51
#>   3:      3 estimated  336.2347    37
#>   4:      4 estimated  316.6604    32
#>   5:      5 estimated  316.0111    69
#>  ---                                 
#> 446:    495 estimated  581.0042    19
#> 447:    496 estimated 1382.2677    21
#> 448:    497 estimated 1388.7580    16
#> 449:    498 estimated  614.0112     4
#> 450:    500 estimated  574.8696    26
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3491.966
#>  2:    51 3599.784
#>  3:    37 3599.724
#>  4:    32 3598.905
#>  5:    69 3492.945
#>  6:    48 3488.036
#>  7:    52 3594.514
#>  8:    54 3587.494
#>  9:    33 3597.265
#> 10:    70 3489.925
#> 11:    55 3586.688
#> 12:    67 3497.122
#> 13:    71 3486.734
#> 14:    56 3577.297
#> 15:    68 3495.683
#> 16:    72 3483.652
#> 17:    46 3516.407
#> 18:    50 3599.521
#> 19:    38 3595.426
#> 20:    63 3519.527
#> 21:    43 3567.472
#> 22:    64 3517.508
#> 23:    42 3577.672
#> 24:    59 3545.580
#> 25:    61 3531.133
#> 26:    53 3599.257
#> 27:    39 3596.879
#> 28:    57 3567.244
#> 29:    36 3599.374
#> 30:    49 3486.071
#> 31:    41 3586.304
#> 32:    35 3599.882
#> 33:    60 3535.293
#> 34:    40 3591.959
#> 35:    58 3552.301
#> 36:    44 3537.495
#> 37:    34 3599.581
#> 38:    62 3522.404
#> 39:    45 3536.695
#> 40:    65 3513.470
#> 41:    66 3508.256
#> 42:    27 3599.555
#> 43:    25 3592.962
#> 44:    28 3575.247
#> 45:    26 3598.951
#> 46:    30 3565.686
#> 47:    24 3598.693
#> 48:    75 3599.884
#> 49:    21 3518.545
#> 50:    74 3470.667
#> 51:    10 3581.140
#> 52:     5 3599.448
#> 53:    20 3522.680
#> 54:     8 3597.772
#> 55:    12 3562.160
#> 56:     6 3598.104
#> 57:     7 3599.313
#> 58:    11 3572.775
#> 59:    80 3490.411
#> 60:    83 3599.855
#> 61:    84 3597.616
#> 62:    73 3488.794
#> 63:    82 3599.888
#> 64:    79 3497.521
#> 65:    76 3588.806
#> 66:    90 3533.572
#> 67:    91 2167.462
#> 68:    81 3476.004
#> 69:    77 3521.920
#> 70:    89 3547.806
#> 71:    88 3561.133
#> 72:    85 3586.583
#> 73:     3 3599.468
#> 74:    78 3505.231
#> 75:    87 3571.472
#> 76:    86 3580.236
#> 77:     1 3599.005
#> 78:     4 3599.375
#> 79:     2 3599.866
#> 80:     9 3588.015
#> 81:    22 3598.549
#> 82:    18 3575.171
#> 83:    13 3595.446
#> 84:    23 3593.049
#> 85:    19 3570.473
#> 86:    16 3585.455
#> 87:    31 3548.622
#> 88:    17 3581.727
#> 89:    29 3567.829
#> 90:    15 3593.671
#> 91:    14 3597.412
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
#>   1:      1 estimated 1105.6434     7
#>   2:      2 estimated 1089.5980     9
#>   3:      3 estimated  336.2347     2
#>   4:      4 estimated  316.6604     9
#>   5:      5 estimated  316.0111     5
#>  ---                                 
#> 446:    495 estimated  581.0042     1
#> 447:    496 estimated 1382.2677     8
#> 448:    497 estimated 1388.7580     9
#> 449:    498 estimated  614.0112     4
#> 450:    500 estimated  574.8696     7
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32226.07
#>  2:     9 32229.22
#>  3:     2 32226.63
#>  4:     5 32291.37
#>  5:     4 32305.13
#>  6:    10 32225.17
#>  7:     3 32226.02
#>  8:     6 32306.48
#>  9:     1 32304.18
#> 10:     8 32291.21
```

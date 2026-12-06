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
#> 499:    499    499 1796574513 1796574513 1796575013   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobeadbb92b15bea1bb9985c76e55612f21     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0300 secs
#>  2:     42    iris      nrow     9      b 1100.0292 secs
#>  3:     47    iris      nrow    10      b 1100.0306 secs
#>  4:     66    iris      nrow    14      a 1100.0298 secs
#>  5:     73    iris      nrow    15      c  100.0311 secs
#>  6:     75    iris      nrow    15      e  100.0294 secs
#>  7:     86    iris      nrow    18      a 1100.0305 secs
#>  8:    100    iris      nrow    20      e  100.0309 secs
#>  9:    101    iris      nrow    21      a 1100.0295 secs
#> 10:    103    iris      nrow    21      c  100.0294 secs
#> 11:    123    iris      nrow    25      c  100.0311 secs
#> 12:    125    iris      nrow    25      e  100.0304 secs
#> 13:    161    iris      nrow    33      a 1100.0301 secs
#> 14:    165    iris      nrow    33      e  100.0341 secs
#> 15:    169    iris      nrow    34      d  100.0290 secs
#> 16:    183    iris      nrow    37      c  100.0296 secs
#> 17:    184    iris      nrow    37      d  100.0306 secs
#> 18:    203    iris      nrow    41      c  100.0307 secs
#> 19:    207    iris      nrow    42      b 1100.0314 secs
#> 20:    209    iris      nrow    42      d  100.0337 secs
#> 21:    220    iris      nrow    44      e  100.0301 secs
#> 22:    227    iris      nrow    46      b 1100.0304 secs
#> 23:    229    iris      nrow    46      d  100.0296 secs
#> 24:    231    iris      nrow    47      a 1100.0298 secs
#> 25:    244    iris      nrow    49      d  100.0295 secs
#> 26:    260    iris      ncol     2      e  500.0339 secs
#> 27:    276    iris      ncol     6      a 1500.0312 secs
#> 28:    278    iris      ncol     6      c  500.0294 secs
#> 29:    279    iris      ncol     6      d  500.0312 secs
#> 30:    296    iris      ncol    10      a 1500.0305 secs
#> 31:    320    iris      ncol    14      e  500.0304 secs
#> 32:    340    iris      ncol    18      e  500.0308 secs
#> 33:    347    iris      ncol    20      b 1500.0317 secs
#> 34:    363    iris      ncol    23      c  500.0310 secs
#> 35:    369    iris      ncol    24      d  500.0310 secs
#> 36:    373    iris      ncol    25      c  500.0303 secs
#> 37:    387    iris      ncol    28      b 1500.0339 secs
#> 38:    410    iris      ncol    32      e  500.0289 secs
#> 39:    421    iris      ncol    35      a 1500.0286 secs
#> 40:    436    iris      ncol    38      a 1500.0287 secs
#> 41:    444    iris      ncol    39      d  500.0289 secs
#> 42:    448    iris      ncol    40      c  500.0363 secs
#> 43:    456    iris      ncol    42      a 1500.0313 secs
#> 44:    459    iris      ncol    42      d  500.0299 secs
#> 45:    467    iris      ncol    44      b 1500.0286 secs
#> 46:    468    iris      ncol    44      c  500.0299 secs
#> 47:    475    iris      ncol    45      e  500.0348 secs
#> 48:    482    iris      ncol    47      b 1500.0286 secs
#> 49:    492    iris      ncol    49      b 1500.0302 secs
#> 50:    499    iris      ncol    50      d  500.0288 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 36m 27.6s
#>   Total    : 4d 03h 19m 49.1s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1107.4840
#>   2:      2    iris      nrow     1      b estimated 1091.4383
#>   3:      3    iris      nrow     1      c estimated  335.9572
#>   4:      4    iris      nrow     1      d estimated  317.5963
#>   5:      5    iris      nrow     1      e estimated  317.0805
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1382.0687
#> 497:    497    iris      ncol    50      b estimated 1388.7585
#> 498:    498    iris      ncol    50      c estimated  614.6133
#> 499:    499    iris      ncol    50      d  observed  500.0288
#> 500:    500    iris      ncol    50      e estimated  574.8054
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 36m 27.6s
#>   Parallel : 0d 08h 58m 20.9s
#>   Total    : 4d 03h 19m 49.1s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.0460
#>   2:    461 estimated 1419.6528
#>   3:    462 estimated 1416.7520
#>   4:    472 estimated 1416.7052
#>   5:    457 estimated 1415.9520
#>  ---                           
#> 446:    194 estimated  133.8069
#> 447:    185 estimated  133.2979
#> 448:    204 estimated  132.8168
#> 449:    174 estimated  131.6179
#> 450:    179 estimated  130.4713
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.4840    47
#>   2:      2 estimated 1091.4383    51
#>   3:      3 estimated  335.9572    37
#>   4:      4 estimated  317.5963    66
#>   5:      5 estimated  317.0805    70
#>  ---                                 
#> 446:    495 estimated  582.5401    15
#> 447:    496 estimated 1382.0687    20
#> 448:    497 estimated 1388.7585    16
#> 449:    498 estimated  614.6133     4
#> 450:    500 estimated  574.8054    26
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.4840    47
#>   2:      2 estimated 1091.4383    51
#>   3:      3 estimated  335.9572    37
#>   4:      4 estimated  317.5963    66
#>   5:      5 estimated  317.0805    70
#>  ---                                 
#> 446:    495 estimated  582.5401    15
#> 447:    496 estimated 1382.0687    20
#> 448:    497 estimated 1388.7585    16
#> 449:    498 estimated  614.6133     4
#> 450:    500 estimated  574.8054    26
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3494.468
#>  2:    51 3598.971
#>  3:    37 3594.219
#>  4:    66 3502.278
#>  5:    70 3492.305
#>  6:    53 3590.346
#>  7:    67 3500.432
#>  8:    71 3490.693
#>  9:    48 3493.122
#> 10:    54 3586.628
#> 11:    68 3498.410
#> 12:    72 3488.309
#> 13:    52 3595.570
#> 14:    55 3579.156
#> 15:    69 3494.546
#> 16:    73 3482.364
#> 17:    46 3520.339
#> 18:    50 3599.832
#> 19:    38 3594.995
#> 20:    62 3519.478
#> 21:    43 3569.649
#> 22:    63 3515.050
#> 23:    42 3579.587
#> 24:    58 3549.475
#> 25:    60 3535.070
#> 26:    39 3598.965
#> 27:    36 3598.652
#> 28:    56 3565.725
#> 29:    49 3484.307
#> 30:    41 3583.089
#> 31:    57 3561.927
#> 32:    61 3530.984
#> 33:    40 3594.724
#> 34:    35 3599.779
#> 35:    59 3542.531
#> 36:    44 3539.967
#> 37:    34 3596.753
#> 38:    64 3512.807
#> 39:    45 3539.167
#> 40:    33 3599.749
#> 41:    65 3509.478
#> 42:    26 3599.694
#> 43:    24 3596.200
#> 44:    23 3599.381
#> 45:    27 3589.489
#> 46:    28 3566.514
#> 47:    25 3585.331
#> 48:    74 3481.866
#> 49:    75 3599.885
#> 50:    12 3561.651
#> 51:    10 3584.466
#> 52:    31 3599.551
#> 53:    20 3520.108
#> 54:     8 3598.207
#> 55:     6 3590.329
#> 56:     5 3595.439
#> 57:     7 3595.873
#> 58:    32 3599.260
#> 59:    11 3574.636
#> 60:    81 3481.225
#> 61:    83 3599.712
#> 62:    84 3599.819
#> 63:    82 3472.030
#> 64:    80 3492.942
#> 65:    77 3525.737
#> 66:     2 3599.671
#> 67:    88 3560.529
#> 68:    91 2177.733
#> 69:    78 3511.496
#> 70:    89 3549.647
#> 71:    90 3528.910
#> 72:    76 3595.578
#> 73:    86 3581.253
#> 74:    85 3588.531
#> 75:    79 3502.632
#> 76:    87 3572.171
#> 77:     1 3599.542
#> 78:     3 3599.780
#> 79:     4 3598.583
#> 80:     9 3591.548
#> 81:    29 3556.922
#> 82:    18 3571.855
#> 83:    13 3596.694
#> 84:    21 3599.186
#> 85:    19 3567.733
#> 86:    16 3585.348
#> 87:    30 3550.046
#> 88:    17 3579.187
#> 89:    22 3599.436
#> 90:    15 3592.624
#> 91:    14 3597.733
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
#>   1:      1 estimated 1107.4840    10
#>   2:      2 estimated 1091.4383     6
#>   3:      3 estimated  335.9572     8
#>   4:      4 estimated  317.5963     9
#>   5:      5 estimated  317.0805     7
#>  ---                                 
#> 446:    495 estimated  582.5401     4
#> 447:    496 estimated 1382.0687     8
#> 448:    497 estimated 1388.7585     4
#> 449:    498 estimated  614.6133     2
#> 450:    500 estimated  574.8054     3
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    10 32287.25
#>  2:     6 32299.72
#>  3:     8 32221.89
#>  4:     9 32221.67
#>  5:     7 32287.57
#>  6:     1 32219.08
#>  7:     2 32228.64
#>  8:     5 32300.86
#>  9:     3 32222.16
#> 10:     4 32298.76
```

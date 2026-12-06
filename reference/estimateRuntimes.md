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
#> 499:    499    499 1796572003 1796572003 1796572503   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job93ff654dd4ba7b6fcd4d4201f6c42888     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0286 secs
#>  2:     42    iris      nrow     9      b 1100.0327 secs
#>  3:     47    iris      nrow    10      b 1100.0285 secs
#>  4:     66    iris      nrow    14      a 1100.0288 secs
#>  5:     73    iris      nrow    15      c  100.0284 secs
#>  6:     75    iris      nrow    15      e  100.0280 secs
#>  7:     86    iris      nrow    18      a 1100.0281 secs
#>  8:    100    iris      nrow    20      e  100.0284 secs
#>  9:    101    iris      nrow    21      a 1100.0280 secs
#> 10:    103    iris      nrow    21      c  100.0285 secs
#> 11:    123    iris      nrow    25      c  100.0280 secs
#> 12:    125    iris      nrow    25      e  100.0279 secs
#> 13:    161    iris      nrow    33      a 1100.0319 secs
#> 14:    165    iris      nrow    33      e  100.0281 secs
#> 15:    169    iris      nrow    34      d  100.0286 secs
#> 16:    183    iris      nrow    37      c  100.0280 secs
#> 17:    184    iris      nrow    37      d  100.0279 secs
#> 18:    203    iris      nrow    41      c  100.0275 secs
#> 19:    207    iris      nrow    42      b 1100.0277 secs
#> 20:    209    iris      nrow    42      d  100.0282 secs
#> 21:    220    iris      nrow    44      e  100.0283 secs
#> 22:    227    iris      nrow    46      b 1100.0285 secs
#> 23:    229    iris      nrow    46      d  100.0275 secs
#> 24:    231    iris      nrow    47      a 1100.0311 secs
#> 25:    244    iris      nrow    49      d  100.0273 secs
#> 26:    260    iris      ncol     2      e  500.0277 secs
#> 27:    276    iris      ncol     6      a 1500.0279 secs
#> 28:    278    iris      ncol     6      c  500.0274 secs
#> 29:    279    iris      ncol     6      d  500.0317 secs
#> 30:    296    iris      ncol    10      a 1500.0277 secs
#> 31:    320    iris      ncol    14      e  500.0287 secs
#> 32:    340    iris      ncol    18      e  500.0277 secs
#> 33:    347    iris      ncol    20      b 1500.0280 secs
#> 34:    363    iris      ncol    23      c  500.0317 secs
#> 35:    369    iris      ncol    24      d  500.0269 secs
#> 36:    373    iris      ncol    25      c  500.0277 secs
#> 37:    387    iris      ncol    28      b 1500.0274 secs
#> 38:    410    iris      ncol    32      e  500.0271 secs
#> 39:    421    iris      ncol    35      a 1500.0438 secs
#> 40:    436    iris      ncol    38      a 1500.0288 secs
#> 41:    444    iris      ncol    39      d  500.0293 secs
#> 42:    448    iris      ncol    40      c  500.0294 secs
#> 43:    456    iris      ncol    42      a 1500.0291 secs
#> 44:    459    iris      ncol    42      d  500.0283 secs
#> 45:    467    iris      ncol    44      b 1500.0344 secs
#> 46:    468    iris      ncol    44      c  500.0299 secs
#> 47:    475    iris      ncol    45      e  500.0280 secs
#> 48:    482    iris      ncol    47      b 1500.0280 secs
#> 49:    492    iris      ncol    49      b 1500.0281 secs
#> 50:    499    iris      ncol    50      d  500.0296 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.4s
#>   Remaining: 3d 17h 35m 3.4s
#>   Total    : 4d 03h 18m 24.9s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1104.0432
#>   2:      2    iris      nrow     1      b estimated 1087.9976
#>   3:      3    iris      nrow     1      c estimated  337.7952
#>   4:      4    iris      nrow     1      d estimated  318.7942
#>   5:      5    iris      nrow     1      e estimated  318.8382
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1386.9445
#> 497:    497    iris      ncol    50      b estimated 1393.6333
#> 498:    498    iris      ncol    50      c estimated  615.9265
#> 499:    499    iris      ncol    50      d  observed  500.0296
#> 500:    500    iris      ncol    50      e estimated  577.4780
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.4s
#>   Remaining: 3d 17h 35m 3.4s
#>   Parallel : 0d 08h 58m 10.7s
#>   Total    : 4d 03h 18m 24.9s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.4057
#>   2:    461 estimated 1420.0123
#>   3:    472 estimated 1416.3781
#>   4:    462 estimated 1416.0247
#>   5:    457 estimated 1415.2247
#>  ---                           
#> 446:    199 estimated  133.3643
#> 447:    194 estimated  133.2044
#> 448:    204 estimated  131.6540
#> 449:    174 estimated  131.6156
#> 450:    179 estimated  130.4689
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.0432    48
#>   2:      2 estimated 1087.9976    52
#>   3:      3 estimated  337.7952    37
#>   4:      4 estimated  318.7942    70
#>   5:      5 estimated  318.8382    33
#>  ---                                 
#> 446:    495 estimated  583.2126    15
#> 447:    496 estimated 1386.9445    18
#> 448:    497 estimated 1393.6333    13
#> 449:    498 estimated  615.9265     4
#> 450:    500 estimated  577.4780    20
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.0432    48
#>   2:      2 estimated 1087.9976    52
#>   3:      3 estimated  337.7952    37
#>   4:      4 estimated  318.7942    70
#>   5:      5 estimated  318.8382    33
#>  ---                                 
#> 446:    495 estimated  583.2126    15
#> 447:    496 estimated 1386.9445    18
#> 448:    497 estimated 1393.6333    13
#> 449:    498 estimated  615.9265     4
#> 450:    500 estimated  577.4780    20
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3486.846
#>  2:    52 3599.094
#>  3:    37 3595.422
#>  4:    70 3492.299
#>  5:    33 3598.712
#>  6:    49 3480.483
#>  7:    54 3589.627
#>  8:    71 3490.475
#>  9:    34 3593.659
#> 10:    53 3599.693
#> 11:    55 3587.500
#> 12:    72 3484.195
#> 13:    51 3596.357
#> 14:    56 3580.062
#> 15:    73 3478.970
#> 16:    69 3494.589
#> 17:    46 3517.767
#> 18:    50 3599.794
#> 19:    42 3572.585
#> 20:    66 3509.026
#> 21:    63 3519.015
#> 22:    43 3568.505
#> 23:    67 3506.485
#> 24:    64 3516.494
#> 25:    38 3598.884
#> 26:    61 3534.095
#> 27:    47 3494.462
#> 28:    39 3592.926
#> 29:    58 3557.936
#> 30:    57 3568.255
#> 31:    41 3582.282
#> 32:    36 3599.569
#> 33:    40 3587.547
#> 34:    59 3548.797
#> 35:    60 3541.408
#> 36:    44 3534.685
#> 37:    35 3595.767
#> 38:    62 3523.122
#> 39:    45 3533.885
#> 40:    65 3513.755
#> 41:    68 3503.930
#> 42:    27 3595.929
#> 43:    24 3595.624
#> 44:    26 3585.308
#> 45:    25 3598.069
#> 46:    28 3571.099
#> 47:    23 3599.496
#> 48:    75 3599.950
#> 49:    12 3563.015
#> 50:    74 3599.886
#> 51:     8 3591.893
#> 52:    31 3599.822
#> 53:    20 3520.471
#> 54:     7 3593.115
#> 55:    11 3565.302
#> 56:     5 3593.197
#> 57:     6 3598.596
#> 58:    32 3599.984
#> 59:    10 3578.986
#> 60:     4 3599.450
#> 61:     2 3599.605
#> 62:    82 3599.617
#> 63:    81 3472.474
#> 64:    79 3497.354
#> 65:    76 3582.391
#> 66:    85 3580.893
#> 67:    86 3575.120
#> 68:    91 1894.142
#> 69:    80 3482.782
#> 70:    90 3520.610
#> 71:    77 3523.181
#> 72:    88 3553.073
#> 73:    89 3542.847
#> 74:     3 3597.719
#> 75:    83 3597.632
#> 76:    78 3507.978
#> 77:    84 3588.894
#> 78:    87 3563.575
#> 79:     1 3599.798
#> 80:     9 3585.360
#> 81:    22 3597.488
#> 82:    18 3573.495
#> 83:    13 3599.921
#> 84:    21 3598.693
#> 85:    19 3569.671
#> 86:    14 3595.817
#> 87:    30 3549.099
#> 88:    17 3580.442
#> 89:    29 3564.218
#> 90:    15 3597.318
#> 91:    16 3594.064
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
#>   1:      1 estimated 1104.0432     4
#>   2:      2 estimated 1087.9976     6
#>   3:      3 estimated  337.7952     6
#>   4:      4 estimated  318.7942     4
#>   5:      5 estimated  318.8382     1
#>  ---                                 
#> 446:    495 estimated  583.2126     6
#> 447:    496 estimated 1386.9445     2
#> 448:    497 estimated 1393.6333     9
#> 449:    498 estimated  615.9265    10
#> 450:    500 estimated  577.4780     1
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     4 32278.10
#>  2:     6 32214.64
#>  3:     1 32219.80
#>  4:     9 32288.24
#>  5:     8 32290.67
#>  6:     5 32213.91
#>  7:    10 32215.46
#>  8:     2 32278.23
#>  9:     7 32290.44
#> 10:     3 32213.93
```

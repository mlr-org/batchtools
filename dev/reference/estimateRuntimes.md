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
#> 499:    499    499 1796749446 1796749446 1796749946   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job9502c980f7a0bde8f96f5834d6cb2af0     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0355 secs
#>  2:     42    iris      nrow     9      b 1100.0352 secs
#>  3:     47    iris      nrow    10      b 1100.0355 secs
#>  4:     66    iris      nrow    14      a 1100.0358 secs
#>  5:     73    iris      nrow    15      c  100.0355 secs
#>  6:     75    iris      nrow    15      e  100.0353 secs
#>  7:     86    iris      nrow    18      a 1100.0389 secs
#>  8:    100    iris      nrow    20      e  100.0356 secs
#>  9:    101    iris      nrow    21      a 1100.0358 secs
#> 10:    103    iris      nrow    21      c  100.0359 secs
#> 11:    123    iris      nrow    25      c  100.0352 secs
#> 12:    125    iris      nrow    25      e  100.0355 secs
#> 13:    161    iris      nrow    33      a 1100.0404 secs
#> 14:    165    iris      nrow    33      e  100.0357 secs
#> 15:    169    iris      nrow    34      d  100.0358 secs
#> 16:    183    iris      nrow    37      c  100.0353 secs
#> 17:    184    iris      nrow    37      d  100.0354 secs
#> 18:    203    iris      nrow    41      c  100.0353 secs
#> 19:    207    iris      nrow    42      b 1100.0356 secs
#> 20:    209    iris      nrow    42      d  100.0356 secs
#> 21:    220    iris      nrow    44      e  100.0354 secs
#> 22:    227    iris      nrow    46      b 1100.0358 secs
#> 23:    229    iris      nrow    46      d  100.0354 secs
#> 24:    231    iris      nrow    47      a 1100.0395 secs
#> 25:    244    iris      nrow    49      d  100.0360 secs
#> 26:    260    iris      ncol     2      e  500.0357 secs
#> 27:    276    iris      ncol     6      a 1500.0354 secs
#> 28:    278    iris      ncol     6      c  500.0355 secs
#> 29:    279    iris      ncol     6      d  500.0370 secs
#> 30:    296    iris      ncol    10      a 1500.0358 secs
#> 31:    320    iris      ncol    14      e  500.0360 secs
#> 32:    340    iris      ncol    18      e  500.0356 secs
#> 33:    347    iris      ncol    20      b 1500.0357 secs
#> 34:    363    iris      ncol    23      c  500.0357 secs
#> 35:    369    iris      ncol    24      d  500.0391 secs
#> 36:    373    iris      ncol    25      c  500.0365 secs
#> 37:    387    iris      ncol    28      b 1500.0355 secs
#> 38:    410    iris      ncol    32      e  500.0357 secs
#> 39:    421    iris      ncol    35      a 1500.0356 secs
#> 40:    436    iris      ncol    38      a 1500.0403 secs
#> 41:    444    iris      ncol    39      d  500.0371 secs
#> 42:    448    iris      ncol    40      c  500.0363 secs
#> 43:    456    iris      ncol    42      a 1500.0361 secs
#> 44:    459    iris      ncol    42      d  500.0355 secs
#> 45:    467    iris      ncol    44      b 1500.0357 secs
#> 46:    468    iris      ncol    44      c  500.0356 secs
#> 47:    475    iris      ncol    45      e  500.0359 secs
#> 48:    482    iris      ncol    47      b 1500.0358 secs
#> 49:    492    iris      ncol    49      b 1500.0399 secs
#> 50:    499    iris      ncol    50      d  500.0364 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 34m 47.3s
#>   Total    : 4d 03h 18m 9.1s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1103.4902
#>   2:      2    iris      nrow     1      b estimated 1087.2839
#>   3:      3    iris      nrow     1      c estimated  335.2823
#>   4:      4    iris      nrow     1      d estimated  316.6681
#>   5:      5    iris      nrow     1      e estimated  315.1120
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1388.6314
#> 497:    497    iris      ncol    50      b estimated 1395.5210
#> 498:    498    iris      ncol    50      c estimated  617.5336
#> 499:    499    iris      ncol    50      d  observed  500.0364
#> 500:    500    iris      ncol    50      e estimated  578.8190
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 34m 47.3s
#>   Parallel : 0d 08h 58m 13.7s
#>   Total    : 4d 03h 18m 9.1s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.4113
#>   2:    461 estimated 1421.0180
#>   3:    462 estimated 1416.8310
#>   4:    457 estimated 1416.8310
#>   5:    472 estimated 1415.9843
#>  ---                           
#> 446:    204 estimated  134.0149
#> 447:    164 estimated  133.2331
#> 448:    185 estimated  133.0959
#> 449:    174 estimated  130.8831
#> 450:    179 estimated  129.7363
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4902    48
#>   2:      2 estimated 1087.2839    52
#>   3:      3 estimated  335.2823    37
#>   4:      4 estimated  316.6681    33
#>   5:      5 estimated  315.1120    32
#>  ---                                 
#> 446:    495 estimated  583.7536    15
#> 447:    496 estimated 1388.6314    15
#> 448:    497 estimated 1395.5210    13
#> 449:    498 estimated  617.5336     4
#> 450:    500 estimated  578.8190    17
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4902    48
#>   2:      2 estimated 1087.2839    52
#>   3:      3 estimated  335.2823    37
#>   4:      4 estimated  316.6681    33
#>   5:      5 estimated  315.1120    32
#>  ---                                 
#> 446:    495 estimated  583.7536    15
#> 447:    496 estimated 1388.6314    15
#> 448:    497 estimated 1395.5210    13
#> 449:    498 estimated  617.5336     4
#> 450:    500 estimated  578.8190    17
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3485.755
#>  2:    52 3598.002
#>  3:    37 3599.906
#>  4:    33 3597.736
#>  5:    32 3599.949
#>  6:    49 3481.495
#>  7:    53 3597.134
#>  8:    51 3596.050
#>  9:    70 3489.327
#> 10:    68 3495.802
#> 11:    71 3486.316
#> 12:    54 3587.267
#> 13:    69 3493.494
#> 14:    72 3483.035
#> 15:    46 3517.182
#> 16:    50 3599.922
#> 17:    38 3595.369
#> 18:    62 3519.625
#> 19:    66 3504.715
#> 20:    43 3559.966
#> 21:    63 3516.686
#> 22:    67 3501.376
#> 23:    42 3569.766
#> 24:    58 3548.493
#> 25:    60 3531.901
#> 26:    47 3494.198
#> 27:    39 3594.552
#> 28:    35 3599.796
#> 29:    56 3574.453
#> 30:    41 3576.617
#> 31:    55 3582.714
#> 32:    59 3541.611
#> 33:    40 3582.220
#> 34:    36 3598.179
#> 35:    57 3562.211
#> 36:    44 3526.092
#> 37:    34 3599.522
#> 38:    64 3513.825
#> 39:    45 3525.292
#> 40:    61 3522.343
#> 41:    65 3510.008
#> 42:    28 3595.195
#> 43:    24 3599.277
#> 44:    26 3589.039
#> 45:    27 3597.236
#> 46:    29 3567.497
#> 47:    23 3599.768
#> 48:    75 3599.899
#> 49:    12 3559.680
#> 50:    74 3471.045
#> 51:     8 3594.704
#> 52:    31 3599.327
#> 53:    20 3520.672
#> 54:     7 3599.994
#> 55:     6 3592.011
#> 56:     5 3597.149
#> 57:    11 3572.359
#> 58:    10 3577.247
#> 59:    79 3490.968
#> 60:    81 3477.224
#> 61:    82 3598.786
#> 62:    73 3488.726
#> 63:    80 3481.169
#> 64:    78 3504.567
#> 65:     3 3599.367
#> 66:    87 3569.207
#> 67:    83 3599.970
#> 68:    91 2042.626
#> 69:    90 3529.554
#> 70:    88 3561.022
#> 71:    77 3520.801
#> 72:    76 3579.636
#> 73:    86 3575.984
#> 74:    85 3586.769
#> 75:    84 3596.060
#> 76:    89 3554.198
#> 77:     1 3598.805
#> 78:     2 3599.078
#> 79:     4 3599.202
#> 80:     9 3586.262
#> 81:    30 3560.491
#> 82:    18 3575.326
#> 83:    16 3587.433
#> 84:    22 3596.856
#> 85:    19 3571.080
#> 86:    13 3599.061
#> 87:    21 3599.953
#> 88:    17 3579.551
#> 89:    25 3590.480
#> 90:    14 3599.697
#> 91:    15 3595.348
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
#>   1:      1 estimated 1103.4902     1
#>   2:      2 estimated 1087.2839     7
#>   3:      3 estimated  335.2823     8
#>   4:      4 estimated  316.6681     2
#>   5:      5 estimated  315.1120     3
#>  ---                                 
#> 446:    495 estimated  583.7536     6
#> 447:    496 estimated 1388.6314     1
#> 448:    497 estimated 1395.5210     9
#> 449:    498 estimated  617.5336     9
#> 450:    500 estimated  578.8190     9
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32291.56
#>  2:     7 32209.80
#>  3:     8 32211.56
#>  4:     2 32211.50
#>  5:     3 32275.78
#>  6:     5 32290.67
#>  7:     6 32276.45
#>  8:     4 32217.32
#>  9:    10 32208.87
#> 10:     9 32293.74
```

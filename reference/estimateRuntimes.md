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
#> 499:    499    499 1796572359 1796572359 1796572859   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job41c740677fdab9d234ed8a554b8b5bd1     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0288 secs
#>  2:     42    iris      nrow     9      b 1100.0290 secs
#>  3:     47    iris      nrow    10      b 1100.0289 secs
#>  4:     66    iris      nrow    14      a 1100.0286 secs
#>  5:     73    iris      nrow    15      c  100.0287 secs
#>  6:     75    iris      nrow    15      e  100.0330 secs
#>  7:     86    iris      nrow    18      a 1100.0289 secs
#>  8:    100    iris      nrow    20      e  100.0293 secs
#>  9:    101    iris      nrow    21      a 1100.0290 secs
#> 10:    103    iris      nrow    21      c  100.0286 secs
#> 11:    123    iris      nrow    25      c  100.0287 secs
#> 12:    125    iris      nrow    25      e  100.0339 secs
#> 13:    161    iris      nrow    33      a 1100.0286 secs
#> 14:    165    iris      nrow    33      e  100.0288 secs
#> 15:    169    iris      nrow    34      d  100.0289 secs
#> 16:    183    iris      nrow    37      c  100.0287 secs
#> 17:    184    iris      nrow    37      d  100.0286 secs
#> 18:    203    iris      nrow    41      c  100.0287 secs
#> 19:    207    iris      nrow    42      b 1100.0289 secs
#> 20:    209    iris      nrow    42      d  100.0288 secs
#> 21:    220    iris      nrow    44      e  100.0312 secs
#> 22:    227    iris      nrow    46      b 1100.0285 secs
#> 23:    229    iris      nrow    46      d  100.0329 secs
#> 24:    231    iris      nrow    47      a 1100.0288 secs
#> 25:    244    iris      nrow    49      d  100.0287 secs
#> 26:    260    iris      ncol     2      e  500.0290 secs
#> 27:    276    iris      ncol     6      a 1500.0286 secs
#> 28:    278    iris      ncol     6      c  500.0330 secs
#> 29:    279    iris      ncol     6      d  500.0290 secs
#> 30:    296    iris      ncol    10      a 1500.0298 secs
#> 31:    320    iris      ncol    14      e  500.0289 secs
#> 32:    340    iris      ncol    18      e  500.0291 secs
#> 33:    347    iris      ncol    20      b 1500.0288 secs
#> 34:    363    iris      ncol    23      c  500.0293 secs
#> 35:    369    iris      ncol    24      d  500.0289 secs
#> 36:    373    iris      ncol    25      c  500.0290 secs
#> 37:    387    iris      ncol    28      b 1500.0288 secs
#> 38:    410    iris      ncol    32      e  500.0284 secs
#> 39:    421    iris      ncol    35      a 1500.0285 secs
#> 40:    436    iris      ncol    38      a 1500.0290 secs
#> 41:    444    iris      ncol    39      d  500.0287 secs
#> 42:    448    iris      ncol    40      c  500.0285 secs
#> 43:    456    iris      ncol    42      a 1500.0285 secs
#> 44:    459    iris      ncol    42      d  500.0286 secs
#> 45:    467    iris      ncol    44      b 1500.0289 secs
#> 46:    468    iris      ncol    44      c  500.0290 secs
#> 47:    475    iris      ncol    45      e  500.0285 secs
#> 48:    482    iris      ncol    47      b 1500.0284 secs
#> 49:    492    iris      ncol    49      b 1500.0304 secs
#> 50:    499    iris      ncol    50      d  500.0295 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 33m 16.2s
#>   Total    : 4d 03h 16m 37.7s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1104.4427
#>   2:      2    iris      nrow     1      b estimated 1088.2370
#>   3:      3    iris      nrow     1      c estimated  338.2363
#>   4:      4    iris      nrow     1      d estimated  317.3021
#>   5:      5    iris      nrow     1      e estimated  317.2135
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.8231
#> 497:    497    iris      ncol    50      b estimated 1394.9129
#> 498:    498    iris      ncol    50      c estimated  617.0866
#> 499:    499    iris      ncol    50      d  observed  500.0295
#> 500:    500    iris      ncol    50      e estimated  577.6785
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 33m 16.2s
#>   Parallel : 0d 08h 57m 59.9s
#>   Total    : 4d 03h 16m 37.7s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.2032
#>   2:    461 estimated 1420.8099
#>   3:    462 estimated 1416.9090
#>   4:    457 estimated 1416.9090
#>   5:    472 estimated 1415.8624
#>  ---                           
#> 446:    194 estimated  133.0456
#> 447:    185 estimated  132.8973
#> 448:    204 estimated  132.2953
#> 449:    174 estimated  131.8567
#> 450:    179 estimated  130.7100
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.4427    48
#>   2:      2 estimated 1088.2370    52
#>   3:      3 estimated  338.2363    37
#>   4:      4 estimated  317.3021    33
#>   5:      5 estimated  317.2135    70
#>  ---                                 
#> 446:    495 estimated  582.6131    15
#> 447:    496 estimated 1387.8231    17
#> 448:    497 estimated 1394.9129    13
#> 449:    498 estimated  617.0866     4
#> 450:    500 estimated  577.6785    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.4427    48
#>   2:      2 estimated 1088.2370    52
#>   3:      3 estimated  338.2363    37
#>   4:      4 estimated  317.3021    33
#>   5:      5 estimated  317.2135    70
#>  ---                                 
#> 446:    495 estimated  582.6131    15
#> 447:    496 estimated 1387.8231    17
#> 448:    497 estimated 1394.9129    13
#> 449:    498 estimated  617.0866     4
#> 450:    500 estimated  577.6785    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3485.753
#>  2:    52 3597.896
#>  3:    37 3597.222
#>  4:    33 3597.749
#>  5:    70 3491.974
#>  6:    49 3481.227
#>  7:    53 3599.919
#>  8:    67 3499.679
#>  9:    71 3490.511
#> 10:    54 3587.493
#> 11:    68 3496.813
#> 12:    72 3487.811
#> 13:    55 3579.971
#> 14:    69 3493.835
#> 15:    73 3482.431
#> 16:    46 3518.540
#> 17:    50 3599.300
#> 18:    38 3594.571
#> 19:    63 3514.115
#> 20:    65 3510.703
#> 21:    43 3573.800
#> 22:    64 3511.854
#> 23:    66 3508.138
#> 24:    42 3581.774
#> 25:    59 3535.628
#> 26:    60 3531.214
#> 27:    47 3492.569
#> 28:    39 3596.129
#> 29:    35 3599.503
#> 30:    36 3597.687
#> 31:    41 3587.831
#> 32:    57 3556.797
#> 33:    58 3542.488
#> 34:    40 3592.147
#> 35:    56 3564.574
#> 36:    44 3538.423
#> 37:    51 3597.944
#> 38:    34 3597.381
#> 39:    45 3536.913
#> 40:    62 3515.700
#> 41:    61 3519.195
#> 42:    28 3593.943
#> 43:    25 3587.969
#> 44:    24 3598.225
#> 45:    26 3599.943
#> 46:    29 3565.529
#> 47:    27 3581.265
#> 48:    75 3599.980
#> 49:    20 3518.126
#> 50:    74 3477.604
#> 51:     8 3593.102
#> 52:    31 3599.930
#> 53:     6 3590.829
#> 54:     7 3596.164
#> 55:    12 3555.664
#> 56:     5 3592.850
#> 57:    10 3574.724
#> 58:    32 3599.077
#> 59:    11 3570.523
#> 60:    83 3599.633
#> 61:    82 3599.766
#> 62:    84 3589.501
#> 63:     4 3599.464
#> 64:    81 3472.742
#> 65:    79 3490.930
#> 66:    77 3523.215
#> 67:    86 3571.316
#> 68:    89 3547.793
#> 69:    91 2022.337
#> 70:    80 3482.129
#> 71:    88 3554.205
#> 72:     3 3599.445
#> 73:    76 3587.070
#> 74:    87 3562.930
#> 75:    78 3506.028
#> 76:    90 3523.537
#> 77:     2 3599.414
#> 78:    85 3579.142
#> 79:     1 3599.904
#> 80:     9 3585.711
#> 81:    22 3597.239
#> 82:    18 3569.829
#> 83:    13 3596.737
#> 84:    21 3597.131
#> 85:    19 3565.935
#> 86:    16 3581.968
#> 87:    30 3551.049
#> 88:    17 3575.983
#> 89:    23 3598.237
#> 90:    14 3595.217
#> 91:    15 3590.025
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
#>   1:      1 estimated 1104.4427    10
#>   2:      2 estimated 1088.2370     9
#>   3:      3 estimated  338.2363    10
#>   4:      4 estimated  317.3021     8
#>   5:      5 estimated  317.2135     1
#>  ---                                 
#> 446:    495 estimated  582.6131     4
#> 447:    496 estimated 1387.8231     1
#> 448:    497 estimated 1394.9129     9
#> 449:    498 estimated  617.0866     5
#> 450:    500 estimated  577.6785     9
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    10 32205.11
#>  2:     9 32279.93
#>  3:     8 32208.53
#>  4:     1 32278.82
#>  5:     3 32202.97
#>  6:     6 32204.21
#>  7:     2 32204.49
#>  8:     4 32279.54
#>  9:     5 32266.25
#> 10:     7 32266.37
```

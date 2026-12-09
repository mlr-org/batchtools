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
#> 499:    499    499 1796803532 1796803532 1796804032   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job938892aca166fe632a54b7a37c7f5545     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0292 secs
#>  2:     42    iris      nrow     9      b 1100.0292 secs
#>  3:     47    iris      nrow    10      b 1100.0293 secs
#>  4:     66    iris      nrow    14      a 1100.0293 secs
#>  5:     73    iris      nrow    15      c  100.0331 secs
#>  6:     75    iris      nrow    15      e  100.0294 secs
#>  7:     86    iris      nrow    18      a 1100.0293 secs
#>  8:    100    iris      nrow    20      e  100.0292 secs
#>  9:    101    iris      nrow    21      a 1100.0293 secs
#> 10:    103    iris      nrow    21      c  100.0294 secs
#> 11:    123    iris      nrow    25      c  100.0291 secs
#> 12:    125    iris      nrow    25      e  100.0295 secs
#> 13:    161    iris      nrow    33      a 1100.0336 secs
#> 14:    165    iris      nrow    33      e  100.0299 secs
#> 15:    169    iris      nrow    34      d  100.0292 secs
#> 16:    183    iris      nrow    37      c  100.0293 secs
#> 17:    184    iris      nrow    37      d  100.0296 secs
#> 18:    203    iris      nrow    41      c  100.0292 secs
#> 19:    207    iris      nrow    42      b 1100.0336 secs
#> 20:    209    iris      nrow    42      d  100.0292 secs
#> 21:    220    iris      nrow    44      e  100.0295 secs
#> 22:    227    iris      nrow    46      b 1100.0293 secs
#> 23:    229    iris      nrow    46      d  100.0297 secs
#> 24:    231    iris      nrow    47      a 1100.0294 secs
#> 25:    244    iris      nrow    49      d  100.0292 secs
#> 26:    260    iris      ncol     2      e  500.0304 secs
#> 27:    276    iris      ncol     6      a 1500.0295 secs
#> 28:    278    iris      ncol     6      c  500.0298 secs
#> 29:    279    iris      ncol     6      d  500.0299 secs
#> 30:    296    iris      ncol    10      a 1500.0332 secs
#> 31:    320    iris      ncol    14      e  500.0296 secs
#> 32:    340    iris      ncol    18      e  500.0301 secs
#> 33:    347    iris      ncol    20      b 1500.0311 secs
#> 34:    363    iris      ncol    23      c  500.0295 secs
#> 35:    369    iris      ncol    24      d  500.0294 secs
#> 36:    373    iris      ncol    25      c  500.0294 secs
#> 37:    387    iris      ncol    28      b 1500.0299 secs
#> 38:    410    iris      ncol    32      e  500.0298 secs
#> 39:    421    iris      ncol    35      a 1500.0310 secs
#> 40:    436    iris      ncol    38      a 1500.0299 secs
#> 41:    444    iris      ncol    39      d  500.0330 secs
#> 42:    448    iris      ncol    40      c  500.0299 secs
#> 43:    456    iris      ncol    42      a 1500.0295 secs
#> 44:    459    iris      ncol    42      d  500.0297 secs
#> 45:    467    iris      ncol    44      b 1500.0294 secs
#> 46:    468    iris      ncol    44      c  500.0344 secs
#> 47:    475    iris      ncol    45      e  500.0296 secs
#> 48:    482    iris      ncol    47      b 1500.0298 secs
#> 49:    492    iris      ncol    49      b 1500.0298 secs
#> 50:    499    iris      ncol    50      d  500.0300 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 34m 47.5s
#>   Total    : 4d 03h 18m 9.0s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.4836
#>   2:      2    iris      nrow     1      b estimated 1089.2777
#>   3:      3    iris      nrow     1      c estimated  335.3969
#>   4:      4    iris      nrow     1      d estimated  316.1024
#>   5:      5    iris      nrow     1      e estimated  316.4397
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1382.0689
#> 497:    497    iris      ncol    50      b estimated 1388.7585
#> 498:    498    iris      ncol    50      c estimated  613.6531
#> 499:    499    iris      ncol    50      d  observed  500.0300
#> 500:    500    iris      ncol    50      e estimated  573.6047
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 34m 47.5s
#>   Parallel : 0d 08h 58m 12.8s
#>   Total    : 4d 03h 18m 9.0s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.2462
#>   2:    461 estimated 1419.8529
#>   3:    462 estimated 1416.2262
#>   4:    472 estimated 1416.0194
#>   5:    457 estimated 1415.4262
#>  ---                           
#> 446:    204 estimated  133.5888
#> 447:    164 estimated  133.2069
#> 448:    194 estimated  133.1791
#> 449:    174 estimated  130.8569
#> 450:    179 estimated  129.7102
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.4836    47
#>   2:      2 estimated 1089.2777    51
#>   3:      3 estimated  335.3969    37
#>   4:      4 estimated  316.1024    69
#>   5:      5 estimated  316.4397    32
#>  ---                                 
#> 446:    495 estimated  579.7393    19
#> 447:    496 estimated 1382.0689    21
#> 448:    497 estimated 1388.7585    17
#> 449:    498 estimated  613.6531     4
#> 450:    500 estimated  573.6047    26
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.4836    47
#>   2:      2 estimated 1089.2777    51
#>   3:      3 estimated  335.3969    37
#>   4:      4 estimated  316.1024    69
#>   5:      5 estimated  316.4397    32
#>  ---                                 
#> 446:    495 estimated  579.7393    19
#> 447:    496 estimated 1382.0689    21
#> 448:    497 estimated 1388.7585    17
#> 449:    498 estimated  613.6531     4
#> 450:    500 estimated  573.6047    26
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3492.209
#>  2:    51 3593.970
#>  3:    37 3598.993
#>  4:    69 3491.336
#>  5:    32 3598.587
#>  6:    48 3486.509
#>  7:    53 3593.787
#>  8:    70 3489.811
#>  9:    33 3595.733
#> 10:    52 3598.502
#> 11:    54 3583.810
#> 12:    71 3487.946
#> 13:    67 3496.146
#> 14:    55 3578.084
#> 15:    72 3483.306
#> 16:    68 3493.772
#> 17:    46 3516.489
#> 18:    50 3599.791
#> 19:    42 3564.447
#> 20:    62 3516.959
#> 21:    34 3598.924
#> 22:    43 3560.304
#> 23:    63 3514.167
#> 24:    38 3598.879
#> 25:    60 3528.366
#> 26:    58 3542.731
#> 27:    39 3592.777
#> 28:    36 3597.786
#> 29:    35 3598.887
#> 30:    49 3484.866
#> 31:    41 3582.648
#> 32:    56 3565.092
#> 33:    59 3536.338
#> 34:    40 3589.391
#> 35:    57 3558.146
#> 36:    44 3531.644
#> 37:    61 3519.044
#> 38:    64 3512.042
#> 39:    45 3530.844
#> 40:    65 3508.662
#> 41:    66 3503.993
#> 42:    28 3592.475
#> 43:    25 3589.455
#> 44:    27 3581.814
#> 45:    26 3598.303
#> 46:    30 3561.494
#> 47:    23 3598.946
#> 48:    75 3599.770
#> 49:    20 3520.839
#> 50:    74 3599.436
#> 51:     7 3599.396
#> 52:    21 3514.495
#> 53:     6 3593.133
#> 54:     9 3591.582
#> 55:    12 3559.172
#> 56:     5 3596.937
#> 57:    10 3577.006
#> 58:    11 3575.310
#> 59:    83 3599.650
#> 60:    82 3470.661
#> 61:    81 3479.609
#> 62:    80 3488.131
#> 63:    73 3490.773
#> 64:    79 3496.405
#> 65:    76 3586.300
#> 66:    88 3561.669
#> 67:    87 3572.261
#> 68:    91 2174.132
#> 69:    78 3508.718
#> 70:    89 3550.587
#> 71:    85 3592.296
#> 72:    77 3525.741
#> 73:    84 3598.597
#> 74:     3 3599.494
#> 75:    86 3581.253
#> 76:     1 3598.568
#> 77:    90 3533.180
#> 78:     4 3598.125
#> 79:     2 3599.269
#> 80:     8 3598.663
#> 81:    29 3564.592
#> 82:    18 3578.385
#> 83:    13 3597.538
#> 84:    22 3596.673
#> 85:    19 3571.466
#> 86:    16 3585.949
#> 87:    31 3548.775
#> 88:    17 3581.999
#> 89:    24 3597.803
#> 90:    15 3595.852
#> 91:    14 3599.079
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
#>   1:      1 estimated 1105.4836     7
#>   2:      2 estimated 1089.2777     3
#>   3:      3 estimated  335.3969     3
#>   4:      4 estimated  316.1024     2
#>   5:      5 estimated  316.4397     1
#>  ---                                 
#> 446:    495 estimated  579.7393     7
#> 447:    496 estimated 1382.0689     2
#> 448:    497 estimated 1388.7585     4
#> 449:    498 estimated  613.6531     2
#> 450:    500 estimated  573.6047     1
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32275.38
#>  2:     3 32212.41
#>  3:     2 32275.68
#>  4:     1 32211.30
#>  5:     5 32216.76
#>  6:     9 32212.15
#>  7:     6 32292.76
#>  8:    10 32291.00
#>  9:     4 32289.99
#> 10:     8 32210.06
```

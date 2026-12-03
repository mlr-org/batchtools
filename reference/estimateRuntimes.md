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
#> 499:    499    499 1796305441 1796305441 1796305941   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job2fbf62b7d3c8d8924b139a7c5b5a655c     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0351 secs
#>  2:     42    iris      nrow     9      b 1100.0352 secs
#>  3:     47    iris      nrow    10      b 1100.0386 secs
#>  4:     66    iris      nrow    14      a 1100.0356 secs
#>  5:     73    iris      nrow    15      c  100.0362 secs
#>  6:     75    iris      nrow    15      e  100.0350 secs
#>  7:     86    iris      nrow    18      a 1100.0335 secs
#>  8:    100    iris      nrow    20      e  100.0336 secs
#>  9:    101    iris      nrow    21      a 1100.0375 secs
#> 10:    103    iris      nrow    21      c  100.0361 secs
#> 11:    123    iris      nrow    25      c  100.0357 secs
#> 12:    125    iris      nrow    25      e  100.0340 secs
#> 13:    161    iris      nrow    33      a 1100.0344 secs
#> 14:    165    iris      nrow    33      e  100.0337 secs
#> 15:    169    iris      nrow    34      d  100.0354 secs
#> 16:    183    iris      nrow    37      c  100.0360 secs
#> 17:    184    iris      nrow    37      d  100.0356 secs
#> 18:    203    iris      nrow    41      c  100.0341 secs
#> 19:    207    iris      nrow    42      b 1100.0340 secs
#> 20:    209    iris      nrow    42      d  100.0386 secs
#> 21:    220    iris      nrow    44      e  100.0372 secs
#> 22:    227    iris      nrow    46      b 1100.0362 secs
#> 23:    229    iris      nrow    46      d  100.0351 secs
#> 24:    231    iris      nrow    47      a 1100.0341 secs
#> 25:    244    iris      nrow    49      d  100.0337 secs
#> 26:    260    iris      ncol     2      e  500.0347 secs
#> 27:    276    iris      ncol     6      a 1500.0356 secs
#> 28:    278    iris      ncol     6      c  500.0351 secs
#> 29:    279    iris      ncol     6      d  500.0342 secs
#> 30:    296    iris      ncol    10      a 1500.0347 secs
#> 31:    320    iris      ncol    14      e  500.0396 secs
#> 32:    340    iris      ncol    18      e  500.0357 secs
#> 33:    347    iris      ncol    20      b 1500.0352 secs
#> 34:    363    iris      ncol    23      c  500.0337 secs
#> 35:    369    iris      ncol    24      d  500.0337 secs
#> 36:    373    iris      ncol    25      c  500.0388 secs
#> 37:    387    iris      ncol    28      b 1500.0352 secs
#> 38:    410    iris      ncol    32      e  500.0349 secs
#> 39:    421    iris      ncol    35      a 1500.0337 secs
#> 40:    436    iris      ncol    38      a 1500.0330 secs
#> 41:    444    iris      ncol    39      d  500.0382 secs
#> 42:    448    iris      ncol    40      c  500.0346 secs
#> 43:    456    iris      ncol    42      a 1500.0350 secs
#> 44:    459    iris      ncol    42      d  500.0332 secs
#> 45:    467    iris      ncol    44      b 1500.0333 secs
#> 46:    468    iris      ncol    44      c  500.0394 secs
#> 47:    475    iris      ncol    45      e  500.0347 secs
#> 48:    482    iris      ncol    47      b 1500.0336 secs
#> 49:    492    iris      ncol    49      b 1500.0331 secs
#> 50:    499    iris      ncol    50      d  500.0429 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 37m 36.0s
#>   Total    : 4d 03h 20m 57.7s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6493
#>   2:      2    iris      nrow     1      b estimated 1089.6039
#>   3:      3    iris      nrow     1      c estimated  337.8022
#>   4:      4    iris      nrow     1      d estimated  318.5078
#>   5:      5    iris      nrow     1      e estimated  318.7115
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.7482
#> 497:    497    iris      ncol    50      b estimated 1394.2778
#> 498:    498    iris      ncol    50      c estimated  617.7352
#> 499:    499    iris      ncol    50      d  observed  500.0429
#> 500:    500    iris      ncol    50      e estimated  578.3539
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 37m 36.0s
#>   Parallel : 0d 08h 58m 28.7s
#>   Total    : 4d 03h 20m 57.7s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.4086
#>   2:    461 estimated 1421.0153
#>   3:    457 estimated 1417.9543
#>   4:    462 estimated 1417.9543
#>   5:    472 estimated 1415.1076
#>  ---                           
#> 446:    194 estimated  133.3072
#> 447:    189 estimated  132.6404
#> 448:    204 estimated  132.5569
#> 449:    174 estimated  131.6229
#> 450:    179 estimated  130.4763
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6493    48
#>   2:      2 estimated 1089.6039    51
#>   3:      3 estimated  337.8022    37
#>   4:      4 estimated  318.5078    69
#>   5:      5 estimated  318.7115    32
#>  ---                                 
#> 446:    495 estimated  583.2882    15
#> 447:    496 estimated 1387.7482    17
#> 448:    497 estimated 1394.2778    13
#> 449:    498 estimated  617.7352     4
#> 450:    500 estimated  578.3539    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6493    48
#>   2:      2 estimated 1089.6039    51
#>   3:      3 estimated  337.8022    37
#>   4:      4 estimated  318.5078    69
#>   5:      5 estimated  318.7115    32
#>  ---                                 
#> 446:    495 estimated  583.2882    15
#> 447:    496 estimated 1387.7482    17
#> 448:    497 estimated 1394.2778    13
#> 449:    498 estimated  617.7352     4
#> 450:    500 estimated  578.3539    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3488.541
#>  2:    51 3597.158
#>  3:    37 3596.175
#>  4:    69 3497.072
#>  5:    32 3597.707
#>  6:    49 3487.412
#>  7:    53 3596.486
#>  8:    70 3494.936
#>  9:    33 3596.331
#> 10:    52 3599.823
#> 11:    54 3588.117
#> 12:    71 3492.666
#> 13:    67 3502.657
#> 14:    55 3580.973
#> 15:    72 3489.952
#> 16:    68 3500.954
#> 17:    46 3522.439
#> 18:    50 3599.454
#> 19:    38 3599.350
#> 20:    65 3513.755
#> 21:    62 3521.632
#> 22:    43 3564.270
#> 23:    66 3511.076
#> 24:    63 3517.764
#> 25:    42 3573.556
#> 26:    60 3535.910
#> 27:    47 3496.164
#> 28:    39 3598.470
#> 29:    57 3562.448
#> 30:    56 3568.225
#> 31:    41 3577.856
#> 32:    59 3544.709
#> 33:    35 3599.981
#> 34:    40 3580.773
#> 35:    36 3599.923
#> 36:    58 3548.699
#> 37:    44 3526.450
#> 38:    34 3599.077
#> 39:    45 3525.650
#> 40:    64 3515.202
#> 41:    61 3526.029
#> 42:    27 3599.470
#> 43:    26 3591.272
#> 44:    25 3595.378
#> 45:    28 3585.753
#> 46:    24 3597.849
#> 47:    29 3567.795
#> 48:    75 3599.975
#> 49:    20 3519.354
#> 50:    74 3475.550
#> 51:     9 3586.196
#> 52:    31 3599.431
#> 53:     5 3599.275
#> 54:     8 3597.644
#> 55:    12 3561.782
#> 56:     6 3598.110
#> 57:    11 3574.948
#> 58:     7 3599.680
#> 59:    82 3472.968
#> 60:    81 3481.057
#> 61:     4 3599.797
#> 62:    80 3484.042
#> 63:    73 3490.795
#> 64:    78 3510.310
#> 65:     3 3598.637
#> 66:     2 3599.489
#> 67:    85 3589.337
#> 68:    91 2169.985
#> 69:    83 3599.626
#> 70:    76 3575.613
#> 71:    90 3537.180
#> 72:    89 3556.061
#> 73:    77 3524.527
#> 74:    88 3564.802
#> 75:    84 3597.021
#> 76:    79 3495.003
#> 77:    86 3584.144
#> 78:    87 3575.594
#> 79:     1 3599.758
#> 80:    10 3582.260
#> 81:    22 3599.227
#> 82:    18 3576.431
#> 83:    14 3598.242
#> 84:    23 3593.842
#> 85:    19 3572.000
#> 86:    17 3584.408
#> 87:    21 3597.815
#> 88:    13 3598.902
#> 89:    30 3565.138
#> 90:    16 3597.168
#> 91:    15 3599.517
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
#>   1:      1 estimated 1105.6493     9
#>   2:      2 estimated 1089.6039     2
#>   3:      3 estimated  337.8022     5
#>   4:      4 estimated  318.5078     7
#>   5:      5 estimated  318.7115     8
#>  ---                                 
#> 446:    495 estimated  583.2882     9
#> 447:    496 estimated 1387.7482     9
#> 448:    497 estimated 1394.2778     4
#> 449:    498 estimated  617.7352    10
#> 450:    500 estimated  578.3539     8
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     9 32229.41
#>  2:     2 32308.74
#>  3:     5 32229.81
#>  4:     7 32306.96
#>  5:     8 32235.63
#>  6:     1 32227.93
#>  7:     3 32307.83
#>  8:    10 32227.89
#>  9:     4 32290.71
#> 10:     6 32291.06
```

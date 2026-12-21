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
#> 499:    499    499 1797885024 1797885024 1797885524   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobcefa22287b17c230fcc8e45ae9e91752     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0356 secs
#>  2:     42    iris      nrow     9      b 1100.0357 secs
#>  3:     47    iris      nrow    10      b 1100.0362 secs
#>  4:     66    iris      nrow    14      a 1100.0384 secs
#>  5:     73    iris      nrow    15      c  100.0364 secs
#>  6:     75    iris      nrow    15      e  100.0357 secs
#>  7:     86    iris      nrow    18      a 1100.0351 secs
#>  8:    100    iris      nrow    20      e  100.0371 secs
#>  9:    101    iris      nrow    21      a 1100.0363 secs
#> 10:    103    iris      nrow    21      c  100.0376 secs
#> 11:    123    iris      nrow    25      c  100.0354 secs
#> 12:    125    iris      nrow    25      e  100.0356 secs
#> 13:    161    iris      nrow    33      a 1100.0356 secs
#> 14:    165    iris      nrow    33      e  100.0376 secs
#> 15:    169    iris      nrow    34      d  100.0361 secs
#> 16:    183    iris      nrow    37      c  100.0371 secs
#> 17:    184    iris      nrow    37      d  100.0353 secs
#> 18:    203    iris      nrow    41      c  100.0346 secs
#> 19:    207    iris      nrow    42      b 1100.0350 secs
#> 20:    209    iris      nrow    42      d  100.0417 secs
#> 21:    220    iris      nrow    44      e  100.0366 secs
#> 22:    227    iris      nrow    46      b 1100.0375 secs
#> 23:    229    iris      nrow    46      d  100.0352 secs
#> 24:    231    iris      nrow    47      a 1100.0353 secs
#> 25:    244    iris      nrow    49      d  100.0349 secs
#> 26:    260    iris      ncol     2      e  500.0428 secs
#> 27:    276    iris      ncol     6      a 1500.0354 secs
#> 28:    278    iris      ncol     6      c  500.0364 secs
#> 29:    279    iris      ncol     6      d  500.0349 secs
#> 30:    296    iris      ncol    10      a 1500.0353 secs
#> 31:    320    iris      ncol    14      e  500.0350 secs
#> 32:    340    iris      ncol    18      e  500.0363 secs
#> 33:    347    iris      ncol    20      b 1500.0373 secs
#> 34:    363    iris      ncol    23      c  500.0355 secs
#> 35:    369    iris      ncol    24      d  500.0347 secs
#> 36:    373    iris      ncol    25      c  500.0356 secs
#> 37:    387    iris      ncol    28      b 1500.0411 secs
#> 38:    410    iris      ncol    32      e  500.0366 secs
#> 39:    421    iris      ncol    35      a 1500.0366 secs
#> 40:    436    iris      ncol    38      a 1500.0353 secs
#> 41:    444    iris      ncol    39      d  500.0353 secs
#> 42:    448    iris      ncol    40      c  500.0427 secs
#> 43:    456    iris      ncol    42      a 1500.0376 secs
#> 44:    459    iris      ncol    42      d  500.0492 secs
#> 45:    467    iris      ncol    44      b 1500.0374 secs
#> 46:    468    iris      ncol    44      c  500.0349 secs
#> 47:    475    iris      ncol    45      e  500.0397 secs
#> 48:    482    iris      ncol    47      b 1500.0360 secs
#> 49:    492    iris      ncol    49      b 1500.0362 secs
#> 50:    499    iris      ncol    50      d  500.0354 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 38m 45.7s
#>   Total    : 4d 03h 22m 7.5s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.8901
#>   2:      2    iris      nrow     1      b estimated 1089.8443
#>   3:      3    iris      nrow     1      c estimated  338.6433
#>   4:      4    iris      nrow     1      d estimated  317.7091
#>   5:      5    iris      nrow     1      e estimated  318.5532
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1382.0753
#> 497:    497    iris      ncol    50      b estimated 1388.5654
#> 498:    498    iris      ncol    50      c estimated  617.8201
#> 499:    499    iris      ncol    50      d  observed  500.0354
#> 500:    500    iris      ncol    50      e estimated  578.0126
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 38m 45.7s
#>   Parallel : 0d 08h 58m 33.2s
#>   Total    : 4d 03h 22m 7.5s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.4528
#>   2:    461 estimated 1420.0595
#>   3:    462 estimated 1416.2334
#>   4:    472 estimated 1416.0267
#>   5:    457 estimated 1415.4334
#>  ---                           
#> 446:    185 estimated  133.4635
#> 447:    204 estimated  132.3579
#> 448:    189 estimated  132.2413
#> 449:    174 estimated  131.6239
#> 450:    179 estimated  130.4772
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.8901    47
#>   2:      2 estimated 1089.8443    51
#>   3:      3 estimated  338.6433    54
#>   4:      4 estimated  317.7091    70
#>   5:      5 estimated  318.5532    33
#>  ---                                 
#> 446:    495 estimated  584.9472    15
#> 447:    496 estimated 1382.0753    21
#> 448:    497 estimated 1388.5654    17
#> 449:    498 estimated  617.8201     4
#> 450:    500 estimated  578.0126    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.8901    47
#>   2:      2 estimated 1089.8443    51
#>   3:      3 estimated  338.6433    54
#>   4:      4 estimated  317.7091    70
#>   5:      5 estimated  318.5532    33
#>  ---                                 
#> 446:    495 estimated  584.9472    15
#> 447:    496 estimated 1382.0753    21
#> 448:    497 estimated 1388.5654    17
#> 449:    498 estimated  617.8201     4
#> 450:    500 estimated  578.0126    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3491.275
#>  2:    51 3594.478
#>  3:    54 3591.195
#>  4:    70 3493.706
#>  5:    33 3599.959
#>  6:    48 3487.336
#>  7:    52 3597.146
#>  8:    55 3585.210
#>  9:    71 3491.612
#> 10:    34 3593.237
#> 11:    56 3573.712
#> 12:    72 3489.506
#> 13:    57 3567.509
#> 14:    73 3484.268
#> 15:    69 3497.246
#> 16:    46 3517.022
#> 17:    50 3599.964
#> 18:    38 3595.720
#> 19:    65 3514.835
#> 20:    35 3593.984
#> 21:    43 3568.315
#> 22:    66 3513.470
#> 23:    42 3578.115
#> 24:    63 3525.401
#> 25:    62 3529.174
#> 26:    53 3593.810
#> 27:    39 3599.056
#> 28:    59 3543.069
#> 29:    58 3551.299
#> 30:    49 3484.998
#> 31:    41 3585.636
#> 32:    61 3531.131
#> 33:    36 3599.803
#> 34:    40 3596.186
#> 35:    37 3599.207
#> 36:    60 3538.863
#> 37:    44 3539.694
#> 38:    64 3516.534
#> 39:    45 3538.894
#> 40:    68 3507.908
#> 41:    67 3510.507
#> 42:    28 3594.086
#> 43:    25 3590.250
#> 44:    24 3598.664
#> 45:    27 3596.971
#> 46:    29 3568.754
#> 47:    26 3588.260
#> 48:    75 3599.291
#> 49:    20 3521.807
#> 50:    74 3479.423
#> 51:     9 3590.226
#> 52:    31 3599.983
#> 53:    11 3569.583
#> 54:     8 3593.086
#> 55:    12 3564.814
#> 56:     5 3593.893
#> 57:    10 3580.902
#> 58:     6 3598.475
#> 59:    32 3599.849
#> 60:    84 3596.415
#> 61:    83 3599.984
#> 62:     4 3599.032
#> 63:     3 3599.836
#> 64:    82 3599.996
#> 65:    80 3486.462
#> 66:    81 3478.001
#> 67:    77 3525.083
#> 68:    87 3570.739
#> 69:    91 2166.692
#> 70:    78 3510.112
#> 71:    90 3529.649
#> 72:    88 3561.011
#> 73:    89 3550.932
#> 74:    76 3592.780
#> 75:    85 3588.799
#> 76:    79 3498.623
#> 77:    86 3579.813
#> 78:     2 3599.967
#> 79:     7 3595.910
#> 80:    30 3562.734
#> 81:    18 3577.940
#> 82:    14 3597.258
#> 83:    22 3598.185
#> 84:    19 3571.075
#> 85:    17 3583.947
#> 86:    21 3599.785
#> 87:    13 3598.417
#> 88:    23 3599.276
#> 89:    15 3599.369
#> 90:    16 3597.255
#> 91:     1 3472.291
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
#>   1:      1 estimated 1105.8901     6
#>   2:      2 estimated 1089.8443     7
#>   3:      3 estimated  338.6433     6
#>   4:      4 estimated  317.7091    10
#>   5:      5 estimated  318.5532     8
#>  ---                                 
#> 446:    495 estimated  584.9472     3
#> 447:    496 estimated 1382.0753     3
#> 448:    497 estimated 1388.5654     2
#> 449:    498 estimated  617.8201     6
#> 450:    500 estimated  578.0126     3
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     6 32238.78
#>  2:     7 32313.15
#>  3:    10 32297.46
#>  4:     8 32242.11
#>  5:     4 32311.66
#>  6:     9 32237.17
#>  7:     3 32237.19
#>  8:     1 32296.56
#>  9:     2 32238.95
#> 10:     5 32312.64
```

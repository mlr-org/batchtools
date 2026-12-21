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
#> 499:    499    499 1797885227 1797885227 1797885727   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job2ea3a018d716ae1cbf0ad58763c53456     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0366 secs
#>  2:     42    iris      nrow     9      b 1100.0359 secs
#>  3:     47    iris      nrow    10      b 1100.0364 secs
#>  4:     66    iris      nrow    14      a 1100.0370 secs
#>  5:     73    iris      nrow    15      c  100.0365 secs
#>  6:     75    iris      nrow    15      e  100.0358 secs
#>  7:     86    iris      nrow    18      a 1100.0355 secs
#>  8:    100    iris      nrow    20      e  100.0373 secs
#>  9:    101    iris      nrow    21      a 1100.0362 secs
#> 10:    103    iris      nrow    21      c  100.0369 secs
#> 11:    123    iris      nrow    25      c  100.0355 secs
#> 12:    125    iris      nrow    25      e  100.0354 secs
#> 13:    161    iris      nrow    33      a 1100.0356 secs
#> 14:    165    iris      nrow    33      e  100.0367 secs
#> 15:    169    iris      nrow    34      d  100.0361 secs
#> 16:    183    iris      nrow    37      c  100.0369 secs
#> 17:    184    iris      nrow    37      d  100.0354 secs
#> 18:    203    iris      nrow    41      c  100.0353 secs
#> 19:    207    iris      nrow    42      b 1100.0353 secs
#> 20:    209    iris      nrow    42      d  100.0401 secs
#> 21:    220    iris      nrow    44      e  100.0362 secs
#> 22:    227    iris      nrow    46      b 1100.0368 secs
#> 23:    229    iris      nrow    46      d  100.0353 secs
#> 24:    231    iris      nrow    47      a 1100.0352 secs
#> 25:    244    iris      nrow    49      d  100.0354 secs
#> 26:    260    iris      ncol     2      e  500.0412 secs
#> 27:    276    iris      ncol     6      a 1500.0363 secs
#> 28:    278    iris      ncol     6      c  500.0369 secs
#> 29:    279    iris      ncol     6      d  500.0357 secs
#> 30:    296    iris      ncol    10      a 1500.0355 secs
#> 31:    320    iris      ncol    14      e  500.0353 secs
#> 32:    340    iris      ncol    18      e  500.0364 secs
#> 33:    347    iris      ncol    20      b 1500.0389 secs
#> 34:    363    iris      ncol    23      c  500.0358 secs
#> 35:    369    iris      ncol    24      d  500.0355 secs
#> 36:    373    iris      ncol    25      c  500.0354 secs
#> 37:    387    iris      ncol    28      b 1500.0401 secs
#> 38:    410    iris      ncol    32      e  500.0364 secs
#> 39:    421    iris      ncol    35      a 1500.0365 secs
#> 40:    436    iris      ncol    38      a 1500.0356 secs
#> 41:    444    iris      ncol    39      d  500.0357 secs
#> 42:    448    iris      ncol    40      c  500.0397 secs
#> 43:    456    iris      ncol    42      a 1500.0360 secs
#> 44:    459    iris      ncol    42      d  500.0367 secs
#> 45:    467    iris      ncol    44      b 1500.0355 secs
#> 46:    468    iris      ncol    44      c  500.0354 secs
#> 47:    475    iris      ncol    45      e  500.0402 secs
#> 48:    482    iris      ncol    47      b 1500.0370 secs
#> 49:    492    iris      ncol    49      b 1500.0368 secs
#> 50:    499    iris      ncol    50      d  500.0355 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 39m 29.1s
#>   Total    : 4d 03h 22m 50.9s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.8901
#>   2:      2    iris      nrow     1      b estimated 1089.8445
#>   3:      3    iris      nrow     1      c estimated  338.7632
#>   4:      4    iris      nrow     1      d estimated  319.6024
#>   5:      5    iris      nrow     1      e estimated  319.0864
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1381.9552
#> 497:    497    iris      ncol    50      b estimated 1388.6454
#> 498:    498    iris      ncol    50      c estimated  617.8191
#> 499:    499    iris      ncol    50      d  observed  500.0355
#> 500:    500    iris      ncol    50      e estimated  578.0116
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.8s
#>   Remaining: 3d 17h 39m 29.1s
#>   Parallel : 0d 08h 58m 38.6s
#>   Total    : 4d 03h 22m 50.9s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.0523
#>   2:    461 estimated 1419.6590
#>   3:    472 estimated 1416.6263
#>   4:    462 estimated 1416.0330
#>   5:    457 estimated 1415.2330
#>  ---                           
#> 446:    185 estimated  133.4633
#> 447:    189 estimated  132.8011
#> 448:    204 estimated  132.0111
#> 449:    174 estimated  131.3837
#> 450:    179 estimated  130.2370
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
#>   2:      2 estimated 1089.8445    51
#>   3:      3 estimated  338.7632    37
#>   4:      4 estimated  319.6024    33
#>   5:      5 estimated  319.0864    70
#>  ---                                 
#> 446:    495 estimated  584.9462    15
#> 447:    496 estimated 1381.9552    21
#> 448:    497 estimated 1388.6454    16
#> 449:    498 estimated  617.8191     4
#> 450:    500 estimated  578.0116    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.8901    47
#>   2:      2 estimated 1089.8445    51
#>   3:      3 estimated  338.7632    37
#>   4:      4 estimated  319.6024    33
#>   5:      5 estimated  319.0864    70
#>  ---                                 
#> 446:    495 estimated  584.9462    15
#> 447:    496 estimated 1381.9552    21
#> 448:    497 estimated 1388.6454    16
#> 449:    498 estimated  617.8191     4
#> 450:    500 estimated  578.0116    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3493.168
#>  2:    51 3594.887
#>  3:    37 3598.414
#>  4:    33 3596.862
#>  5:    70 3494.283
#>  6:    48 3489.229
#>  7:    52 3598.196
#>  8:    54 3591.195
#>  9:    71 3492.534
#> 10:    55 3582.809
#> 11:    68 3500.581
#> 12:    72 3490.338
#> 13:    56 3571.632
#> 14:    69 3498.232
#> 15:    73 3485.045
#> 16:    46 3517.555
#> 17:    50 3599.978
#> 18:    38 3598.965
#> 19:    64 3516.898
#> 20:    39 3596.965
#> 21:    53 3594.396
#> 22:    65 3515.577
#> 23:    43 3580.102
#> 24:    60 3537.849
#> 25:    62 3527.578
#> 26:    40 3599.779
#> 27:    57 3564.191
#> 28:    58 3549.312
#> 29:    49 3485.797
#> 30:    42 3583.866
#> 31:    36 3599.910
#> 32:    63 3525.921
#> 33:    41 3586.712
#> 34:    59 3542.082
#> 35:    61 3530.223
#> 36:    44 3547.307
#> 37:    35 3593.723
#> 38:    34 3599.907
#> 39:    45 3546.507
#> 40:    66 3514.387
#> 41:    67 3510.840
#> 42:    28 3593.144
#> 43:    24 3598.356
#> 44:    25 3589.291
#> 45:    26 3598.417
#> 46:    23 3599.014
#> 47:    27 3583.310
#> 48:    75 3599.391
#> 49:    20 3522.305
#> 50:    74 3478.927
#> 51:     9 3591.277
#> 52:    31 3599.753
#> 53:    12 3565.131
#> 54:     8 3593.626
#> 55:    11 3568.464
#> 56:     5 3594.813
#> 57:    10 3579.551
#> 58:     6 3598.581
#> 59:    32 3599.682
#> 60:    81 3479.457
#> 61:    84 3598.585
#> 62:    76 3596.302
#> 63:    83 3599.968
#> 64:    80 3488.742
#> 65:    87 3572.360
#> 66:    88 3561.218
#> 67:    91 2303.221
#> 68:    82 3471.428
#> 69:    78 3512.134
#> 70:    90 3535.473
#> 71:    77 3527.161
#> 72:    89 3552.103
#> 73:    86 3581.697
#> 74:    85 3587.146
#> 75:    79 3501.779
#> 76:     3 3599.975
#> 77:     2 3599.891
#> 78:     4 3599.166
#> 79:     7 3596.302
#> 80:    22 3599.074
#> 81:    18 3575.088
#> 82:    14 3596.178
#> 83:    30 3556.593
#> 84:    19 3569.884
#> 85:    13 3599.695
#> 86:    21 3598.217
#> 87:    17 3580.983
#> 88:    29 3567.047
#> 89:    16 3596.063
#> 90:    15 3597.907
#> 91:     1 3471.489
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
#>   1:      1 estimated 1105.8901     2
#>   2:      2 estimated 1089.8445     4
#>   3:      3 estimated  338.7632     4
#>   4:      4 estimated  319.6024     9
#>   5:      5 estimated  319.0864     1
#>  ---                                 
#> 446:    495 estimated  584.9462     4
#> 447:    496 estimated 1381.9552     5
#> 448:    497 estimated 1388.6454     3
#> 449:    498 estimated  617.8191    10
#> 450:    500 estimated  578.0116     1
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     2 32302.87
#>  2:     4 32241.72
#>  3:     9 32244.72
#>  4:     1 32303.53
#>  5:     7 32318.08
#>  6:     5 32240.60
#>  7:     3 32241.11
#>  8:    10 32240.77
#>  9:     6 32317.10
#> 10:     8 32318.60
```

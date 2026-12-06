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
#> 499:    499    499 1796518502 1796518502 1796519002   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job7d420a5932ced2bbe9dd0b0147941200     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0339 secs
#>  2:     42    iris      nrow     9      b 1100.0343 secs
#>  3:     47    iris      nrow    10      b 1100.0342 secs
#>  4:     66    iris      nrow    14      a 1100.0337 secs
#>  5:     73    iris      nrow    15      c  100.0336 secs
#>  6:     75    iris      nrow    15      e  100.0375 secs
#>  7:     86    iris      nrow    18      a 1100.0338 secs
#>  8:    100    iris      nrow    20      e  100.0341 secs
#>  9:    101    iris      nrow    21      a 1100.0339 secs
#> 10:    103    iris      nrow    21      c  100.0336 secs
#> 11:    123    iris      nrow    25      c  100.0338 secs
#> 12:    125    iris      nrow    25      e  100.0395 secs
#> 13:    161    iris      nrow    33      a 1100.0346 secs
#> 14:    165    iris      nrow    33      e  100.0343 secs
#> 15:    169    iris      nrow    34      d  100.0342 secs
#> 16:    183    iris      nrow    37      c  100.0347 secs
#> 17:    184    iris      nrow    37      d  100.0338 secs
#> 18:    203    iris      nrow    41      c  100.0342 secs
#> 19:    207    iris      nrow    42      b 1100.0346 secs
#> 20:    209    iris      nrow    42      d  100.0352 secs
#> 21:    220    iris      nrow    44      e  100.0339 secs
#> 22:    227    iris      nrow    46      b 1100.0341 secs
#> 23:    229    iris      nrow    46      d  100.0342 secs
#> 24:    231    iris      nrow    47      a 1100.0354 secs
#> 25:    244    iris      nrow    49      d  100.0342 secs
#> 26:    260    iris      ncol     2      e  500.0338 secs
#> 27:    276    iris      ncol     6      a 1500.0347 secs
#> 28:    278    iris      ncol     6      c  500.0379 secs
#> 29:    279    iris      ncol     6      d  500.0335 secs
#> 30:    296    iris      ncol    10      a 1500.0340 secs
#> 31:    320    iris      ncol    14      e  500.0338 secs
#> 32:    340    iris      ncol    18      e  500.0334 secs
#> 33:    347    iris      ncol    20      b 1500.0334 secs
#> 34:    363    iris      ncol    23      c  500.0337 secs
#> 35:    369    iris      ncol    24      d  500.0337 secs
#> 36:    373    iris      ncol    25      c  500.0337 secs
#> 37:    387    iris      ncol    28      b 1500.0335 secs
#> 38:    410    iris      ncol    32      e  500.0332 secs
#> 39:    421    iris      ncol    35      a 1500.0336 secs
#> 40:    436    iris      ncol    38      a 1500.0336 secs
#> 41:    444    iris      ncol    39      d  500.0341 secs
#> 42:    448    iris      ncol    40      c  500.0333 secs
#> 43:    456    iris      ncol    42      a 1500.0346 secs
#> 44:    459    iris      ncol    42      d  500.0343 secs
#> 45:    467    iris      ncol    44      b 1500.0341 secs
#> 46:    468    iris      ncol    44      c  500.0334 secs
#> 47:    475    iris      ncol    45      e  500.0336 secs
#> 48:    482    iris      ncol    47      b 1500.0335 secs
#> 49:    492    iris      ncol    49      b 1500.0342 secs
#> 50:    499    iris      ncol    50      d  500.0337 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 35m 41.9s
#>   Total    : 4d 03h 19m 3.6s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1107.6479
#>   2:      2    iris      nrow     1      b estimated 1091.6023
#>   3:      3    iris      nrow     1      c estimated  338.6413
#>   4:      4    iris      nrow     1      d estimated  317.7070
#>   5:      5    iris      nrow     1      e estimated  317.6184
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1383.9479
#> 497:    497    iris      ncol    50      b estimated 1391.1975
#> 498:    498    iris      ncol    50      c estimated  614.8912
#> 499:    499    iris      ncol    50      d  observed  500.0337
#> 500:    500    iris      ncol    50      e estimated  575.4832
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 35m 41.9s
#>   Parallel : 0d 08h 58m 14.8s
#>   Total    : 4d 03h 19m 3.6s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1421.1251
#>   2:    461 estimated 1419.7318
#>   3:    462 estimated 1416.6307
#>   4:    457 estimated 1416.6307
#>   5:    487 estimated 1415.5163
#>  ---                           
#> 446:    164 estimated  134.2118
#> 447:    185 estimated  132.9020
#> 448:    204 estimated  132.3937
#> 449:    174 estimated  131.8618
#> 450:    179 estimated  130.7151
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.6479    47
#>   2:      2 estimated 1091.6023    51
#>   3:      3 estimated  338.6413    37
#>   4:      4 estimated  317.7070    32
#>   5:      5 estimated  317.6184    69
#>  ---                                 
#> 446:    495 estimated  581.6178    18
#> 447:    496 estimated 1383.9479    19
#> 448:    497 estimated 1391.1975    13
#> 449:    498 estimated  614.8912     4
#> 450:    500 estimated  575.4832    26
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.6479    47
#>   2:      2 estimated 1091.6023    51
#>   3:      3 estimated  338.6413    37
#>   4:      4 estimated  317.7070    32
#>   5:      5 estimated  317.6184    69
#>  ---                                 
#> 446:    495 estimated  581.6178    18
#> 447:    496 estimated 1383.9479    19
#> 448:    497 estimated 1391.1975    13
#> 449:    498 estimated  614.8912     4
#> 450:    500 estimated  575.4832    26
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3494.698
#>  2:    51 3593.257
#>  3:    37 3596.300
#>  4:    32 3599.886
#>  5:    69 3491.124
#>  6:    53 3596.163
#>  7:    33 3597.147
#>  8:    70 3488.971
#>  9:    48 3492.125
#> 10:    52 3598.497
#> 11:    54 3586.467
#> 12:    71 3485.918
#> 13:    55 3576.880
#> 14:    68 3492.972
#> 15:    72 3483.125
#> 16:    46 3520.275
#> 17:    50 3599.666
#> 18:    38 3596.409
#> 19:    65 3509.739
#> 20:    43 3570.770
#> 21:    63 3514.381
#> 22:    66 3505.349
#> 23:    42 3580.970
#> 24:    61 3526.083
#> 25:    62 3523.534
#> 26:    40 3597.732
#> 27:    56 3563.998
#> 28:    57 3556.890
#> 29:    49 3486.053
#> 30:    41 3588.374
#> 31:    59 3536.616
#> 32:    60 3531.815
#> 33:    39 3599.459
#> 34:    36 3599.505
#> 35:    58 3544.790
#> 36:    44 3540.713
#> 37:    35 3593.232
#> 38:    34 3599.305
#> 39:    45 3539.913
#> 40:    67 3502.361
#> 41:    64 3511.548
#> 42:    27 3599.906
#> 43:    28 3573.777
#> 44:    25 3593.050
#> 45:    26 3599.852
#> 46:    30 3561.043
#> 47:    24 3598.857
#> 48:    74 3599.493
#> 49:    75 3599.791
#> 50:    20 3520.138
#> 51:     8 3597.867
#> 52:    31 3599.916
#> 53:     6 3593.198
#> 54:     7 3599.745
#> 55:    12 3558.690
#> 56:     5 3596.419
#> 57:    10 3575.000
#> 58:    11 3570.381
#> 59:     4 3597.739
#> 60:    81 3478.443
#> 61:    82 3599.253
#> 62:     2 3599.889
#> 63:    83 3599.750
#> 64:    73 3484.003
#> 65:     3 3599.820
#> 66:    80 3487.837
#> 67:    76 3588.436
#> 68:    86 3580.201
#> 69:    88 3562.484
#> 70:    91 1902.739
#> 71:    79 3496.194
#> 72:    77 3529.068
#> 73:    89 3553.669
#> 74:    85 3588.957
#> 75:    78 3512.380
#> 76:    90 3530.493
#> 77:    87 3572.338
#> 78:    84 3594.255
#> 79:     1 3599.609
#> 80:     9 3589.847
#> 81:    22 3598.097
#> 82:    18 3573.071
#> 83:    15 3587.718
#> 84:    21 3599.877
#> 85:    19 3568.932
#> 86:    16 3584.088
#> 87:    23 3590.326
#> 88:    17 3578.126
#> 89:    29 3566.348
#> 90:    14 3597.962
#> 91:    13 3599.791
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
#>   1:      1 estimated 1107.6479     1
#>   2:      2 estimated 1091.6023     7
#>   3:      3 estimated  338.6413     6
#>   4:      4 estimated  317.7070    10
#>   5:      5 estimated  317.6184     3
#>  ---                                 
#> 446:    495 estimated  581.6178     2
#> 447:    496 estimated 1383.9479     9
#> 448:    497 estimated 1391.1975     7
#> 449:    498 estimated  614.8912     7
#> 450:    500 estimated  575.4832     5
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32293.45
#>  2:     7 32220.15
#>  3:     6 32219.73
#>  4:    10 32222.41
#>  5:     3 32278.16
#>  6:     5 32279.42
#>  7:     4 32294.32
#>  8:     9 32219.85
#>  9:     2 32219.54
#> 10:     8 32294.84
```

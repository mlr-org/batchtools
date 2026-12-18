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
element of the list named “model” contains the fitted random forest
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
#> 499:    499    499 1797633659 1797633659 1797634159   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobf87f09f00040657b7289f876c3e712b3     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0376 secs
#>  2:     42    iris      nrow     9      b 1100.0375 secs
#>  3:     47    iris      nrow    10      b 1100.0383 secs
#>  4:     66    iris      nrow    14      a 1100.0380 secs
#>  5:     73    iris      nrow    15      c  100.0452 secs
#>  6:     75    iris      nrow    15      e  100.0376 secs
#>  7:     86    iris      nrow    18      a 1100.0379 secs
#>  8:    100    iris      nrow    20      e  100.0377 secs
#>  9:    101    iris      nrow    21      a 1100.0380 secs
#> 10:    103    iris      nrow    21      c  100.0376 secs
#> 11:    123    iris      nrow    25      c  100.0376 secs
#> 12:    125    iris      nrow    25      e  100.0376 secs
#> 13:    161    iris      nrow    33      a 1100.0378 secs
#> 14:    165    iris      nrow    33      e  100.0373 secs
#> 15:    169    iris      nrow    34      d  100.0377 secs
#> 16:    183    iris      nrow    37      c  100.0380 secs
#> 17:    184    iris      nrow    37      d  100.0378 secs
#> 18:    203    iris      nrow    41      c  100.0377 secs
#> 19:    207    iris      nrow    42      b 1100.0417 secs
#> 20:    209    iris      nrow    42      d  100.0377 secs
#> 21:    220    iris      nrow    44      e  100.0380 secs
#> 22:    227    iris      nrow    46      b 1100.0377 secs
#> 23:    229    iris      nrow    46      d  100.0381 secs
#> 24:    231    iris      nrow    47      a 1100.0376 secs
#> 25:    244    iris      nrow    49      d  100.0483 secs
#> 26:    260    iris      ncol     2      e  500.0375 secs
#> 27:    276    iris      ncol     6      a 1500.0378 secs
#> 28:    278    iris      ncol     6      c  500.0373 secs
#> 29:    279    iris      ncol     6      d  500.0378 secs
#> 30:    296    iris      ncol    10      a 1500.0375 secs
#> 31:    320    iris      ncol    14      e  500.0422 secs
#> 32:    340    iris      ncol    18      e  500.0372 secs
#> 33:    347    iris      ncol    20      b 1500.0376 secs
#> 34:    363    iris      ncol    23      c  500.0375 secs
#> 35:    369    iris      ncol    24      d  500.0384 secs
#> 36:    373    iris      ncol    25      c  500.0372 secs
#> 37:    387    iris      ncol    28      b 1500.0374 secs
#> 38:    410    iris      ncol    32      e  500.0374 secs
#> 39:    421    iris      ncol    35      a 1500.0373 secs
#> 40:    436    iris      ncol    38      a 1500.0378 secs
#> 41:    444    iris      ncol    39      d  500.0372 secs
#> 42:    448    iris      ncol    40      c  500.0417 secs
#> 43:    456    iris      ncol    42      a 1500.0379 secs
#> 44:    459    iris      ncol    42      d  500.0379 secs
#> 45:    467    iris      ncol    44      b 1500.0377 secs
#> 46:    468    iris      ncol    44      c  500.0374 secs
#> 47:    475    iris      ncol    45      e  500.0375 secs
#> 48:    482    iris      ncol    47      b 1500.0384 secs
#> 49:    492    iris      ncol    49      b 1500.0380 secs
#> 50:    499    iris      ncol    50      d  500.0376 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.9s
#>   Remaining: 3d 17h 37m 1.9s
#>   Total    : 4d 03h 20m 23.8s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1103.8917
#>   2:      2    iris      nrow     1      b estimated 1087.8461
#>   3:      3    iris      nrow     1      c estimated  337.8060
#>   4:      4    iris      nrow     1      d estimated  319.6047
#>   5:      5    iris      nrow     1      e estimated  318.8483
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1388.1518
#> 497:    497    iris      ncol    50      b estimated 1395.2416
#> 498:    498    iris      ncol    50      c estimated  620.3356
#> 499:    499    iris      ncol    50      d  observed  500.0376
#> 500:    500    iris      ncol    50      e estimated  581.0876
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.9s
#>   Remaining: 3d 17h 37m 1.9s
#>   Parallel : 0d 08h 58m 24.9s
#>   Total    : 4d 03h 20m 23.8s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.2122
#>   2:    461 estimated 1420.8189
#>   3:    462 estimated 1416.9181
#>   4:    457 estimated 1416.9180
#>   5:    472 estimated 1415.8714
#>  ---                           
#> 446:    185 estimated  133.2050
#> 447:    204 estimated  132.2597
#> 448:    189 estimated  132.1432
#> 449:    174 estimated  131.1257
#> 450:    179 estimated  129.9791
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.8917    48
#>   2:      2 estimated 1087.8461    52
#>   3:      3 estimated  337.8060    37
#>   4:      4 estimated  319.6047    68
#>   5:      5 estimated  318.8483    72
#>  ---                                 
#> 446:    495 estimated  586.8223    14
#> 447:    496 estimated 1388.1518    16
#> 448:    497 estimated 1395.2416    13
#> 449:    498 estimated  620.3356     4
#> 450:    500 estimated  581.0876    17
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.8917    48
#>   2:      2 estimated 1087.8461    52
#>   3:      3 estimated  337.8060    37
#>   4:      4 estimated  319.6047    68
#>   5:      5 estimated  318.8483    72
#>  ---                                 
#> 446:    495 estimated  586.8223    14
#> 447:    496 estimated 1388.1518    16
#> 448:    497 estimated 1395.2416    13
#> 449:    498 estimated  620.3356     4
#> 450:    500 estimated  581.0876    17
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3484.808
#>  2:    52 3599.802
#>  3:    37 3599.501
#>  4:    68 3499.554
#>  5:    72 3488.573
#>  6:    49 3475.249
#>  7:    53 3598.466
#>  8:    54 3590.727
#>  9:    69 3498.887
#> 10:    73 3483.250
#> 11:    55 3581.950
#> 12:    70 3496.238
#> 13:    74 3475.104
#> 14:    56 3570.567
#> 15:    71 3493.535
#> 16:    75 3599.818
#> 17:    46 3517.322
#> 18:    50 3599.992
#> 19:    38 3596.264
#> 20:    62 3519.289
#> 21:    65 3512.758
#> 22:    43 3567.615
#> 23:    63 3517.624
#> 24:    66 3509.312
#> 25:    42 3577.460
#> 26:    58 3545.280
#> 27:    60 3532.783
#> 28:    47 3494.338
#> 29:    39 3595.362
#> 30:    36 3598.427
#> 31:    41 3583.370
#> 32:    59 3537.715
#> 33:    40 3589.549
#> 34:    35 3599.811
#> 35:    57 3558.957
#> 36:    44 3532.675
#> 37:    34 3599.918
#> 38:    64 3515.545
#> 39:    45 3531.875
#> 40:    61 3522.643
#> 41:    67 3507.086
#> 42:    28 3594.065
#> 43:    24 3599.940
#> 44:    25 3590.444
#> 45:    27 3596.158
#> 46:    23 3599.035
#> 47:    29 3569.877
#> 48:    12 3562.794
#> 49:     8 3595.970
#> 50:    21 3515.346
#> 51:    20 3520.519
#> 52:     7 3596.968
#> 53:     6 3592.317
#> 54:     5 3593.270
#> 55:    10 3578.581
#> 56:    32 3599.970
#> 57:    11 3575.083
#> 58:    33 3599.969
#> 59:    51 3598.755
#> 60:    81 3481.291
#> 61:    83 3599.821
#> 62:    76 3593.964
#> 63:    80 3487.095
#> 64:    82 3471.555
#> 65:    77 3531.106
#> 66:    87 3566.916
#> 67:    88 3558.000
#> 68:    91 2432.661
#> 69:     3 3599.814
#> 70:    78 3508.846
#> 71:    89 3550.424
#> 72:     4 3595.230
#> 73:    84 3594.576
#> 74:    79 3498.093
#> 75:    85 3587.746
#> 76:    86 3579.222
#> 77:    90 3529.683
#> 78:     2 3599.960
#> 79:     9 3590.847
#> 80:    22 3599.875
#> 81:    13 3599.284
#> 82:    14 3596.219
#> 83:    30 3556.674
#> 84:    19 3571.384
#> 85:    17 3585.127
#> 86:    31 3548.282
#> 87:    18 3578.258
#> 88:    26 3588.900
#> 89:    16 3595.413
#> 90:    15 3597.209
#> 91:     1 3470.326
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
#>   1:      1 estimated 1103.8917     1
#>   2:      2 estimated 1087.8461     6
#>   3:      3 estimated  337.8060     4
#>   4:      4 estimated  319.6047    10
#>   5:      5 estimated  318.8483     6
#>  ---                                 
#> 446:    495 estimated  586.8223     8
#> 447:    496 estimated 1388.1518     2
#> 448:    497 estimated 1395.2416     7
#> 449:    498 estimated  620.3356     5
#> 450:    500 estimated  581.0876     5
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32303.04
#>  2:     6 32287.47
#>  3:     4 32224.78
#>  4:    10 32226.26
#>  5:     7 32303.93
#>  6:     9 32225.32
#>  7:     8 32233.50
#>  8:     2 32225.04
#>  9:     5 32304.90
#> 10:     3 32287.62
```

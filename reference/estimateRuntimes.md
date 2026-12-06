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
#> 499:    499    499 1796573174 1796573174 1796573674   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job313a5bf54b14412bdbd4d6ce2d8a2260     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0322 secs
#>  2:     42    iris      nrow     9      b 1100.0331 secs
#>  3:     47    iris      nrow    10      b 1100.0313 secs
#>  4:     66    iris      nrow    14      a 1100.0351 secs
#>  5:     73    iris      nrow    15      c  100.0315 secs
#>  6:     75    iris      nrow    15      e  100.0342 secs
#>  7:     86    iris      nrow    18      a 1100.0314 secs
#>  8:    100    iris      nrow    20      e  100.0355 secs
#>  9:    101    iris      nrow    21      a 1100.0310 secs
#> 10:    103    iris      nrow    21      c  100.0312 secs
#> 11:    123    iris      nrow    25      c  100.0343 secs
#> 12:    125    iris      nrow    25      e  100.0314 secs
#> 13:    161    iris      nrow    33      a 1100.0340 secs
#> 14:    165    iris      nrow    33      e  100.0356 secs
#> 15:    169    iris      nrow    34      d  100.0321 secs
#> 16:    183    iris      nrow    37      c  100.0311 secs
#> 17:    184    iris      nrow    37      d  100.0315 secs
#> 18:    203    iris      nrow    41      c  100.0327 secs
#> 19:    207    iris      nrow    42      b 1100.0315 secs
#> 20:    209    iris      nrow    42      d  100.0353 secs
#> 21:    220    iris      nrow    44      e  100.0313 secs
#> 22:    227    iris      nrow    46      b 1100.0336 secs
#> 23:    229    iris      nrow    46      d  100.0314 secs
#> 24:    231    iris      nrow    47      a 1100.0314 secs
#> 25:    244    iris      nrow    49      d  100.0316 secs
#> 26:    260    iris      ncol     2      e  500.0356 secs
#> 27:    276    iris      ncol     6      a 1500.0334 secs
#> 28:    278    iris      ncol     6      c  500.0314 secs
#> 29:    279    iris      ncol     6      d  500.0323 secs
#> 30:    296    iris      ncol    10      a 1500.0314 secs
#> 31:    320    iris      ncol    14      e  500.0311 secs
#> 32:    340    iris      ncol    18      e  500.0347 secs
#> 33:    347    iris      ncol    20      b 1500.0310 secs
#> 34:    363    iris      ncol    23      c  500.0313 secs
#> 35:    369    iris      ncol    24      d  500.0312 secs
#> 36:    373    iris      ncol    25      c  500.0316 secs
#> 37:    387    iris      ncol    28      b 1500.0314 secs
#> 38:    410    iris      ncol    32      e  500.0310 secs
#> 39:    421    iris      ncol    35      a 1500.0313 secs
#> 40:    436    iris      ncol    38      a 1500.0319 secs
#> 41:    444    iris      ncol    39      d  500.0315 secs
#> 42:    448    iris      ncol    40      c  500.0312 secs
#> 43:    456    iris      ncol    42      a 1500.0352 secs
#> 44:    459    iris      ncol    42      d  500.0313 secs
#> 45:    467    iris      ncol    44      b 1500.0313 secs
#> 46:    468    iris      ncol    44      c  500.0330 secs
#> 47:    475    iris      ncol    45      e  500.0314 secs
#> 48:    482    iris      ncol    47      b 1500.0358 secs
#> 49:    492    iris      ncol    49      b 1500.0315 secs
#> 50:    499    iris      ncol    50      d  500.0316 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.6s
#>   Remaining: 3d 17h 38m 7.2s
#>   Total    : 4d 03h 21m 28.8s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1106.6866
#>   2:      2    iris      nrow     1      b estimated 1090.6407
#>   3:      3    iris      nrow     1      c estimated  337.9593
#>   4:      4    iris      nrow     1      d estimated  319.5986
#>   5:      5    iris      nrow     1      e estimated  318.2830
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1381.8718
#> 497:    497    iris      ncol    50      b estimated 1389.3214
#> 498:    498    iris      ncol    50      c estimated  617.2143
#> 499:    499    iris      ncol    50      d  observed  500.0316
#> 500:    500    iris      ncol    50      e estimated  577.9398
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.6s
#>   Remaining: 3d 17h 38m 7.2s
#>   Parallel : 0d 08h 58m 30.6s
#>   Total    : 4d 03h 21m 28.8s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.0489
#>   2:    461 estimated 1419.6556
#>   3:    472 estimated 1417.1820
#>   4:    462 estimated 1416.6686
#>   5:    487 estimated 1416.4403
#>  ---                           
#> 446:    185 estimated  133.0332
#> 447:    204 estimated  132.6872
#> 448:    189 estimated  132.2372
#> 449:    174 estimated  131.6199
#> 450:    179 estimated  130.4731
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.6866    47
#>   2:      2 estimated 1090.6407    51
#>   3:      3 estimated  337.9593    54
#>   4:      4 estimated  319.5986    33
#>   5:      5 estimated  318.2830    70
#>  ---                                 
#> 446:    495 estimated  585.6745    14
#> 447:    496 estimated 1381.8718    21
#> 448:    497 estimated 1389.3214    16
#> 449:    498 estimated  617.2143     4
#> 450:    500 estimated  577.9398    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.6866    47
#>   2:      2 estimated 1090.6407    51
#>   3:      3 estimated  337.9593    54
#>   4:      4 estimated  319.5986    33
#>   5:      5 estimated  318.2830    70
#>  ---                                 
#> 446:    495 estimated  585.6745    14
#> 447:    496 estimated 1381.8718    21
#> 448:    497 estimated 1389.3214    16
#> 449:    498 estimated  617.2143     4
#> 450:    500 estimated  577.9398    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3493.223
#>  2:    51 3596.157
#>  3:    54 3588.380
#>  4:    33 3596.216
#>  5:    70 3490.429
#>  6:    48 3490.655
#>  7:    55 3583.907
#>  8:    71 3487.638
#>  9:    52 3599.880
#> 10:    56 3572.201
#> 11:    68 3495.305
#> 12:    72 3483.847
#> 13:    57 3565.153
#> 14:    69 3493.174
#> 15:    73 3478.210
#> 16:    46 3519.016
#> 17:    50 3599.953
#> 18:    38 3596.556
#> 19:    62 3521.714
#> 20:    65 3511.856
#> 21:    43 3570.341
#> 22:    63 3519.039
#> 23:    66 3507.811
#> 24:    39 3598.714
#> 25:    35 3599.829
#> 26:    61 3531.344
#> 27:    53 3599.503
#> 28:    40 3596.912
#> 29:    37 3599.245
#> 30:    59 3546.391
#> 31:    49 3483.916
#> 32:    42 3581.638
#> 33:    36 3599.808
#> 34:    41 3584.869
#> 35:    58 3554.511
#> 36:    60 3533.988
#> 37:    44 3541.802
#> 38:    64 3514.763
#> 39:    45 3541.002
#> 40:    34 3599.959
#> 41:    67 3503.898
#> 42:    27 3598.202
#> 43:    24 3599.162
#> 44:    25 3589.528
#> 45:    26 3599.551
#> 46:    29 3566.746
#> 47:    23 3599.830
#> 48:    74 3472.974
#> 49:    75 3599.841
#> 50:    12 3566.793
#> 51:     8 3596.130
#> 52:    20 3521.556
#> 53:    21 3516.078
#> 54:     7 3599.393
#> 55:     5 3595.036
#> 56:    11 3568.663
#> 57:     6 3598.992
#> 58:    32 3599.866
#> 59:    10 3581.369
#> 60:    80 3487.275
#> 61:    83 3599.265
#> 62:     4 3599.201
#> 63:    79 3500.911
#> 64:    81 3479.079
#> 65:    77 3524.907
#> 66:    85 3586.609
#> 67:    88 3563.372
#> 68:    91 2430.451
#> 69:    82 3469.736
#> 70:    78 3509.076
#> 71:    89 3554.554
#> 72:    90 3534.027
#> 73:    76 3589.853
#> 74:    87 3571.904
#> 75:    84 3594.260
#> 76:     3 3599.892
#> 77:    86 3579.353
#> 78:     2 3599.735
#> 79:     9 3592.704
#> 80:    22 3598.962
#> 81:    18 3575.479
#> 82:    14 3595.556
#> 83:    30 3557.972
#> 84:    19 3571.535
#> 85:    15 3592.965
#> 86:    31 3549.088
#> 87:    13 3599.022
#> 88:    28 3574.714
#> 89:    17 3592.411
#> 90:    16 3599.380
#> 91:     1 3471.478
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
#>   1:      1 estimated 1106.6866     9
#>   2:      2 estimated 1090.6407     3
#>   3:      3 estimated  337.9593     8
#>   4:      4 estimated  319.5986     9
#>   5:      5 estimated  318.2830     7
#>  ---                                 
#> 446:    495 estimated  585.6745     4
#> 447:    496 estimated 1381.8718     1
#> 448:    497 estimated 1389.3214     6
#> 449:    498 estimated  617.2143     2
#> 450:    500 estimated  577.9398     1
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     9 32236.68
#>  2:     3 32231.41
#>  3:     8 32232.25
#>  4:     7 32295.53
#>  5:    10 32232.57
#>  6:     4 32295.64
#>  7:     1 32310.61
#>  8:     6 32309.94
#>  9:     5 32310.22
#> 10:     2 32232.34
```

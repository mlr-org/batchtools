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
#> 499:    499    499 1796749699 1796749699 1796750199   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job2a4d867919abf11691368a2aa77c8ee8     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0270 secs
#>  2:     42    iris      nrow     9      b 1100.0277 secs
#>  3:     47    iris      nrow    10      b 1100.0274 secs
#>  4:     66    iris      nrow    14      a 1100.0276 secs
#>  5:     73    iris      nrow    15      c  100.0273 secs
#>  6:     75    iris      nrow    15      e  100.0276 secs
#>  7:     86    iris      nrow    18      a 1100.0265 secs
#>  8:    100    iris      nrow    20      e  100.0264 secs
#>  9:    101    iris      nrow    21      a 1100.0270 secs
#> 10:    103    iris      nrow    21      c  100.0298 secs
#> 11:    123    iris      nrow    25      c  100.0276 secs
#> 12:    125    iris      nrow    25      e  100.0278 secs
#> 13:    161    iris      nrow    33      a 1100.0270 secs
#> 14:    165    iris      nrow    33      e  100.0312 secs
#> 15:    169    iris      nrow    34      d  100.0276 secs
#> 16:    183    iris      nrow    37      c  100.0285 secs
#> 17:    184    iris      nrow    37      d  100.0272 secs
#> 18:    203    iris      nrow    41      c  100.0272 secs
#> 19:    207    iris      nrow    42      b 1100.0266 secs
#> 20:    209    iris      nrow    42      d  100.0321 secs
#> 21:    220    iris      nrow    44      e  100.0276 secs
#> 22:    227    iris      nrow    46      b 1100.0280 secs
#> 23:    229    iris      nrow    46      d  100.0274 secs
#> 24:    231    iris      nrow    47      a 1100.0266 secs
#> 25:    244    iris      nrow    49      d  100.0265 secs
#> 26:    260    iris      ncol     2      e  500.0266 secs
#> 27:    276    iris      ncol     6      a 1500.0274 secs
#> 28:    278    iris      ncol     6      c  500.0270 secs
#> 29:    279    iris      ncol     6      d  500.0269 secs
#> 30:    296    iris      ncol    10      a 1500.0262 secs
#> 31:    320    iris      ncol    14      e  500.0274 secs
#> 32:    340    iris      ncol    18      e  500.0276 secs
#> 33:    347    iris      ncol    20      b 1500.0278 secs
#> 34:    363    iris      ncol    23      c  500.0273 secs
#> 35:    369    iris      ncol    24      d  500.0270 secs
#> 36:    373    iris      ncol    25      c  500.0316 secs
#> 37:    387    iris      ncol    28      b 1500.0279 secs
#> 38:    410    iris      ncol    32      e  500.0279 secs
#> 39:    421    iris      ncol    35      a 1500.0278 secs
#> 40:    436    iris      ncol    38      a 1500.0273 secs
#> 41:    444    iris      ncol    39      d  500.0275 secs
#> 42:    448    iris      ncol    40      c  500.0276 secs
#> 43:    456    iris      ncol    42      a 1500.0279 secs
#> 44:    459    iris      ncol    42      d  500.0277 secs
#> 45:    467    iris      ncol    44      b 1500.0273 secs
#> 46:    468    iris      ncol    44      c  500.0272 secs
#> 47:    475    iris      ncol    45      e  500.0276 secs
#> 48:    482    iris      ncol    47      b 1500.0280 secs
#> 49:    492    iris      ncol    49      b 1500.0279 secs
#> 50:    499    iris      ncol    50      d  500.0274 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.4s
#>   Remaining: 3d 17h 36m 23.2s
#>   Total    : 4d 03h 19m 44.6s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1104.0410
#>   2:      2    iris      nrow     1      b estimated 1087.9954
#>   3:      3    iris      nrow     1      c estimated  337.6743
#>   4:      4    iris      nrow     1      d estimated  317.7000
#>   5:      5    iris      nrow     1      e estimated  317.3706
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.7465
#> 497:    497    iris      ncol    50      b estimated 1394.6363
#> 498:    498    iris      ncol    50      c estimated  617.8501
#> 499:    499    iris      ncol    50      d  observed  500.0274
#> 500:    500    iris      ncol    50      e estimated  579.0020
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.4s
#>   Remaining: 3d 17h 36m 23.2s
#>   Parallel : 0d 08h 58m 20.8s
#>   Total    : 4d 03h 19m 44.6s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.3269
#>   2:    461 estimated 1421.9336
#>   3:    462 estimated 1417.9471
#>   4:    457 estimated 1417.9471
#>   5:    472 estimated 1416.7004
#>  ---                           
#> 446:    185 estimated  133.4553
#> 447:    204 estimated  133.4429
#> 448:    189 estimated  133.4330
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
#>   1:      1 estimated 1104.0410    48
#>   2:      2 estimated 1087.9954    52
#>   3:      3 estimated  337.6743    53
#>   4:      4 estimated  317.7000    32
#>   5:      5 estimated  317.3706    69
#>  ---                                 
#> 446:    495 estimated  584.7366    15
#> 447:    496 estimated 1387.7465    18
#> 448:    497 estimated 1394.6363    13
#> 449:    498 estimated  617.8501     4
#> 450:    500 estimated  579.0020    18
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.0410    48
#>   2:      2 estimated 1087.9954    52
#>   3:      3 estimated  337.6743    53
#>   4:      4 estimated  317.7000    32
#>   5:      5 estimated  317.3706    69
#>  ---                                 
#> 446:    495 estimated  584.7366    15
#> 447:    496 estimated 1387.7465    18
#> 448:    497 estimated 1394.6363    13
#> 449:    498 estimated  617.8501     4
#> 450:    500 estimated  579.0020    18
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3486.146
#>  2:    52 3599.693
#>  3:    53 3599.923
#>  4:    32 3597.923
#>  5:    69 3496.365
#>  6:    49 3482.046
#>  7:    54 3588.980
#>  8:    33 3596.662
#>  9:    70 3492.697
#> 10:    55 3584.908
#> 11:    34 3592.618
#> 12:    71 3491.059
#> 13:    56 3575.458
#> 14:    51 3593.454
#> 15:    72 3488.581
#> 16:    46 3518.293
#> 17:    50 3598.588
#> 18:    38 3597.775
#> 19:    65 3514.128
#> 20:    67 3509.715
#> 21:    43 3562.278
#> 22:    66 3513.071
#> 23:    68 3507.303
#> 24:    42 3572.078
#> 25:    60 3537.660
#> 26:    61 3535.098
#> 27:    47 3494.989
#> 28:    39 3596.758
#> 29:    37 3599.193
#> 30:    58 3550.388
#> 31:    41 3578.103
#> 32:    59 3544.863
#> 33:    40 3580.831
#> 34:    57 3565.886
#> 35:    36 3599.895
#> 36:    44 3528.164
#> 37:    62 3523.094
#> 38:    35 3594.433
#> 39:    45 3527.364
#> 40:    64 3515.757
#> 41:    63 3518.765
#> 42:    28 3593.330
#> 43:    26 3591.758
#> 44:    25 3594.493
#> 45:    27 3597.234
#> 46:    30 3566.589
#> 47:    29 3571.423
#> 48:    75 3599.746
#> 49:    20 3522.611
#> 50:    74 3475.970
#> 51:     9 3590.625
#> 52:    21 3517.013
#> 53:    12 3564.754
#> 54:     8 3597.852
#> 55:     5 3599.737
#> 56:     6 3597.160
#> 57:    11 3575.740
#> 58:     7 3597.676
#> 59:    81 3599.977
#> 60:    84 3587.848
#> 61:    83 3596.102
#> 62:    82 3599.520
#> 63:    73 3491.745
#> 64:    79 3485.997
#> 65:    80 3474.865
#> 66:     4 3595.431
#> 67:     2 3599.849
#> 68:    86 3571.280
#> 69:    91 2178.232
#> 70:     3 3599.122
#> 71:    77 3517.230
#> 72:    89 3549.366
#> 73:    78 3498.011
#> 74:    90 3533.839
#> 75:    88 3557.562
#> 76:    76 3582.044
#> 77:    85 3579.548
#> 78:    87 3563.324
#> 79:    10 3583.036
#> 80:    22 3599.735
#> 81:    18 3576.032
#> 82:    14 3596.304
#> 83:    23 3593.393
#> 84:    19 3572.444
#> 85:    17 3583.255
#> 86:    31 3548.058
#> 87:    13 3599.027
#> 88:    24 3599.259
#> 89:    16 3598.074
#> 90:    15 3598.956
#> 91:     1 3470.069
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
#>   1:      1 estimated 1104.0410     7
#>   2:      2 estimated 1087.9954     9
#>   3:      3 estimated  337.6743     4
#>   4:      4 estimated  317.7000     6
#>   5:      5 estimated  317.3706     3
#>  ---                                 
#> 446:    495 estimated  584.7366     5
#> 447:    496 estimated 1387.7465     9
#> 448:    497 estimated 1394.6363     5
#> 449:    498 estimated  617.8501    10
#> 450:    500 estimated  579.0020     2
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32299.81
#>  2:     9 32221.87
#>  3:     4 32221.78
#>  4:     6 32226.04
#>  5:     3 32299.45
#>  6:    10 32222.20
#>  7:     5 32222.03
#>  8:     2 32300.76
#>  9:     1 32285.11
#> 10:     8 32284.17
```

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
#> 499:    499    499 1796576703 1796576703 1796577203   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobed0ed4ea46f9546de4907049df53b172     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0242 secs
#>  2:     42    iris      nrow     9      b 1100.0234 secs
#>  3:     47    iris      nrow    10      b 1100.0229 secs
#>  4:     66    iris      nrow    14      a 1100.0230 secs
#>  5:     73    iris      nrow    15      c  100.0230 secs
#>  6:     75    iris      nrow    15      e  100.0232 secs
#>  7:     86    iris      nrow    18      a 1100.0231 secs
#>  8:    100    iris      nrow    20      e  100.0282 secs
#>  9:    101    iris      nrow    21      a 1100.0226 secs
#> 10:    103    iris      nrow    21      c  100.0224 secs
#> 11:    123    iris      nrow    25      c  100.0225 secs
#> 12:    125    iris      nrow    25      e  100.0225 secs
#> 13:    161    iris      nrow    33      a 1100.0228 secs
#> 14:    165    iris      nrow    33      e  100.0286 secs
#> 15:    169    iris      nrow    34      d  100.0227 secs
#> 16:    183    iris      nrow    37      c  100.0230 secs
#> 17:    184    iris      nrow    37      d  100.0235 secs
#> 18:    203    iris      nrow    41      c  100.0229 secs
#> 19:    207    iris      nrow    42      b 1100.0230 secs
#> 20:    209    iris      nrow    42      d  100.0270 secs
#> 21:    220    iris      nrow    44      e  100.0229 secs
#> 22:    227    iris      nrow    46      b 1100.0231 secs
#> 23:    229    iris      nrow    46      d  100.0231 secs
#> 24:    231    iris      nrow    47      a 1100.0227 secs
#> 25:    244    iris      nrow    49      d  100.0229 secs
#> 26:    260    iris      ncol     2      e  500.0230 secs
#> 27:    276    iris      ncol     6      a 1500.0229 secs
#> 28:    278    iris      ncol     6      c  500.0228 secs
#> 29:    279    iris      ncol     6      d  500.0230 secs
#> 30:    296    iris      ncol    10      a 1500.0230 secs
#> 31:    320    iris      ncol    14      e  500.0268 secs
#> 32:    340    iris      ncol    18      e  500.0231 secs
#> 33:    347    iris      ncol    20      b 1500.0229 secs
#> 34:    363    iris      ncol    23      c  500.0223 secs
#> 35:    369    iris      ncol    24      d  500.0228 secs
#> 36:    373    iris      ncol    25      c  500.0277 secs
#> 37:    387    iris      ncol    28      b 1500.0224 secs
#> 38:    410    iris      ncol    32      e  500.0229 secs
#> 39:    421    iris      ncol    35      a 1500.0228 secs
#> 40:    436    iris      ncol    38      a 1500.0225 secs
#> 41:    444    iris      ncol    39      d  500.0273 secs
#> 42:    448    iris      ncol    40      c  500.0226 secs
#> 43:    456    iris      ncol    42      a 1500.0226 secs
#> 44:    459    iris      ncol    42      d  500.0227 secs
#> 45:    467    iris      ncol    44      b 1500.0228 secs
#> 46:    468    iris      ncol    44      c  500.0271 secs
#> 47:    475    iris      ncol    45      e  500.0227 secs
#> 48:    482    iris      ncol    47      b 1500.0228 secs
#> 49:    492    iris      ncol    49      b 1500.0229 secs
#> 50:    499    iris      ncol    50      d  500.0273 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 36m 10.4s
#>   Total    : 4d 03h 19m 31.5s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6370
#>   2:      2    iris      nrow     1      b estimated 1089.5915
#>   3:      3    iris      nrow     1      c estimated  337.7901
#>   4:      4    iris      nrow     1      d estimated  318.2294
#>   5:      5    iris      nrow     1      e estimated  318.0339
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.6168
#> 497:    497    iris      ncol    50      b estimated 1394.9066
#> 498:    498    iris      ncol    50      c estimated  616.9223
#> 499:    499    iris      ncol    50      d  observed  500.0273
#> 500:    500    iris      ncol    50      e estimated  578.2074
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 36m 10.4s
#>   Parallel : 0d 08h 58m 19.0s
#>   Total    : 4d 03h 19m 31.5s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1421.9972
#>   2:    461 estimated 1420.6039
#>   3:    462 estimated 1417.4573
#>   4:    457 estimated 1417.4573
#>   5:    472 estimated 1415.9706
#>  ---                           
#> 446:    204 estimated  133.1740
#> 447:    189 estimated  132.9908
#> 448:    185 estimated  132.9248
#> 449:    174 estimated  131.1733
#> 450:    179 estimated  130.0267
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6370    48
#>   2:      2 estimated 1089.5915    52
#>   3:      3 estimated  337.7901    37
#>   4:      4 estimated  318.2294    32
#>   5:      5 estimated  318.0339    69
#>  ---                                 
#> 446:    495 estimated  583.1419    15
#> 447:    496 estimated 1387.6168    17
#> 448:    497 estimated 1394.9066    13
#> 449:    498 estimated  616.9223     4
#> 450:    500 estimated  578.2074    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6370    48
#>   2:      2 estimated 1089.5915    52
#>   3:      3 estimated  337.7901    37
#>   4:      4 estimated  318.2294    32
#>   5:      5 estimated  318.0339    69
#>  ---                                 
#> 446:    495 estimated  583.1419    15
#> 447:    496 estimated 1387.6168    17
#> 448:    497 estimated 1394.9066    13
#> 449:    498 estimated  616.9223     4
#> 450:    500 estimated  578.2074    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3487.914
#>  2:    52 3595.287
#>  3:    37 3598.323
#>  4:    32 3599.911
#>  5:    69 3497.253
#>  6:    49 3486.786
#>  7:    54 3588.829
#>  8:    33 3598.957
#>  9:    70 3493.724
#> 10:    55 3581.964
#> 11:    34 3593.876
#> 12:    71 3491.582
#> 13:    53 3599.917
#> 14:    56 3568.922
#> 15:    51 3596.170
#> 16:    72 3488.056
#> 17:    46 3520.792
#> 18:    50 3598.865
#> 19:    43 3566.089
#> 20:    64 3515.719
#> 21:    67 3507.817
#> 22:    44 3530.511
#> 23:    65 3514.033
#> 24:    68 3506.394
#> 25:    42 3575.774
#> 26:    62 3526.449
#> 27:    63 3524.589
#> 28:    47 3494.516
#> 29:    40 3584.164
#> 30:    57 3559.651
#> 31:    58 3548.041
#> 32:    39 3599.462
#> 33:    60 3536.767
#> 34:    41 3580.901
#> 35:    59 3540.770
#> 36:    61 3531.989
#> 37:    45 3529.735
#> 38:    35 3596.408
#> 39:    36 3595.230
#> 40:    38 3599.502
#> 41:    66 3510.398
#> 42:    27 3598.989
#> 43:    25 3595.436
#> 44:    26 3592.083
#> 45:    28 3586.105
#> 46:    24 3599.413
#> 47:    29 3570.000
#> 48:    75 3599.539
#> 49:    20 3519.462
#> 50:    74 3473.916
#> 51:     9 3587.336
#> 52:    31 3599.733
#> 53:     6 3595.893
#> 54:     8 3596.757
#> 55:    12 3560.838
#> 56:     5 3599.750
#> 57:     7 3598.262
#> 58:    11 3573.170
#> 59:    80 3481.086
#> 60:    83 3598.893
#> 61:    81 3471.172
#> 62:    82 3599.852
#> 63:    73 3492.056
#> 64:     4 3599.837
#> 65:    79 3491.529
#> 66:     3 3599.636
#> 67:    86 3572.446
#> 68:    88 3556.228
#> 69:    91 2032.295
#> 70:    78 3503.753
#> 71:    90 3526.428
#> 72:    87 3562.725
#> 73:    77 3519.635
#> 74:    89 3549.152
#> 75:    76 3574.751
#> 76:    85 3582.914
#> 77:    84 3591.100
#> 78:     1 3599.806
#> 79:     2 3599.255
#> 80:    10 3580.810
#> 81:    23 3597.242
#> 82:    18 3574.182
#> 83:    14 3596.080
#> 84:    22 3598.442
#> 85:    19 3569.642
#> 86:    17 3582.642
#> 87:    21 3599.217
#> 88:    13 3598.738
#> 89:    30 3567.363
#> 90:    15 3598.376
#> 91:    16 3594.364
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
#>   1:      1 estimated 1105.6370     7
#>   2:      2 estimated 1089.5915     1
#>   3:      3 estimated  337.7901     5
#>   4:      4 estimated  318.2294     7
#>   5:      5 estimated  318.0339     4
#>  ---                                 
#> 446:    495 estimated  583.1419     5
#> 447:    496 estimated 1387.6168     1
#> 448:    497 estimated 1394.9066     4
#> 449:    498 estimated  616.9223     8
#> 450:    500 estimated  578.2074    10
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32225.41
#>  2:     1 32282.85
#>  3:     5 32221.94
#>  4:     4 32282.81
#>  5:     9 32296.25
#>  6:    10 32221.74
#>  7:     3 32222.04
#>  8:     8 32298.95
#>  9:     6 32297.32
#> 10:     2 32221.07
```

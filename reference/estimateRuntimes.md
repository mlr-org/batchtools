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
#> 499:    499    499 1796572547 1796572547 1796573047   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobceb407883b69f13eeda1272e2057d666     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0337 secs
#>  2:     42    iris      nrow     9      b 1100.0333 secs
#>  3:     47    iris      nrow    10      b 1100.0337 secs
#>  4:     66    iris      nrow    14      a 1100.0333 secs
#>  5:     73    iris      nrow    15      c  100.0336 secs
#>  6:     75    iris      nrow    15      e  100.0372 secs
#>  7:     86    iris      nrow    18      a 1100.0332 secs
#>  8:    100    iris      nrow    20      e  100.0337 secs
#>  9:    101    iris      nrow    21      a 1100.0337 secs
#> 10:    103    iris      nrow    21      c  100.0334 secs
#> 11:    123    iris      nrow    25      c  100.0334 secs
#> 12:    125    iris      nrow    25      e  100.0380 secs
#> 13:    161    iris      nrow    33      a 1100.0341 secs
#> 14:    165    iris      nrow    33      e  100.0344 secs
#> 15:    169    iris      nrow    34      d  100.0342 secs
#> 16:    183    iris      nrow    37      c  100.0333 secs
#> 17:    184    iris      nrow    37      d  100.0335 secs
#> 18:    203    iris      nrow    41      c  100.0340 secs
#> 19:    207    iris      nrow    42      b 1100.0340 secs
#> 20:    209    iris      nrow    42      d  100.0380 secs
#> 21:    220    iris      nrow    44      e  100.0337 secs
#> 22:    227    iris      nrow    46      b 1100.0332 secs
#> 23:    229    iris      nrow    46      d  100.0332 secs
#> 24:    231    iris      nrow    47      a 1100.0336 secs
#> 25:    244    iris      nrow    49      d  100.0338 secs
#> 26:    260    iris      ncol     2      e  500.0337 secs
#> 27:    276    iris      ncol     6      a 1500.0340 secs
#> 28:    278    iris      ncol     6      c  500.0375 secs
#> 29:    279    iris      ncol     6      d  500.0338 secs
#> 30:    296    iris      ncol    10      a 1500.0337 secs
#> 31:    320    iris      ncol    14      e  500.0339 secs
#> 32:    340    iris      ncol    18      e  500.0337 secs
#> 33:    347    iris      ncol    20      b 1500.0335 secs
#> 34:    363    iris      ncol    23      c  500.0332 secs
#> 35:    369    iris      ncol    24      d  500.0336 secs
#> 36:    373    iris      ncol    25      c  500.0333 secs
#> 37:    387    iris      ncol    28      b 1500.0336 secs
#> 38:    410    iris      ncol    32      e  500.0337 secs
#> 39:    421    iris      ncol    35      a 1500.0336 secs
#> 40:    436    iris      ncol    38      a 1500.0336 secs
#> 41:    444    iris      ncol    39      d  500.0378 secs
#> 42:    448    iris      ncol    40      c  500.0335 secs
#> 43:    456    iris      ncol    42      a 1500.0334 secs
#> 44:    459    iris      ncol    42      d  500.0335 secs
#> 45:    467    iris      ncol    44      b 1500.0340 secs
#> 46:    468    iris      ncol    44      c  500.0334 secs
#> 47:    475    iris      ncol    45      e  500.0337 secs
#> 48:    482    iris      ncol    47      b 1500.0339 secs
#> 49:    492    iris      ncol    49      b 1500.0347 secs
#> 50:    499    iris      ncol    50      d  500.0340 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 34m 23.1s
#>   Total    : 4d 03h 17m 44.8s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1104.8474
#>   2:      2    iris      nrow     1      b estimated 1088.8017
#>   3:      3    iris      nrow     1      c estimated  336.6410
#>   4:      4    iris      nrow     1      d estimated  315.7070
#>   5:      5    iris      nrow     1      e estimated  315.6181
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.8278
#> 497:    497    iris      ncol    50      b estimated 1394.9177
#> 498:    498    iris      ncol    50      c estimated  618.8912
#> 499:    499    iris      ncol    50      d  observed  500.0340
#> 500:    500    iris      ncol    50      e estimated  579.4835
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.7s
#>   Remaining: 3d 17h 34m 23.1s
#>   Parallel : 0d 08h 58m 10.5s
#>   Total    : 4d 03h 17m 44.8s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.2081
#>   2:    461 estimated 1420.8148
#>   3:    462 estimated 1416.9140
#>   4:    457 estimated 1416.9139
#>   5:    472 estimated 1415.8673
#>  ---                           
#> 446:    164 estimated  133.7940
#> 447:    185 estimated  133.0618
#> 448:    189 estimated  132.8614
#> 449:    174 estimated  131.4440
#> 450:    179 estimated  130.2973
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.8474    48
#>   2:      2 estimated 1088.8017    51
#>   3:      3 estimated  336.6410    37
#>   4:      4 estimated  315.7070    67
#>   5:      5 estimated  315.6181    71
#>  ---                                 
#> 446:    495 estimated  584.4181    15
#> 447:    496 estimated 1387.8278    17
#> 448:    497 estimated 1394.9177    13
#> 449:    498 estimated  618.8912     4
#> 450:    500 estimated  579.4835    17
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.8474    48
#>   2:      2 estimated 1088.8017    51
#>   3:      3 estimated  336.6410    37
#>   4:      4 estimated  315.7070    67
#>   5:      5 estimated  315.6181    71
#>  ---                                 
#> 446:    495 estimated  584.4181    15
#> 447:    496 estimated 1387.8278    17
#> 448:    497 estimated 1394.9177    13
#> 449:    498 estimated  618.8912     4
#> 450:    500 estimated  579.4835    17
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3485.268
#>  2:    51 3598.555
#>  3:    37 3599.587
#>  4:    67 3497.298
#>  5:    71 3488.226
#>  6:    49 3479.696
#>  7:    53 3596.688
#>  8:    68 3494.833
#>  9:    72 3485.495
#> 10:    52 3597.878
#> 11:    54 3584.225
#> 12:    69 3491.564
#> 13:    73 3479.970
#> 14:    55 3575.361
#> 15:    70 3490.212
#> 16:    74 3473.737
#> 17:    46 3518.514
#> 18:    50 3599.805
#> 19:    38 3595.150
#> 20:    63 3512.666
#> 21:    65 3508.901
#> 22:    43 3566.940
#> 23:    64 3510.287
#> 24:    66 3505.997
#> 25:    42 3576.740
#> 26:    59 3533.195
#> 27:    47 3493.610
#> 28:    39 3594.087
#> 29:    35 3599.309
#> 30:    36 3598.132
#> 31:    41 3582.377
#> 32:    57 3552.912
#> 33:    58 3539.172
#> 34:    40 3586.566
#> 35:    56 3561.203
#> 36:    44 3531.563
#> 37:    60 3524.083
#> 38:    34 3598.466
#> 39:    45 3530.052
#> 40:    62 3515.086
#> 41:    61 3517.639
#> 42:    28 3593.209
#> 43:    26 3586.739
#> 44:    25 3588.700
#> 45:    27 3595.960
#> 46:    23 3597.105
#> 47:    29 3570.553
#> 48:    75 3471.874
#> 49:    20 3519.383
#> 50:     8 3592.454
#> 51:    21 3514.598
#> 52:     6 3591.108
#> 53:     7 3599.431
#> 54:    12 3559.488
#> 55:     5 3596.474
#> 56:    10 3577.358
#> 57:    32 3599.676
#> 58:    11 3573.898
#> 59:    33 3599.860
#> 60:    84 3598.377
#> 61:    77 3529.192
#> 62:    82 3599.667
#> 63:    83 3599.991
#> 64:    76 3596.840
#> 65:    80 3485.796
#> 66:    81 3472.775
#> 67:    88 3559.072
#> 68:    91 2311.227
#> 69:    78 3505.654
#> 70:    90 3528.766
#> 71:    89 3550.237
#> 72:     4 3594.812
#> 73:     2 3599.917
#> 74:    79 3496.779
#> 75:     3 3599.731
#> 76:    86 3573.724
#> 77:     1 3599.170
#> 78:    85 3585.674
#> 79:    87 3567.967
#> 80:     9 3587.480
#> 81:    30 3560.911
#> 82:    18 3574.953
#> 83:    16 3588.156
#> 84:    22 3599.337
#> 85:    19 3571.417
#> 86:    17 3583.285
#> 87:    31 3549.153
#> 88:    13 3599.270
#> 89:    24 3598.749
#> 90:    15 3596.935
#> 91:    14 3599.213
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
#>   1:      1 estimated 1104.8474     7
#>   2:      2 estimated 1088.8017     1
#>   3:      3 estimated  336.6410     6
#>   4:      4 estimated  315.7070     1
#>   5:      5 estimated  315.6181     7
#>  ---                                 
#> 446:    495 estimated  584.4181     6
#> 447:    496 estimated 1387.8278     2
#> 448:    497 estimated 1394.9177     5
#> 449:    498 estimated  618.8912     7
#> 450:    500 estimated  579.4835     7
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32290.50
#>  2:     1 32216.52
#>  3:     6 32209.87
#>  4:     9 32288.34
#>  5:     2 32209.76
#>  6:     5 32209.79
#>  7:     8 32270.48
#>  8:    10 32289.29
#>  9:     4 32270.39
#> 10:     3 32208.22
```

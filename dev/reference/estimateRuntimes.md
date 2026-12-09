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
#> 499:    499    499 1796832521 1796832521 1796833021   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobe724b9c336652b1092cfb418c4714931     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0245 secs
#>  2:     42    iris      nrow     9      b 1100.0244 secs
#>  3:     47    iris      nrow    10      b 1100.0246 secs
#>  4:     66    iris      nrow    14      a 1100.0242 secs
#>  5:     73    iris      nrow    15      c  100.0241 secs
#>  6:     75    iris      nrow    15      e  100.0242 secs
#>  7:     86    iris      nrow    18      a 1100.0258 secs
#>  8:    100    iris      nrow    20      e  100.0257 secs
#>  9:    101    iris      nrow    21      a 1100.0244 secs
#> 10:    103    iris      nrow    21      c  100.0242 secs
#> 11:    123    iris      nrow    25      c  100.0240 secs
#> 12:    125    iris      nrow    25      e  100.0236 secs
#> 13:    161    iris      nrow    33      a 1100.0278 secs
#> 14:    165    iris      nrow    33      e  100.0250 secs
#> 15:    169    iris      nrow    34      d  100.0252 secs
#> 16:    183    iris      nrow    37      c  100.0243 secs
#> 17:    184    iris      nrow    37      d  100.0242 secs
#> 18:    203    iris      nrow    41      c  100.0243 secs
#> 19:    207    iris      nrow    42      b 1100.0296 secs
#> 20:    209    iris      nrow    42      d  100.0244 secs
#> 21:    220    iris      nrow    44      e  100.0239 secs
#> 22:    227    iris      nrow    46      b 1100.0235 secs
#> 23:    229    iris      nrow    46      d  100.0239 secs
#> 24:    231    iris      nrow    47      a 1100.0238 secs
#> 25:    244    iris      nrow    49      d  100.0243 secs
#> 26:    260    iris      ncol     2      e  500.0253 secs
#> 27:    276    iris      ncol     6      a 1500.0241 secs
#> 28:    278    iris      ncol     6      c  500.0239 secs
#> 29:    279    iris      ncol     6      d  500.0244 secs
#> 30:    296    iris      ncol    10      a 1500.0273 secs
#> 31:    320    iris      ncol    14      e  500.0249 secs
#> 32:    340    iris      ncol    18      e  500.0248 secs
#> 33:    347    iris      ncol    20      b 1500.0237 secs
#> 34:    363    iris      ncol    23      c  500.0236 secs
#> 35:    369    iris      ncol    24      d  500.0235 secs
#> 36:    373    iris      ncol    25      c  500.0239 secs
#> 37:    387    iris      ncol    28      b 1500.0252 secs
#> 38:    410    iris      ncol    32      e  500.0246 secs
#> 39:    421    iris      ncol    35      a 1500.0230 secs
#> 40:    436    iris      ncol    38      a 1500.0226 secs
#> 41:    444    iris      ncol    39      d  500.0259 secs
#> 42:    448    iris      ncol    40      c  500.0235 secs
#> 43:    456    iris      ncol    42      a 1500.0237 secs
#> 44:    459    iris      ncol    42      d  500.0242 secs
#> 45:    467    iris      ncol    44      b 1500.0240 secs
#> 46:    468    iris      ncol    44      c  500.0282 secs
#> 47:    475    iris      ncol    45      e  500.0244 secs
#> 48:    482    iris      ncol    47      b 1500.0236 secs
#> 49:    492    iris      ncol    49      b 1500.0245 secs
#> 50:    499    iris      ncol    50      d  500.0234 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 36m 48.8s
#>   Total    : 4d 03h 20m 10.1s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1106.2787
#>   2:      2    iris      nrow     1      b estimated 1090.0729
#>   3:      3    iris      nrow     1      c estimated  335.2710
#>   4:      4    iris      nrow     1      d estimated  316.6568
#>   5:      5    iris      nrow     1      e estimated  315.1009
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1381.4628
#> 497:    497    iris      ncol    50      b estimated 1388.1527
#> 498:    498    iris      ncol    50      c estimated  615.6470
#> 499:    499    iris      ncol    50      d  observed  500.0234
#> 500:    500    iris      ncol    50      e estimated  576.1322
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 36m 48.8s
#>   Parallel : 0d 08h 58m 26.0s
#>   Total    : 4d 03h 20m 10.1s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.0400
#>   2:    461 estimated 1419.6466
#>   3:    472 estimated 1416.6993
#>   4:    462 estimated 1416.1060
#>   5:    457 estimated 1415.3060
#>  ---                           
#> 446:    164 estimated  133.2220
#> 447:    185 estimated  133.0847
#> 448:    189 estimated  132.6893
#> 449:    174 estimated  130.8720
#> 450:    179 estimated  129.7252
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.2787    47
#>   2:      2 estimated 1090.0729    51
#>   3:      3 estimated  335.2710    37
#>   4:      4 estimated  316.6568    32
#>   5:      5 estimated  315.1009    69
#>  ---                                 
#> 446:    495 estimated  583.0669    15
#> 447:    496 estimated 1381.4628    21
#> 448:    497 estimated 1388.1527    17
#> 449:    498 estimated  615.6470     4
#> 450:    500 estimated  576.1322    26
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.2787    47
#>   2:      2 estimated 1090.0729    51
#>   3:      3 estimated  335.2710    37
#>   4:      4 estimated  316.6568    32
#>   5:      5 estimated  315.1009    69
#>  ---                                 
#> 446:    495 estimated  583.0669    15
#> 447:    496 estimated 1381.4628    21
#> 448:    497 estimated 1388.1527    17
#> 449:    498 estimated  615.6470     4
#> 450:    500 estimated  576.1322    26
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3492.589
#>  2:    51 3597.972
#>  3:    37 3599.410
#>  4:    32 3599.659
#>  5:    69 3494.351
#>  6:    48 3489.849
#>  7:    53 3598.652
#>  8:    33 3598.019
#>  9:    70 3492.833
#> 10:    52 3599.452
#> 11:    54 3585.269
#> 12:    67 3500.279
#> 13:    71 3490.496
#> 14:    55 3582.720
#> 15:    68 3498.192
#> 16:    72 3485.668
#> 17:    46 3517.670
#> 18:    50 3599.776
#> 19:    42 3568.064
#> 20:    64 3513.642
#> 21:    43 3563.984
#> 22:    61 3526.024
#> 23:    65 3511.159
#> 24:    38 3599.357
#> 25:    58 3547.546
#> 26:    60 3533.561
#> 27:    39 3595.713
#> 28:    35 3599.354
#> 29:    56 3568.902
#> 30:    49 3485.806
#> 31:    41 3583.243
#> 32:    57 3562.417
#> 33:    40 3591.592
#> 34:    36 3597.436
#> 35:    59 3542.988
#> 36:    44 3534.968
#> 37:    34 3599.027
#> 38:    63 3515.647
#> 39:    45 3534.168
#> 40:    62 3521.222
#> 41:    66 3507.753
#> 42:    27 3598.575
#> 43:    25 3588.900
#> 44:    23 3599.867
#> 45:    26 3598.864
#> 46:    29 3565.200
#> 47:    28 3571.254
#> 48:    74 3476.387
#> 49:    75 3599.427
#> 50:    12 3560.459
#> 51:     9 3590.851
#> 52:    21 3515.971
#> 53:    20 3522.575
#> 54:     7 3599.571
#> 55:     6 3592.809
#> 56:     5 3595.679
#> 57:    11 3574.332
#> 58:    10 3578.869
#> 59:     4 3599.648
#> 60:    81 3477.360
#> 61:    83 3599.855
#> 62:    82 3470.706
#> 63:    73 3494.357
#> 64:    79 3496.950
#> 65:    80 3484.415
#> 66:    76 3589.842
#> 67:    87 3570.819
#> 68:    88 3562.460
#> 69:    91 2312.498
#> 70:     3 3599.857
#> 71:    78 3505.636
#> 72:    90 3534.065
#> 73:    77 3520.690
#> 74:    85 3587.702
#> 75:     2 3599.673
#> 76:    86 3578.846
#> 77:    84 3597.002
#> 78:    89 3554.819
#> 79:     1 3599.018
#> 80:     8 3597.744
#> 81:    30 3562.748
#> 82:    19 3572.679
#> 83:    16 3587.346
#> 84:    22 3598.188
#> 85:    18 3576.275
#> 86:    13 3597.670
#> 87:    31 3549.438
#> 88:    17 3582.738
#> 89:    24 3596.574
#> 90:    15 3595.292
#> 91:    14 3599.894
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
#>   1:      1 estimated 1106.2787     6
#>   2:      2 estimated 1090.0729     7
#>   3:      3 estimated  335.2710     6
#>   4:      4 estimated  316.6568     3
#>   5:      5 estimated  315.1009     1
#>  ---                                 
#> 446:    495 estimated  583.0669     3
#> 447:    496 estimated 1381.4628     5
#> 448:    497 estimated 1388.1527     3
#> 449:    498 estimated  615.6470     2
#> 450:    500 estimated  576.1322     7
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     6 32222.53
#>  2:     7 32222.90
#>  3:     3 32229.33
#>  4:     1 32287.93
#>  5:     8 32223.05
#>  6:     9 32287.41
#>  7:     2 32303.70
#>  8:     5 32305.98
#>  9:     4 32221.65
#> 10:    10 32304.36
```

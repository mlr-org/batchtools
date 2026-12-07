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
#> 499:    499    499 1796611810 1796611810 1796612310   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobb30df77332d95a92d7fea2f21ff8ec49     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0267 secs
#>  2:     42    iris      nrow     9      b 1100.0254 secs
#>  3:     47    iris      nrow    10      b 1100.0254 secs
#>  4:     66    iris      nrow    14      a 1100.0254 secs
#>  5:     73    iris      nrow    15      c  100.0294 secs
#>  6:     75    iris      nrow    15      e  100.0266 secs
#>  7:     86    iris      nrow    18      a 1100.0253 secs
#>  8:    100    iris      nrow    20      e  100.0255 secs
#>  9:    101    iris      nrow    21      a 1100.0251 secs
#> 10:    103    iris      nrow    21      c  100.0253 secs
#> 11:    123    iris      nrow    25      c  100.0302 secs
#> 12:    125    iris      nrow    25      e  100.0261 secs
#> 13:    161    iris      nrow    33      a 1100.0254 secs
#> 14:    165    iris      nrow    33      e  100.0254 secs
#> 15:    169    iris      nrow    34      d  100.0252 secs
#> 16:    183    iris      nrow    37      c  100.0251 secs
#> 17:    184    iris      nrow    37      d  100.0304 secs
#> 18:    203    iris      nrow    41      c  100.0256 secs
#> 19:    207    iris      nrow    42      b 1100.0255 secs
#> 20:    209    iris      nrow    42      d  100.0266 secs
#> 21:    220    iris      nrow    44      e  100.0251 secs
#> 22:    227    iris      nrow    46      b 1100.0304 secs
#> 23:    229    iris      nrow    46      d  100.0259 secs
#> 24:    231    iris      nrow    47      a 1100.0257 secs
#> 25:    244    iris      nrow    49      d  100.0255 secs
#> 26:    260    iris      ncol     2      e  500.0251 secs
#> 27:    276    iris      ncol     6      a 1500.0303 secs
#> 28:    278    iris      ncol     6      c  500.0258 secs
#> 29:    279    iris      ncol     6      d  500.0255 secs
#> 30:    296    iris      ncol    10      a 1500.0255 secs
#> 31:    320    iris      ncol    14      e  500.0252 secs
#> 32:    340    iris      ncol    18      e  500.0301 secs
#> 33:    347    iris      ncol    20      b 1500.0256 secs
#> 34:    363    iris      ncol    23      c  500.0255 secs
#> 35:    369    iris      ncol    24      d  500.0252 secs
#> 36:    373    iris      ncol    25      c  500.0297 secs
#> 37:    387    iris      ncol    28      b 1500.0257 secs
#> 38:    410    iris      ncol    32      e  500.0255 secs
#> 39:    421    iris      ncol    35      a 1500.0251 secs
#> 40:    436    iris      ncol    38      a 1500.0288 secs
#> 41:    444    iris      ncol    39      d  500.0256 secs
#> 42:    448    iris      ncol    40      c  500.0254 secs
#> 43:    456    iris      ncol    42      a 1500.0252 secs
#> 44:    459    iris      ncol    42      d  500.0297 secs
#> 45:    467    iris      ncol    44      b 1500.0253 secs
#> 46:    468    iris      ncol    44      c  500.0254 secs
#> 47:    475    iris      ncol    45      e  500.0253 secs
#> 48:    482    iris      ncol    47      b 1500.0271 secs
#> 49:    492    iris      ncol    49      b 1500.0256 secs
#> 50:    499    iris      ncol    50      d  500.0252 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 34m 52.8s
#>   Total    : 4d 03h 18m 14.1s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6399
#>   2:      2    iris      nrow     1      b estimated 1089.5945
#>   3:      3    iris      nrow     1      c estimated  336.5935
#>   4:      4    iris      nrow     1      d estimated  317.5923
#>   5:      5    iris      nrow     1      e estimated  315.9027
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.3452
#> 497:    497    iris      ncol    50      b estimated 1394.6348
#> 498:    498    iris      ncol    50      c estimated  615.8484
#> 499:    499    iris      ncol    50      d  observed  500.0252
#> 500:    500    iris      ncol    50      e estimated  577.0005
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 34m 52.8s
#>   Parallel : 0d 08h 58m 13.8s
#>   Total    : 4d 03h 18m 14.1s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.3257
#>   2:    461 estimated 1421.9323
#>   3:    457 estimated 1418.7855
#>   4:    462 estimated 1418.7855
#>   5:    472 estimated 1417.0989
#>  ---                           
#> 446:    204 estimated  133.8346
#> 447:    164 estimated  133.7862
#> 448:    185 estimated  133.2932
#> 449:    174 estimated  131.4362
#> 450:    179 estimated  130.2899
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6399    48
#>   2:      2 estimated 1089.5945    51
#>   3:      3 estimated  336.5935    37
#>   4:      4 estimated  317.5923    33
#>   5:      5 estimated  315.9027    32
#>  ---                                 
#> 446:    495 estimated  582.7352    15
#> 447:    496 estimated 1387.3452    17
#> 448:    497 estimated 1394.6348    13
#> 449:    498 estimated  615.8484     4
#> 450:    500 estimated  577.0005    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6399    48
#>   2:      2 estimated 1089.5945    51
#>   3:      3 estimated  336.5935    37
#>   4:      4 estimated  317.5923    33
#>   5:      5 estimated  315.9027    32
#>  ---                                 
#> 446:    495 estimated  582.7352    15
#> 447:    496 estimated 1387.3452    17
#> 448:    497 estimated 1394.6348    13
#> 449:    498 estimated  615.8484     4
#> 450:    500 estimated  577.0005    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3488.929
#>  2:    51 3596.522
#>  3:    37 3598.940
#>  4:    33 3596.561
#>  5:    32 3599.097
#>  6:    49 3487.801
#>  7:    53 3592.859
#>  8:    67 3495.361
#>  9:    70 3488.757
#> 10:    52 3593.582
#> 11:    54 3583.404
#> 12:    68 3493.701
#> 13:    71 3486.189
#> 14:    55 3574.827
#> 15:    69 3492.248
#> 16:    72 3481.436
#> 17:    46 3521.692
#> 18:    50 3599.858
#> 19:    38 3598.090
#> 20:    62 3519.604
#> 21:    65 3508.606
#> 22:    43 3566.529
#> 23:    63 3517.020
#> 24:    66 3504.203
#> 25:    42 3576.215
#> 26:    61 3529.082
#> 27:    35 3599.761
#> 28:    47 3495.416
#> 29:    39 3596.914
#> 30:    56 3564.478
#> 31:    36 3599.530
#> 32:    41 3580.755
#> 33:    58 3546.420
#> 34:    60 3531.697
#> 35:    40 3584.262
#> 36:    57 3559.528
#> 37:    59 3540.597
#> 38:    44 3530.104
#> 39:    64 3514.510
#> 40:    45 3529.304
#> 41:    34 3599.975
#> 42:    27 3597.774
#> 43:    25 3594.017
#> 44:    26 3589.737
#> 45:    28 3585.314
#> 46:    30 3566.069
#> 47:    24 3598.509
#> 48:    75 3599.767
#> 49:    12 3564.518
#> 50:    74 3470.192
#> 51:     7 3599.965
#> 52:    31 3597.350
#> 53:    20 3522.217
#> 54:     8 3598.927
#> 55:     6 3596.609
#> 56:     5 3599.248
#> 57:    10 3579.291
#> 58:    11 3575.790
#> 59:    80 3481.258
#> 60:    83 3599.427
#> 61:    84 3591.058
#> 62:    81 3473.547
#> 63:    73 3485.755
#> 64:     3 3599.944
#> 65:    76 3578.092
#> 66:    86 3576.498
#> 67:    90 3536.336
#> 68:    91 2044.162
#> 69:    77 3518.317
#> 70:    89 3550.864
#> 71:    88 3558.583
#> 72:    87 3566.446
#> 73:    78 3504.124
#> 74:    85 3583.364
#> 75:    79 3493.414
#> 76:     2 3599.515
#> 77:    82 3599.283
#> 78:     1 3599.501
#> 79:     4 3599.547
#> 80:     9 3588.548
#> 81:    22 3596.823
#> 82:    18 3573.721
#> 83:    14 3596.764
#> 84:    23 3591.406
#> 85:    19 3569.927
#> 86:    17 3581.196
#> 87:    21 3598.179
#> 88:    13 3597.910
#> 89:    29 3567.696
#> 90:    15 3597.627
#> 91:    16 3594.282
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
#>   1:      1 estimated 1105.6399     8
#>   2:      2 estimated 1089.5945     9
#>   3:      3 estimated  336.5935     1
#>   4:      4 estimated  317.5923    10
#>   5:      5 estimated  315.9027     6
#>  ---                                 
#> 446:    495 estimated  582.7352     9
#> 447:    496 estimated 1387.3452     2
#> 448:    497 estimated 1394.6348     7
#> 449:    498 estimated  615.8484     8
#> 450:    500 estimated  577.0005     3
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     8 32210.43
#>  2:     9 32293.83
#>  3:     1 32210.35
#>  4:    10 32216.47
#>  5:     6 32277.78
#>  6:     7 32211.05
#>  7:     3 32277.75
#>  8:     4 32293.25
#>  9:     5 32292.20
#> 10:     2 32209.66
```

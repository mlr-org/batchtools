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
#> 499:    499    499 1796303124 1796303124 1796303624   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job99814521d6d3e5426531bba5ac970787     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0296 secs
#>  2:     42    iris      nrow     9      b 1100.0289 secs
#>  3:     47    iris      nrow    10      b 1100.0332 secs
#>  4:     66    iris      nrow    14      a 1100.0304 secs
#>  5:     73    iris      nrow    15      c  100.0303 secs
#>  6:     75    iris      nrow    15      e  100.0293 secs
#>  7:     86    iris      nrow    18      a 1100.0278 secs
#>  8:    100    iris      nrow    20      e  100.0276 secs
#>  9:    101    iris      nrow    21      a 1100.0277 secs
#> 10:    103    iris      nrow    21      c  100.0293 secs
#> 11:    123    iris      nrow    25      c  100.0296 secs
#> 12:    125    iris      nrow    25      e  100.0284 secs
#> 13:    161    iris      nrow    33      a 1100.0283 secs
#> 14:    165    iris      nrow    33      e  100.0282 secs
#> 15:    169    iris      nrow    34      d  100.0301 secs
#> 16:    183    iris      nrow    37      c  100.0298 secs
#> 17:    184    iris      nrow    37      d  100.0306 secs
#> 18:    203    iris      nrow    41      c  100.0280 secs
#> 19:    207    iris      nrow    42      b 1100.0280 secs
#> 20:    209    iris      nrow    42      d  100.0323 secs
#> 21:    220    iris      nrow    44      e  100.0296 secs
#> 22:    227    iris      nrow    46      b 1100.0299 secs
#> 23:    229    iris      nrow    46      d  100.0286 secs
#> 24:    231    iris      nrow    47      a 1100.0280 secs
#> 25:    244    iris      nrow    49      d  100.0275 secs
#> 26:    260    iris      ncol     2      e  500.0299 secs
#> 27:    276    iris      ncol     6      a 1500.0301 secs
#> 28:    278    iris      ncol     6      c  500.0301 secs
#> 29:    279    iris      ncol     6      d  500.0284 secs
#> 30:    296    iris      ncol    10      a 1500.0277 secs
#> 31:    320    iris      ncol    14      e  500.0334 secs
#> 32:    340    iris      ncol    18      e  500.0309 secs
#> 33:    347    iris      ncol    20      b 1500.0311 secs
#> 34:    363    iris      ncol    23      c  500.0284 secs
#> 35:    369    iris      ncol    24      d  500.0281 secs
#> 36:    373    iris      ncol    25      c  500.0340 secs
#> 37:    387    iris      ncol    28      b 1500.0311 secs
#> 38:    410    iris      ncol    32      e  500.0315 secs
#> 39:    421    iris      ncol    35      a 1500.0285 secs
#> 40:    436    iris      ncol    38      a 1500.0278 secs
#> 41:    444    iris      ncol    39      d  500.0339 secs
#> 42:    448    iris      ncol    40      c  500.0305 secs
#> 43:    456    iris      ncol    42      a 1500.0306 secs
#> 44:    459    iris      ncol    42      d  500.0285 secs
#> 45:    467    iris      ncol    44      b 1500.0285 secs
#> 46:    468    iris      ncol    44      c  500.0391 secs
#> 47:    475    iris      ncol    45      e  500.0311 secs
#> 48:    482    iris      ncol    47      b 1500.0292 secs
#> 49:    492    iris      ncol    49      b 1500.0280 secs
#> 50:    499    iris      ncol    50      d  500.0349 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 35m 8.6s
#>   Total    : 4d 03h 18m 30.1s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6434
#>   2:      2    iris      nrow     1      b estimated 1089.5981
#>   3:      3    iris      nrow     1      c estimated  337.6763
#>   4:      4    iris      nrow     1      d estimated  317.7021
#>   5:      5    iris      nrow     1      e estimated  317.3724
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1385.9431
#> 497:    497    iris      ncol    50      b estimated 1392.4729
#> 498:    498    iris      ncol    50      c estimated  617.9303
#> 499:    499    iris      ncol    50      d  observed  500.0349
#> 500:    500    iris      ncol    50      e estimated  579.0818
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 35m 8.6s
#>   Parallel : 0d 08h 58m 12.1s
#>   Total    : 4d 03h 18m 30.1s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.2037
#>   2:    461 estimated 1419.8104
#>   3:    462 estimated 1416.7496
#>   4:    472 estimated 1416.7029
#>   5:    457 estimated 1415.9496
#>  ---                           
#> 446:    204 estimated  133.5909
#> 447:    185 estimated  133.2961
#> 448:    189 estimated  132.8747
#> 449:    174 estimated  131.8572
#> 450:    179 estimated  130.7106
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6434    48
#>   2:      2 estimated 1089.5981    51
#>   3:      3 estimated  337.6763    45
#>   4:      4 estimated  317.7021    31
#>   5:      5 estimated  317.3724    68
#>  ---                                 
#> 446:    495 estimated  585.6162    14
#> 447:    496 estimated 1385.9431    18
#> 448:    497 estimated 1392.4729    13
#> 449:    498 estimated  617.9303     4
#> 450:    500 estimated  579.0818    18
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6434    48
#>   2:      2 estimated 1089.5981    51
#>   3:      3 estimated  337.6763    45
#>   4:      4 estimated  317.7021    31
#>   5:      5 estimated  317.3724    68
#>  ---                                 
#> 446:    495 estimated  585.6162    14
#> 447:    496 estimated 1385.9431    18
#> 448:    497 estimated 1392.4729    13
#> 449:    498 estimated  617.9303     4
#> 450:    500 estimated  579.0818    18
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3488.409
#>  2:    51 3598.334
#>  3:    45 3521.091
#>  4:    31 3599.736
#>  5:    68 3499.596
#>  6:    49 3486.455
#>  7:    53 3596.341
#>  8:    32 3598.386
#>  9:    69 3495.918
#> 10:    52 3594.173
#> 11:    54 3587.974
#> 12:    33 3593.128
#> 13:    70 3493.782
#> 14:    55 3580.828
#> 15:    67 3501.628
#> 16:    71 3491.511
#> 17:    46 3525.856
#> 18:    50 3599.685
#> 19:    42 3568.894
#> 20:    63 3518.736
#> 21:    65 3514.601
#> 22:    43 3564.991
#> 23:    64 3516.354
#> 24:    66 3511.921
#> 25:    38 3599.031
#> 26:    35 3599.065
#> 27:    61 3533.701
#> 28:    47 3494.540
#> 29:    39 3592.209
#> 30:    36 3598.958
#> 31:    57 3563.294
#> 32:    41 3579.713
#> 33:    59 3545.885
#> 34:    60 3538.296
#> 35:    40 3584.632
#> 36:    56 3568.957
#> 37:    58 3549.874
#> 38:    44 3529.775
#> 39:    34 3599.148
#> 40:    37 3599.712
#> 41:    62 3522.627
#> 42:    27 3593.995
#> 43:    26 3584.851
#> 44:    24 3598.262
#> 45:    25 3599.901
#> 46:    23 3597.961
#> 47:    28 3568.702
#> 48:    75 3599.495
#> 49:    20 3519.199
#> 50:    74 3475.039
#> 51:     8 3593.983
#> 52:     6 3592.576
#> 53:    72 3502.768
#> 54:     7 3598.486
#> 55:    12 3563.948
#> 56:     5 3595.980
#> 57:    10 3577.970
#> 58:    11 3576.040
#> 59:    73 3486.650
#> 60:    80 3478.857
#> 61:    82 3599.914
#> 62:    83 3596.639
#> 63:     4 3599.304
#> 64:    81 3470.906
#> 65:    78 3501.366
#> 66:    79 3490.632
#> 67:    76 3577.808
#> 68:    86 3574.048
#> 69:    88 3559.176
#> 70:    91 2031.605
#> 71:    77 3523.113
#> 72:    89 3551.352
#> 73:    87 3566.329
#> 74:     2 3599.614
#> 75:    90 3533.438
#> 76:    84 3588.867
#> 77:     3 3599.675
#> 78:    85 3583.382
#> 79:     1 3599.214
#> 80:     9 3587.183
#> 81:    22 3596.934
#> 82:    18 3572.207
#> 83:    14 3596.078
#> 84:    21 3598.809
#> 85:    19 3568.937
#> 86:    17 3579.641
#> 87:    30 3549.103
#> 88:    13 3598.014
#> 89:    29 3563.914
#> 90:    16 3599.490
#> 91:    15 3599.509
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
#>   1:      1 estimated 1105.6434     7
#>   2:      2 estimated 1089.5981     4
#>   3:      3 estimated  337.6763     6
#>   4:      4 estimated  317.7021     3
#>   5:      5 estimated  317.3724     5
#>  ---                                 
#> 446:    495 estimated  585.6162     1
#> 447:    496 estimated 1385.9431     5
#> 448:    497 estimated 1392.4729     7
#> 449:    498 estimated  617.9303     8
#> 450:    500 estimated  579.0818     3
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32214.44
#>  2:     4 32292.13
#>  3:     6 32213.97
#>  4:     3 32218.56
#>  5:     5 32291.24
#>  6:     9 32215.01
#>  7:     8 32215.24
#>  8:     1 32278.16
#>  9:    10 32291.91
#> 10:     2 32277.94
```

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
#> 499:    499    499 1796256662 1796256662 1796257162   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job32bed695bc25ffcc84168bbc0966b918     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0249 secs
#>  2:     42    iris      nrow     9      b 1100.0246 secs
#>  3:     47    iris      nrow    10      b 1100.0290 secs
#>  4:     66    iris      nrow    14      a 1100.0245 secs
#>  5:     73    iris      nrow    15      c  100.0247 secs
#>  6:     75    iris      nrow    15      e  100.0244 secs
#>  7:     86    iris      nrow    18      a 1100.0237 secs
#>  8:    100    iris      nrow    20      e  100.0233 secs
#>  9:    101    iris      nrow    21      a 1100.0240 secs
#> 10:    103    iris      nrow    21      c  100.0244 secs
#> 11:    123    iris      nrow    25      c  100.0249 secs
#> 12:    125    iris      nrow    25      e  100.0238 secs
#> 13:    161    iris      nrow    33      a 1100.0235 secs
#> 14:    165    iris      nrow    33      e  100.0235 secs
#> 15:    169    iris      nrow    34      d  100.0243 secs
#> 16:    183    iris      nrow    37      c  100.0245 secs
#> 17:    184    iris      nrow    37      d  100.0251 secs
#> 18:    203    iris      nrow    41      c  100.0238 secs
#> 19:    207    iris      nrow    42      b 1100.0235 secs
#> 20:    209    iris      nrow    42      d  100.0281 secs
#> 21:    220    iris      nrow    44      e  100.0246 secs
#> 22:    227    iris      nrow    46      b 1100.0249 secs
#> 23:    229    iris      nrow    46      d  100.0241 secs
#> 24:    231    iris      nrow    47      a 1100.0236 secs
#> 25:    244    iris      nrow    49      d  100.0233 secs
#> 26:    260    iris      ncol     2      e  500.0244 secs
#> 27:    276    iris      ncol     6      a 1500.0244 secs
#> 28:    278    iris      ncol     6      c  500.0248 secs
#> 29:    279    iris      ncol     6      d  500.0236 secs
#> 30:    296    iris      ncol    10      a 1500.0235 secs
#> 31:    320    iris      ncol    14      e  500.0278 secs
#> 32:    340    iris      ncol    18      e  500.0246 secs
#> 33:    347    iris      ncol    20      b 1500.0249 secs
#> 34:    363    iris      ncol    23      c  500.0237 secs
#> 35:    369    iris      ncol    24      d  500.0234 secs
#> 36:    373    iris      ncol    25      c  500.0289 secs
#> 37:    387    iris      ncol    28      b 1500.0244 secs
#> 38:    410    iris      ncol    32      e  500.0248 secs
#> 39:    421    iris      ncol    35      a 1500.0235 secs
#> 40:    436    iris      ncol    38      a 1500.0235 secs
#> 41:    444    iris      ncol    39      d  500.0287 secs
#> 42:    448    iris      ncol    40      c  500.0242 secs
#> 43:    456    iris      ncol    42      a 1500.0246 secs
#> 44:    459    iris      ncol    42      d  500.0236 secs
#> 45:    467    iris      ncol    44      b 1500.0233 secs
#> 46:    468    iris      ncol    44      c  500.0304 secs
#> 47:    475    iris      ncol    45      e  500.0246 secs
#> 48:    482    iris      ncol    47      b 1500.0237 secs
#> 49:    492    iris      ncol    49      b 1500.0234 secs
#> 50:    499    iris      ncol    50      d  500.0289 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 35m 47.9s
#>   Total    : 4d 03h 19m 9.1s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6387
#>   2:      2    iris      nrow     1      b estimated 1089.5935
#>   3:      3    iris      nrow     1      c estimated  337.7913
#>   4:      4    iris      nrow     1      d estimated  318.2304
#>   5:      5    iris      nrow     1      e estimated  318.7008
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1386.9379
#> 497:    497    iris      ncol    50      b estimated 1393.4676
#> 498:    498    iris      ncol    50      c estimated  618.9241
#> 499:    499    iris      ncol    50      d  observed  500.0289
#> 500:    500    iris      ncol    50      e estimated  580.3423
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 35m 47.9s
#>   Parallel : 0d 08h 58m 15.5s
#>   Total    : 4d 03h 19m 9.1s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1424.3984
#>   2:    461 estimated 1421.0051
#>   3:    462 estimated 1417.9442
#>   4:    457 estimated 1417.9442
#>   5:    472 estimated 1417.8974
#>  ---                           
#> 446:    185 estimated  133.7179
#> 447:    204 estimated  133.3461
#> 448:    189 estimated  132.6296
#> 449:    174 estimated  131.6121
#> 450:    179 estimated  130.4655
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6387    48
#>   2:      2 estimated 1089.5935    51
#>   3:      3 estimated  337.7913    36
#>   4:      4 estimated  318.2304    69
#>   5:      5 estimated  318.7008    32
#>  ---                                 
#> 446:    495 estimated  586.0768    14
#> 447:    496 estimated 1386.9379    17
#> 448:    497 estimated 1393.4676    13
#> 449:    498 estimated  618.9241     4
#> 450:    500 estimated  580.3423    17
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6387    48
#>   2:      2 estimated 1089.5935    51
#>   3:      3 estimated  337.7913    36
#>   4:      4 estimated  318.2304    69
#>   5:      5 estimated  318.7008    32
#>  ---                                 
#> 446:    495 estimated  586.0768    14
#> 447:    496 estimated 1386.9379    17
#> 448:    497 estimated 1393.4676    13
#> 449:    498 estimated  618.9241     4
#> 450:    500 estimated  580.3423    17
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3488.498
#>  2:    51 3598.849
#>  3:    36 3599.784
#>  4:    69 3496.762
#>  5:    32 3599.981
#>  6:    49 3487.369
#>  7:    45 3523.024
#>  8:    70 3494.626
#>  9:    33 3595.088
#> 10:    52 3594.954
#> 11:    53 3596.442
#> 12:    71 3492.356
#> 13:    67 3502.613
#> 14:    54 3588.075
#> 15:    72 3489.641
#> 16:    68 3500.911
#> 17:    46 3522.396
#> 18:    50 3598.895
#> 19:    42 3570.849
#> 20:    65 3515.445
#> 21:    34 3599.815
#> 22:    43 3567.395
#> 23:    66 3512.765
#> 24:    63 3519.721
#> 25:    38 3598.393
#> 26:    62 3530.438
#> 27:    61 3535.016
#> 28:    47 3496.121
#> 29:    39 3592.197
#> 30:    56 3569.711
#> 31:    55 3579.962
#> 32:    41 3580.727
#> 33:    59 3546.399
#> 34:    60 3539.077
#> 35:    40 3585.130
#> 36:    57 3563.898
#> 37:    58 3550.655
#> 38:    37 3599.487
#> 39:    35 3594.408
#> 40:    44 3531.378
#> 41:    64 3516.892
#> 42:    26 3599.423
#> 43:    27 3577.499
#> 44:    24 3596.526
#> 45:    25 3598.019
#> 46:    29 3561.519
#> 47:    28 3570.302
#> 48:    75 3599.373
#> 49:    20 3519.871
#> 50:    74 3476.522
#> 51:     9 3590.053
#> 52:    31 3599.998
#> 53:     5 3599.887
#> 54:     8 3595.869
#> 55:    12 3565.326
#> 56:     6 3598.068
#> 57:     7 3597.905
#> 58:    11 3576.339
#> 59:    81 3471.760
#> 60:    83 3598.524
#> 61:    82 3599.952
#> 62:     3 3599.304
#> 63:    73 3491.340
#> 64:    78 3504.735
#> 65:    79 3491.523
#> 66:     4 3596.392
#> 67:    86 3572.001
#> 68:    91 2166.871
#> 69:    77 3520.586
#> 70:    89 3546.385
#> 71:    87 3563.671
#> 72:    76 3584.989
#> 73:    88 3554.972
#> 74:    84 3589.292
#> 75:    80 3478.940
#> 76:     2 3599.955
#> 77:    85 3584.904
#> 78:    90 3529.831
#> 79:    10 3583.488
#> 80:    22 3596.232
#> 81:    18 3572.985
#> 82:    14 3596.789
#> 83:    21 3598.272
#> 84:    19 3568.651
#> 85:    15 3593.897
#> 86:    30 3548.188
#> 87:    13 3598.459
#> 88:    23 3597.961
#> 89:    16 3599.125
#> 90:    17 3588.196
#> 91:     1 3471.086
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
#>   1:      1 estimated 1105.6387     5
#>   2:      2 estimated 1089.5935     9
#>   3:      3 estimated  337.7913     8
#>   4:      4 estimated  318.2304     1
#>   5:      5 estimated  318.7008     7
#>  ---                                 
#> 446:    495 estimated  586.0768    10
#> 447:    496 estimated 1386.9379     7
#> 448:    497 estimated 1393.4676    10
#> 449:    498 estimated  618.9241     7
#> 450:    500 estimated  580.3423     7
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     5 32216.80
#>  2:     9 32283.03
#>  3:     8 32219.32
#>  4:     1 32282.84
#>  5:     7 32224.24
#>  6:     3 32294.33
#>  7:     6 32218.44
#>  8:     4 32218.06
#>  9:    10 32295.46
#> 10:     2 32295.38
```

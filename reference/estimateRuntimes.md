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
#> 499:    499    499 1796585641 1796585641 1796586141   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job66108d8aa83ad7bb544161060de243ce     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0303 secs
#>  2:     42    iris      nrow     9      b 1100.0256 secs
#>  3:     47    iris      nrow    10      b 1100.0258 secs
#>  4:     66    iris      nrow    14      a 1100.0259 secs
#>  5:     73    iris      nrow    15      c  100.0257 secs
#>  6:     75    iris      nrow    15      e  100.0260 secs
#>  7:     86    iris      nrow    18      a 1100.0295 secs
#>  8:    100    iris      nrow    20      e  100.0259 secs
#>  9:    101    iris      nrow    21      a 1100.0256 secs
#> 10:    103    iris      nrow    21      c  100.0257 secs
#> 11:    123    iris      nrow    25      c  100.0257 secs
#> 12:    125    iris      nrow    25      e  100.0260 secs
#> 13:    161    iris      nrow    33      a 1100.0297 secs
#> 14:    165    iris      nrow    33      e  100.0258 secs
#> 15:    169    iris      nrow    34      d  100.0271 secs
#> 16:    183    iris      nrow    37      c  100.0261 secs
#> 17:    184    iris      nrow    37      d  100.0259 secs
#> 18:    203    iris      nrow    41      c  100.0279 secs
#> 19:    207    iris      nrow    42      b 1100.0290 secs
#> 20:    209    iris      nrow    42      d  100.0259 secs
#> 21:    220    iris      nrow    44      e  100.0266 secs
#> 22:    227    iris      nrow    46      b 1100.0269 secs
#> 23:    229    iris      nrow    46      d  100.0264 secs
#> 24:    231    iris      nrow    47      a 1100.0259 secs
#> 25:    244    iris      nrow    49      d  100.0257 secs
#> 26:    260    iris      ncol     2      e  500.0257 secs
#> 27:    276    iris      ncol     6      a 1500.0260 secs
#> 28:    278    iris      ncol     6      c  500.0261 secs
#> 29:    279    iris      ncol     6      d  500.0260 secs
#> 30:    296    iris      ncol    10      a 1500.0290 secs
#> 31:    320    iris      ncol    14      e  500.0257 secs
#> 32:    340    iris      ncol    18      e  500.0257 secs
#> 33:    347    iris      ncol    20      b 1500.0260 secs
#> 34:    363    iris      ncol    23      c  500.0257 secs
#> 35:    369    iris      ncol    24      d  500.0256 secs
#> 36:    373    iris      ncol    25      c  500.0258 secs
#> 37:    387    iris      ncol    28      b 1500.0257 secs
#> 38:    410    iris      ncol    32      e  500.0258 secs
#> 39:    421    iris      ncol    35      a 1500.0259 secs
#> 40:    436    iris      ncol    38      a 1500.0257 secs
#> 41:    444    iris      ncol    39      d  500.0291 secs
#> 42:    448    iris      ncol    40      c  500.0257 secs
#> 43:    456    iris      ncol    42      a 1500.0258 secs
#> 44:    459    iris      ncol    42      d  500.0263 secs
#> 45:    467    iris      ncol    44      b 1500.0260 secs
#> 46:    468    iris      ncol    44      c  500.0258 secs
#> 47:    475    iris      ncol    45      e  500.0258 secs
#> 48:    482    iris      ncol    47      b 1500.0258 secs
#> 49:    492    iris      ncol    49      b 1500.0258 secs
#> 50:    499    iris      ncol    50      d  500.0258 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 35m 18.1s
#>   Total    : 4d 03h 18m 39.4s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.2411
#>   2:      2    iris      nrow     1      b estimated 1089.1955
#>   3:      3    iris      nrow     1      c estimated  336.2328
#>   4:      4    iris      nrow     1      d estimated  315.8585
#>   5:      5    iris      nrow     1      e estimated  316.1425
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1386.9399
#> 497:    497    iris      ncol    50      b estimated 1393.8695
#> 498:    498    iris      ncol    50      c estimated  616.8833
#> 499:    499    iris      ncol    50      d  observed  500.0258
#> 500:    500    iris      ncol    50      e estimated  577.8755
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 35m 18.1s
#>   Parallel : 0d 08h 58m 16.2s
#>   Total    : 4d 03h 18m 39.4s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1424.2005
#>   2:    461 estimated 1420.8072
#>   3:    462 estimated 1417.8605
#>   4:    457 estimated 1417.8605
#>   5:    472 estimated 1417.4138
#>  ---                           
#> 446:    164 estimated  133.5459
#> 447:    185 estimated  133.4533
#> 448:    189 estimated  132.6134
#> 449:    174 estimated  131.1960
#> 450:    179 estimated  130.0493
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.2411    48
#>   2:      2 estimated 1089.1955    51
#>   3:      3 estimated  336.2328    45
#>   4:      4 estimated  315.8585    68
#>   5:      5 estimated  316.1425    31
#>  ---                                 
#> 446:    495 estimated  582.8101    15
#> 447:    496 estimated 1386.9399    18
#> 448:    497 estimated 1393.8695    13
#> 449:    498 estimated  616.8833     4
#> 450:    500 estimated  577.8755    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.2411    48
#>   2:      2 estimated 1089.1955    51
#>   3:      3 estimated  336.2328    45
#>   4:      4 estimated  315.8585    68
#>   5:      5 estimated  316.1425    31
#>  ---                                 
#> 446:    495 estimated  582.8101    15
#> 447:    496 estimated 1386.9399    18
#> 448:    497 estimated 1393.8695    13
#> 449:    498 estimated  616.8833     4
#> 450:    500 estimated  577.8755    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3488.801
#>  2:    51 3595.545
#>  3:    45 3522.582
#>  4:    68 3494.253
#>  5:    31 3599.519
#>  6:    49 3486.856
#>  7:    53 3595.692
#>  8:    69 3491.914
#>  9:    32 3598.565
#> 10:    52 3599.692
#> 11:    54 3585.522
#> 12:    70 3490.014
#> 13:    33 3594.442
#> 14:    55 3578.980
#> 15:    71 3488.240
#> 16:    67 3496.524
#> 17:    46 3524.857
#> 18:    50 3599.908
#> 19:    42 3571.047
#> 20:    64 3513.821
#> 21:    43 3567.366
#> 22:    65 3511.054
#> 23:    62 3520.203
#> 24:    38 3599.993
#> 25:    61 3528.697
#> 26:    60 3532.210
#> 27:    47 3494.932
#> 28:    39 3593.097
#> 29:    56 3566.934
#> 30:    36 3599.485
#> 31:    41 3580.596
#> 32:    59 3542.436
#> 33:    40 3583.450
#> 34:    57 3559.721
#> 35:    58 3547.040
#> 36:    44 3530.465
#> 37:    34 3599.708
#> 38:    35 3594.495
#> 39:    37 3599.828
#> 40:    63 3516.054
#> 41:    66 3507.274
#> 42:    27 3592.119
#> 43:    26 3584.968
#> 44:    28 3570.618
#> 45:    25 3599.472
#> 46:    29 3561.945
#> 47:    23 3599.600
#> 48:    75 3599.952
#> 49:    20 3519.502
#> 50:    74 3471.029
#> 51:     9 3587.244
#> 52:    12 3564.197
#> 53:    72 3499.856
#> 54:     8 3595.842
#> 55:     5 3599.386
#> 56:     6 3598.479
#> 57:     7 3599.022
#> 58:    11 3576.981
#> 59:    73 3484.027
#> 60:    80 3489.013
#> 61:    83 3599.990
#> 62:    82 3598.882
#> 63:    81 3473.447
#> 64:    79 3498.493
#> 65:    78 3505.242
#> 66:    76 3584.096
#> 67:    88 3559.898
#> 68:    91 2034.885
#> 69:    77 3525.221
#> 70:    90 3525.181
#> 71:    89 3549.219
#> 72:     4 3593.741
#> 73:    85 3588.145
#> 74:    87 3569.028
#> 75:    86 3578.083
#> 76:     1 3599.246
#> 77:    84 3597.269
#> 78:     2 3599.739
#> 79:     3 3599.478
#> 80:    10 3581.671
#> 81:    30 3557.633
#> 82:    18 3575.483
#> 83:    14 3598.665
#> 84:    22 3597.375
#> 85:    19 3570.977
#> 86:    17 3584.251
#> 87:    21 3599.107
#> 88:    13 3599.445
#> 89:    24 3596.530
#> 90:    16 3594.253
#> 91:    15 3598.374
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
#>   1:      1 estimated 1105.2411     2
#>   2:      2 estimated 1089.1955     7
#>   3:      3 estimated  336.2328    10
#>   4:      4 estimated  315.8585     9
#>   5:      5 estimated  316.1425     6
#>  ---                                 
#> 446:    495 estimated  582.8101     8
#> 447:    496 estimated 1386.9399     5
#> 448:    497 estimated 1393.8695     9
#> 449:    498 estimated  616.8833     6
#> 450:    500 estimated  577.8755     8
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     2 32214.62
#>  2:     7 32295.07
#>  3:    10 32214.78
#>  4:     9 32294.01
#>  5:     6 32219.59
#>  6:     8 32214.61
#>  7:     1 32296.21
#>  8:     3 32213.09
#>  9:     5 32278.21
#> 10:     4 32277.92
```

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
#> 499:    499    499 1796256413 1796256413 1796256913   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobef393677a00164f477861556a66a9ed4     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0247 secs
#>  2:     42    iris      nrow     9      b 1100.0246 secs
#>  3:     47    iris      nrow    10      b 1100.0286 secs
#>  4:     66    iris      nrow    14      a 1100.0244 secs
#>  5:     73    iris      nrow    15      c  100.0246 secs
#>  6:     75    iris      nrow    15      e  100.0243 secs
#>  7:     86    iris      nrow    18      a 1100.0238 secs
#>  8:    100    iris      nrow    20      e  100.0234 secs
#>  9:    101    iris      nrow    21      a 1100.0238 secs
#> 10:    103    iris      nrow    21      c  100.0243 secs
#> 11:    123    iris      nrow    25      c  100.0250 secs
#> 12:    125    iris      nrow    25      e  100.0238 secs
#> 13:    161    iris      nrow    33      a 1100.0234 secs
#> 14:    165    iris      nrow    33      e  100.0234 secs
#> 15:    169    iris      nrow    34      d  100.0241 secs
#> 16:    183    iris      nrow    37      c  100.0242 secs
#> 17:    184    iris      nrow    37      d  100.0246 secs
#> 18:    203    iris      nrow    41      c  100.0236 secs
#> 19:    207    iris      nrow    42      b 1100.0233 secs
#> 20:    209    iris      nrow    42      d  100.0276 secs
#> 21:    220    iris      nrow    44      e  100.0242 secs
#> 22:    227    iris      nrow    46      b 1100.0243 secs
#> 23:    229    iris      nrow    46      d  100.0239 secs
#> 24:    231    iris      nrow    47      a 1100.0234 secs
#> 25:    244    iris      nrow    49      d  100.0234 secs
#> 26:    260    iris      ncol     2      e  500.0242 secs
#> 27:    276    iris      ncol     6      a 1500.0242 secs
#> 28:    278    iris      ncol     6      c  500.0244 secs
#> 29:    279    iris      ncol     6      d  500.0235 secs
#> 30:    296    iris      ncol    10      a 1500.0232 secs
#> 31:    320    iris      ncol    14      e  500.0272 secs
#> 32:    340    iris      ncol    18      e  500.0241 secs
#> 33:    347    iris      ncol    20      b 1500.0245 secs
#> 34:    363    iris      ncol    23      c  500.0235 secs
#> 35:    369    iris      ncol    24      d  500.0234 secs
#> 36:    373    iris      ncol    25      c  500.0300 secs
#> 37:    387    iris      ncol    28      b 1500.0247 secs
#> 38:    410    iris      ncol    32      e  500.0249 secs
#> 39:    421    iris      ncol    35      a 1500.0236 secs
#> 40:    436    iris      ncol    38      a 1500.0234 secs
#> 41:    444    iris      ncol    39      d  500.0278 secs
#> 42:    448    iris      ncol    40      c  500.0241 secs
#> 43:    456    iris      ncol    42      a 1500.0244 secs
#> 44:    459    iris      ncol    42      d  500.0235 secs
#> 45:    467    iris      ncol    44      b 1500.0234 secs
#> 46:    468    iris      ncol    44      c  500.0290 secs
#> 47:    475    iris      ncol    45      e  500.0244 secs
#> 48:    482    iris      ncol    47      b 1500.0238 secs
#> 49:    492    iris      ncol    49      b 1500.0234 secs
#> 50:    499    iris      ncol    50      d  500.0282 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 35m 39.3s
#>   Total    : 4d 03h 19m 0.6s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6385
#>   2:      2    iris      nrow     1      b estimated 1089.5933
#>   3:      3    iris      nrow     1      c estimated  337.6712
#>   4:      4    iris      nrow     1      d estimated  317.6969
#>   5:      5    iris      nrow     1      e estimated  317.3674
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1386.9378
#> 497:    497    iris      ncol    50      b estimated 1393.4676
#> 498:    498    iris      ncol    50      c estimated  618.9236
#> 499:    499    iris      ncol    50      d  observed  500.0282
#> 500:    500    iris      ncol    50      e estimated  579.2752
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 35m 39.3s
#>   Parallel : 0d 08h 58m 14.7s
#>   Total    : 4d 03h 19m 0.6s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.3983
#>   2:    461 estimated 1421.0050
#>   3:    462 estimated 1417.9441
#>   4:    457 estimated 1417.9441
#>   5:    472 estimated 1415.8974
#>  ---                           
#> 446:    204 estimated  133.5858
#> 447:    185 estimated  133.2910
#> 448:    189 estimated  132.8693
#> 449:    174 estimated  131.8518
#> 450:    179 estimated  130.7052
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6385    48
#>   2:      2 estimated 1089.5933    51
#>   3:      3 estimated  337.6712    37
#>   4:      4 estimated  317.6969    33
#>   5:      5 estimated  317.3674    70
#>  ---                                 
#> 446:    495 estimated  585.0096    15
#> 447:    496 estimated 1386.9378    17
#> 448:    497 estimated 1393.4676    13
#> 449:    498 estimated  618.9236     4
#> 450:    500 estimated  579.2752    18
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6385    48
#>   2:      2 estimated 1089.5933    51
#>   3:      3 estimated  337.6712    37
#>   4:      4 estimated  317.6969    33
#>   5:      5 estimated  317.3674    70
#>  ---                                 
#> 446:    495 estimated  585.0096    15
#> 447:    496 estimated 1386.9378    17
#> 448:    497 estimated 1393.4676    13
#> 449:    498 estimated  618.9236     4
#> 450:    500 estimated  579.2752    18
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3487.564
#>  2:    51 3598.785
#>  3:    37 3594.950
#>  4:    33 3597.397
#>  5:    70 3493.762
#>  6:    49 3484.732
#>  7:    53 3596.322
#>  8:    67 3501.608
#>  9:    71 3491.492
#> 10:    52 3594.483
#> 11:    54 3587.954
#> 12:    68 3499.907
#> 13:    72 3488.778
#> 14:    55 3580.808
#> 15:    69 3496.228
#> 16:    73 3482.633
#> 17:    46 3520.796
#> 18:    50 3599.768
#> 19:    38 3596.432
#> 20:    63 3518.716
#> 21:    65 3514.581
#> 22:    43 3567.541
#> 23:    64 3516.335
#> 24:    66 3511.902
#> 25:    42 3576.826
#> 26:    36 3599.173
#> 27:    35 3599.934
#> 28:    47 3493.695
#> 29:    39 3595.330
#> 30:    56 3569.177
#> 31:    58 3550.095
#> 32:    41 3581.406
#> 33:    60 3538.606
#> 34:    61 3535.425
#> 35:    40 3585.524
#> 36:    57 3563.364
#> 37:    59 3546.096
#> 38:    44 3532.324
#> 39:    45 3531.053
#> 40:    62 3522.607
#> 41:    34 3599.751
#> 42:    27 3597.116
#> 43:    28 3572.987
#> 44:    25 3591.221
#> 45:    26 3598.529
#> 46:    23 3599.081
#> 47:    24 3598.605
#> 48:    75 3468.602
#> 49:    20 3519.266
#> 50:    74 3480.479
#> 51:     9 3587.624
#> 52:    31 3599.783
#> 53:     6 3595.414
#> 54:     8 3595.628
#> 55:    12 3563.325
#> 56:     5 3599.100
#> 57:     7 3597.664
#> 58:    32 3599.990
#> 59:    11 3575.865
#> 60:    81 3468.579
#> 61:    83 3594.339
#> 62:    76 3587.981
#> 63:    82 3599.883
#> 64:    79 3490.460
#> 65:    77 3520.711
#> 66:    87 3563.367
#> 67:    89 3546.909
#> 68:    91 2165.113
#> 69:    80 3478.421
#> 70:     2 3599.892
#> 71:    78 3503.208
#> 72:    88 3555.538
#> 73:    84 3587.561
#> 74:    90 3528.212
#> 75:    85 3581.129
#> 76:     3 3599.241
#> 77:    86 3572.783
#> 78:     1 3599.791
#> 79:     4 3599.386
#> 80:    10 3582.030
#> 81:    22 3598.000
#> 82:    18 3572.836
#> 83:    14 3596.269
#> 84:    21 3599.064
#> 85:    19 3569.388
#> 86:    17 3580.246
#> 87:    30 3552.224
#> 88:    13 3598.192
#> 89:    29 3567.035
#> 90:    16 3598.058
#> 91:    15 3599.340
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
#>   1:      1 estimated 1105.6385     1
#>   2:      2 estimated 1089.5933     1
#>   3:      3 estimated  337.6712     7
#>   4:      4 estimated  317.6969     6
#>   5:      5 estimated  317.3674     1
#>  ---                                 
#> 446:    495 estimated  585.0096     1
#> 447:    496 estimated 1386.9378     2
#> 448:    497 estimated 1393.4676     5
#> 449:    498 estimated  618.9236     9
#> 450:    500 estimated  579.2752    10
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32293.84
#>  2:     7 32217.48
#>  3:     6 32222.17
#>  4:     4 32218.05
#>  5:     8 32294.69
#>  6:     9 32218.55
#>  7:     5 32218.84
#>  8:     3 32280.68
#>  9:     2 32294.43
#> 10:    10 32280.58
```

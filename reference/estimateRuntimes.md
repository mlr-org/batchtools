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
#> 499:    499    499 1796574734 1796574734 1796575234   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job285ba173824093c65bba52fb64034d35     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0268 secs
#>  2:     42    iris      nrow     9      b 1100.0255 secs
#>  3:     47    iris      nrow    10      b 1100.0256 secs
#>  4:     66    iris      nrow    14      a 1100.0256 secs
#>  5:     73    iris      nrow    15      c  100.0255 secs
#>  6:     75    iris      nrow    15      e  100.0257 secs
#>  7:     86    iris      nrow    18      a 1100.0258 secs
#>  8:    100    iris      nrow    20      e  100.0289 secs
#>  9:    101    iris      nrow    21      a 1100.0255 secs
#> 10:    103    iris      nrow    21      c  100.0255 secs
#> 11:    123    iris      nrow    25      c  100.0258 secs
#> 12:    125    iris      nrow    25      e  100.0255 secs
#> 13:    161    iris      nrow    33      a 1100.0256 secs
#> 14:    165    iris      nrow    33      e  100.0297 secs
#> 15:    169    iris      nrow    34      d  100.0256 secs
#> 16:    183    iris      nrow    37      c  100.0261 secs
#> 17:    184    iris      nrow    37      d  100.0256 secs
#> 18:    203    iris      nrow    41      c  100.0256 secs
#> 19:    207    iris      nrow    42      b 1100.0257 secs
#> 20:    209    iris      nrow    42      d  100.0292 secs
#> 21:    220    iris      nrow    44      e  100.0258 secs
#> 22:    227    iris      nrow    46      b 1100.0257 secs
#> 23:    229    iris      nrow    46      d  100.0259 secs
#> 24:    231    iris      nrow    47      a 1100.0260 secs
#> 25:    244    iris      nrow    49      d  100.0259 secs
#> 26:    260    iris      ncol     2      e  500.0298 secs
#> 27:    276    iris      ncol     6      a 1500.0256 secs
#> 28:    278    iris      ncol     6      c  500.0257 secs
#> 29:    279    iris      ncol     6      d  500.0259 secs
#> 30:    296    iris      ncol    10      a 1500.0258 secs
#> 31:    320    iris      ncol    14      e  500.0257 secs
#> 32:    340    iris      ncol    18      e  500.0299 secs
#> 33:    347    iris      ncol    20      b 1500.0257 secs
#> 34:    363    iris      ncol    23      c  500.0257 secs
#> 35:    369    iris      ncol    24      d  500.0261 secs
#> 36:    373    iris      ncol    25      c  500.0259 secs
#> 37:    387    iris      ncol    28      b 1500.0259 secs
#> 38:    410    iris      ncol    32      e  500.0256 secs
#> 39:    421    iris      ncol    35      a 1500.0257 secs
#> 40:    436    iris      ncol    38      a 1500.0258 secs
#> 41:    444    iris      ncol    39      d  500.0257 secs
#> 42:    448    iris      ncol    40      c  500.0256 secs
#> 43:    456    iris      ncol    42      a 1500.0292 secs
#> 44:    459    iris      ncol    42      d  500.0261 secs
#> 45:    467    iris      ncol    44      b 1500.0256 secs
#> 46:    468    iris      ncol    44      c  500.0257 secs
#> 47:    475    iris      ncol    45      e  500.0259 secs
#> 48:    482    iris      ncol    47      b 1500.0296 secs
#> 49:    492    iris      ncol    49      b 1500.0256 secs
#> 50:    499    iris      ncol    50      d  500.0256 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 38m 27.1s
#>   Total    : 4d 03h 21m 48.4s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6398
#>   2:      2    iris      nrow     1      b estimated 1089.5942
#>   3:      3    iris      nrow     1      c estimated  337.5528
#>   4:      4    iris      nrow     1      d estimated  319.1921
#>   5:      5    iris      nrow     1      e estimated  318.6765
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1381.0658
#> 497:    497    iris      ncol    50      b estimated 1388.5154
#> 498:    498    iris      ncol    50      c estimated  617.8083
#> 499:    499    iris      ncol    50      d  observed  500.0256
#> 500:    500    iris      ncol    50      e estimated  578.8008
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 38m 27.1s
#>   Parallel : 0d 08h 58m 34.6s
#>   Total    : 4d 03h 21m 48.4s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.0429
#>   2:    461 estimated 1419.6496
#>   3:    472 estimated 1416.9761
#>   4:    462 estimated 1416.6628
#>   5:    457 estimated 1415.8627
#>  ---                           
#> 446:    185 estimated  132.7937
#> 447:    204 estimated  132.3632
#> 448:    189 estimated  132.3533
#> 449:    174 estimated  130.9359
#> 450:    179 estimated  129.7892
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6398    47
#>   2:      2 estimated 1089.5942    52
#>   3:      3 estimated  337.5528    55
#>   4:      4 estimated  319.1921    33
#>   5:      5 estimated  318.6765    70
#>  ---                                 
#> 446:    495 estimated  586.5354    14
#> 447:    496 estimated 1381.0658    21
#> 448:    497 estimated 1388.5154    16
#> 449:    498 estimated  617.8083     4
#> 450:    500 estimated  578.8008    19
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6398    47
#>   2:      2 estimated 1089.5942    52
#>   3:      3 estimated  337.5528    55
#>   4:      4 estimated  319.1921    33
#>   5:      5 estimated  318.6765    70
#>  ---                                 
#> 446:    495 estimated  586.5354    14
#> 447:    496 estimated 1381.0658    21
#> 448:    497 estimated 1388.5154    16
#> 449:    498 estimated  617.8083     4
#> 450:    500 estimated  578.8008    19
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3492.183
#>  2:    52 3597.084
#>  3:    55 3584.299
#>  4:    33 3596.538
#>  5:    70 3490.671
#>  6:    48 3488.175
#>  7:    56 3570.166
#>  8:    34 3593.758
#>  9:    71 3488.636
#> 10:    53 3595.042
#> 11:    57 3563.267
#> 12:    51 3599.982
#> 13:    72 3485.874
#> 14:    58 3552.125
#> 15:    69 3493.754
#> 16:    73 3478.946
#> 17:    46 3516.891
#> 18:    50 3599.801
#> 19:    38 3597.798
#> 20:    36 3594.791
#> 21:    39 3594.675
#> 22:    65 3513.210
#> 23:    43 3579.034
#> 24:    61 3530.447
#> 25:    63 3525.694
#> 26:    40 3598.599
#> 27:    37 3599.567
#> 28:    54 3589.524
#> 29:    49 3483.759
#> 30:    42 3583.625
#> 31:    60 3534.863
#> 32:    64 3524.034
#> 33:    41 3586.406
#> 34:    59 3543.021
#> 35:    62 3528.435
#> 36:    44 3544.753
#> 37:    35 3596.370
#> 38:    67 3507.048
#> 39:    45 3543.838
#> 40:    66 3507.863
#> 41:    68 3503.386
#> 42:    27 3598.401
#> 43:    25 3592.971
#> 44:    24 3599.811
#> 45:    28 3588.333
#> 46:    23 3599.510
#> 47:    29 3569.536
#> 48:    74 3473.860
#> 49:    75 3599.891
#> 50:    12 3565.700
#> 51:     9 3591.522
#> 52:    21 3515.176
#> 53:    20 3519.887
#> 54:     8 3595.305
#> 55:    11 3567.560
#> 56:     5 3594.985
#> 57:     6 3598.700
#> 58:    32 3599.711
#> 59:    10 3580.726
#> 60:    81 3479.707
#> 61:    83 3599.734
#> 62:    85 3590.340
#> 63:     4 3599.937
#> 64:    82 3598.668
#> 65:    84 3598.461
#> 66:    79 3500.106
#> 67:    80 3490.773
#> 68:    76 3590.330
#> 69:     3 3599.890
#> 70:    88 3558.766
#> 71:    91 2297.407
#> 72:    78 3506.256
#> 73:    90 3528.397
#> 74:    89 3548.595
#> 75:    77 3523.721
#> 76:    86 3579.352
#> 77:    87 3569.335
#> 78:     2 3599.480
#> 79:     7 3599.418
#> 80:    30 3564.396
#> 81:    18 3572.807
#> 82:    14 3596.775
#> 83:    31 3554.603
#> 84:    19 3569.953
#> 85:    15 3595.192
#> 86:    22 3597.663
#> 87:    13 3599.599
#> 88:    26 3588.638
#> 89:    17 3588.187
#> 90:    16 3598.839
#> 91:     1 3472.260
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
#>   1:      1 estimated 1105.6398     8
#>   2:      2 estimated 1089.5942    10
#>   3:      3 estimated  337.5528     8
#>   4:      4 estimated  319.1921     5
#>   5:      5 estimated  318.6765     3
#>  ---                                 
#> 446:    495 estimated  586.5354     1
#> 447:    496 estimated 1381.0658     5
#> 448:    497 estimated 1388.5154     2
#> 449:    498 estimated  617.8083     8
#> 450:    500 estimated  578.8008     2
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     8 32314.62
#>  2:    10 32236.36
#>  3:     5 32237.75
#>  4:     3 32295.99
#>  5:     7 32312.40
#>  6:     1 32296.34
#>  7:     2 32313.27
#>  8:     6 32233.41
#>  9:     4 32233.44
#> 10:     9 32233.51
```

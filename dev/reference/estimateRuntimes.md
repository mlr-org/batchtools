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
#> 499:    499    499 1797860567 1797860567 1797861067   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job241b6087d31743e79de19ad0e7e950db     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0263 secs
#>  2:     42    iris      nrow     9      b 1100.0227 secs
#>  3:     47    iris      nrow    10      b 1100.0228 secs
#>  4:     66    iris      nrow    14      a 1100.0228 secs
#>  5:     73    iris      nrow    15      c  100.0228 secs
#>  6:     75    iris      nrow    15      e  100.0221 secs
#>  7:     86    iris      nrow    18      a 1100.0263 secs
#>  8:    100    iris      nrow    20      e  100.0232 secs
#>  9:    101    iris      nrow    21      a 1100.0230 secs
#> 10:    103    iris      nrow    21      c  100.0230 secs
#> 11:    123    iris      nrow    25      c  100.0227 secs
#> 12:    125    iris      nrow    25      e  100.0230 secs
#> 13:    161    iris      nrow    33      a 1100.0268 secs
#> 14:    165    iris      nrow    33      e  100.0232 secs
#> 15:    169    iris      nrow    34      d  100.0229 secs
#> 16:    183    iris      nrow    37      c  100.0233 secs
#> 17:    184    iris      nrow    37      d  100.0224 secs
#> 18:    203    iris      nrow    41      c  100.0273 secs
#> 19:    207    iris      nrow    42      b 1100.0225 secs
#> 20:    209    iris      nrow    42      d  100.0226 secs
#> 21:    220    iris      nrow    44      e  100.0223 secs
#> 22:    227    iris      nrow    46      b 1100.0223 secs
#> 23:    229    iris      nrow    46      d  100.0252 secs
#> 24:    231    iris      nrow    47      a 1100.0228 secs
#> 25:    244    iris      nrow    49      d  100.0223 secs
#> 26:    260    iris      ncol     2      e  500.0219 secs
#> 27:    276    iris      ncol     6      a 1500.0223 secs
#> 28:    278    iris      ncol     6      c  500.0264 secs
#> 29:    279    iris      ncol     6      d  500.0237 secs
#> 30:    296    iris      ncol    10      a 1500.0228 secs
#> 31:    320    iris      ncol    14      e  500.0226 secs
#> 32:    340    iris      ncol    18      e  500.0260 secs
#> 33:    347    iris      ncol    20      b 1500.0228 secs
#> 34:    363    iris      ncol    23      c  500.0219 secs
#> 35:    369    iris      ncol    24      d  500.0220 secs
#> 36:    373    iris      ncol    25      c  500.0217 secs
#> 37:    387    iris      ncol    28      b 1500.0224 secs
#> 38:    410    iris      ncol    32      e  500.0221 secs
#> 39:    421    iris      ncol    35      a 1500.0222 secs
#> 40:    436    iris      ncol    38      a 1500.0218 secs
#> 41:    444    iris      ncol    39      d  500.0225 secs
#> 42:    448    iris      ncol    40      c  500.0218 secs
#> 43:    456    iris      ncol    42      a 1500.0221 secs
#> 44:    459    iris      ncol    42      d  500.0254 secs
#> 45:    467    iris      ncol    44      b 1500.0229 secs
#> 46:    468    iris      ncol    44      c  500.0223 secs
#> 47:    475    iris      ncol    45      e  500.0222 secs
#> 48:    482    iris      ncol    47      b 1500.0244 secs
#> 49:    492    iris      ncol    49      b 1500.0227 secs
#> 50:    499    iris      ncol    50      d  500.0221 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 37m 14.7s
#>   Total    : 4d 03h 20m 35.8s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1103.4778
#>   2:      2    iris      nrow     1      b estimated 1087.2720
#>   3:      3    iris      nrow     1      c estimated  338.2301
#>   4:      4    iris      nrow     1      d estimated  318.6555
#>   5:      5    iris      nrow     1      e estimated  317.2061
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1385.9417
#> 497:    497    iris      ncol    50      b estimated 1393.0317
#> 498:    498    iris      ncol    50      c estimated  618.6050
#> 499:    499    iris      ncol    50      d  observed  500.0221
#> 500:    500    iris      ncol    50      e estimated  578.3973
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 37m 14.7s
#>   Parallel : 0d 08h 58m 24.4s
#>   Total    : 4d 03h 20m 35.8s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.1220
#>   2:    461 estimated 1420.7285
#>   3:    462 estimated 1416.8279
#>   4:    457 estimated 1416.0279
#>   5:    472 estimated 1415.7814
#>  ---                           
#> 446:    189 estimated  133.0279
#> 447:    185 estimated  132.8900
#> 448:    204 estimated  132.2781
#> 449:    174 estimated  131.6105
#> 450:    179 estimated  130.4638
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4778    48
#>   2:      2 estimated 1087.2720    52
#>   3:      3 estimated  338.2301    53
#>   4:      4 estimated  318.6555    34
#>   5:      5 estimated  317.2061    71
#>  ---                                 
#> 446:    495 estimated  584.9319    14
#> 447:    496 estimated 1385.9417    19
#> 448:    497 estimated 1393.0317    13
#> 449:    498 estimated  618.6050     4
#> 450:    500 estimated  578.3973    19
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1103.4778    48
#>   2:      2 estimated 1087.2720    52
#>   3:      3 estimated  338.2301    53
#>   4:      4 estimated  318.6555    34
#>   5:      5 estimated  317.2061    71
#>  ---                                 
#> 446:    495 estimated  584.9319    14
#> 447:    496 estimated 1385.9417    19
#> 448:    497 estimated 1393.0317    13
#> 449:    498 estimated  618.6050     4
#> 450:    500 estimated  578.3973    19
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3482.908
#>  2:    52 3597.038
#>  3:    53 3599.028
#>  4:    34 3595.748
#>  5:    71 3491.276
#>  6:    49 3471.644
#>  7:    54 3588.404
#>  8:    68 3500.036
#>  9:    72 3488.769
#> 10:    55 3585.453
#> 11:    69 3497.133
#> 12:    73 3482.409
#> 13:    56 3576.574
#> 14:    70 3494.245
#> 15:    74 3475.616
#> 16:    46 3516.438
#> 17:    50 3598.253
#> 18:    38 3599.724
#> 19:    64 3513.784
#> 20:    51 3599.807
#> 21:    43 3570.084
#> 22:    65 3512.241
#> 23:    67 3507.102
#> 24:    42 3579.885
#> 25:    36 3599.930
#> 26:    61 3532.646
#> 27:    47 3493.454
#> 28:    39 3598.661
#> 29:    37 3599.937
#> 30:    58 3548.213
#> 31:    41 3587.499
#> 32:    57 3564.516
#> 33:    60 3536.983
#> 34:    40 3593.213
#> 35:    59 3542.934
#> 36:    44 3535.507
#> 37:    35 3596.324
#> 38:    62 3521.161
#> 39:    45 3534.698
#> 40:    63 3516.296
#> 41:    66 3509.899
#> 42:    28 3597.553
#> 43:    25 3594.339
#> 44:    26 3592.380
#> 45:    27 3599.743
#> 46:    30 3570.726
#> 47:    29 3573.524
#> 48:    75 3469.498
#> 49:    12 3563.301
#> 50:     8 3592.291
#> 51:    21 3518.851
#> 52:    20 3522.592
#> 53:     7 3595.135
#> 54:    11 3564.987
#> 55:     5 3592.406
#> 56:    10 3580.020
#> 57:    33 3597.983
#> 58:     6 3599.271
#> 59:    32 3599.868
#> 60:    81 3476.696
#> 61:    83 3599.559
#> 62:    84 3593.567
#> 63:     4 3599.942
#> 64:    82 3599.090
#> 65:    80 3486.055
#> 66:    79 3497.757
#> 67:    87 3565.488
#> 68:    89 3545.492
#> 69:    91 2307.423
#> 70:    78 3508.722
#> 71:    88 3554.784
#> 72:    77 3523.181
#> 73:    86 3572.998
#> 74:    85 3580.393
#> 75:    90 3524.754
#> 76:     3 3599.682
#> 77:     1 3599.678
#> 78:     2 3599.873
#> 79:    76 3592.053
#> 80:     9 3586.688
#> 81:    23 3594.628
#> 82:    18 3575.047
#> 83:    14 3595.224
#> 84:    22 3597.305
#> 85:    19 3571.606
#> 86:    17 3583.807
#> 87:    31 3552.021
#> 88:    13 3598.334
#> 89:    24 3598.804
#> 90:    15 3597.946
#> 91:    16 3596.145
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
#>   1:      1 estimated 1103.4778     3
#>   2:      2 estimated 1087.2720     5
#>   3:      3 estimated  338.2301     4
#>   4:      4 estimated  318.6555    10
#>   5:      5 estimated  317.2061     2
#>  ---                                 
#> 446:    495 estimated  584.9319     4
#> 447:    496 estimated 1385.9417    10
#> 448:    497 estimated 1393.0317     9
#> 449:    498 estimated  618.6050     1
#> 450:    500 estimated  578.3973     7
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     3 32226.34
#>  2:     5 32225.82
#>  3:     4 32231.05
#>  4:    10 32233.00
#>  5:     2 32288.59
#>  6:     8 32304.18
#>  7:     7 32229.47
#>  8:     9 32303.20
#>  9:     1 32288.60
#> 10:     6 32304.42
```

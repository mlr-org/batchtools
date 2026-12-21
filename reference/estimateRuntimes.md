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
element of the list named “model” contains the fitted random forest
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
#> 499:    499    499 1797860400 1797860400 1797860900   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job760c6e8bedfb7aa3ee19b8ac19b5f3bc     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0252 secs
#>  2:     42    iris      nrow     9      b 1100.0253 secs
#>  3:     47    iris      nrow    10      b 1100.0252 secs
#>  4:     66    iris      nrow    14      a 1100.0253 secs
#>  5:     73    iris      nrow    15      c  100.0282 secs
#>  6:     75    iris      nrow    15      e  100.0251 secs
#>  7:     86    iris      nrow    18      a 1100.0251 secs
#>  8:    100    iris      nrow    20      e  100.0249 secs
#>  9:    101    iris      nrow    21      a 1100.0250 secs
#> 10:    103    iris      nrow    21      c  100.0252 secs
#> 11:    123    iris      nrow    25      c  100.0277 secs
#> 12:    125    iris      nrow    25      e  100.0249 secs
#> 13:    161    iris      nrow    33      a 1100.0251 secs
#> 14:    165    iris      nrow    33      e  100.0250 secs
#> 15:    169    iris      nrow    34      d  100.0252 secs
#> 16:    183    iris      nrow    37      c  100.0249 secs
#> 17:    184    iris      nrow    37      d  100.0257 secs
#> 18:    203    iris      nrow    41      c  100.0255 secs
#> 19:    207    iris      nrow    42      b 1100.0249 secs
#> 20:    209    iris      nrow    42      d  100.0248 secs
#> 21:    220    iris      nrow    44      e  100.0248 secs
#> 22:    227    iris      nrow    46      b 1100.0290 secs
#> 23:    229    iris      nrow    46      d  100.0250 secs
#> 24:    231    iris      nrow    47      a 1100.0254 secs
#> 25:    244    iris      nrow    49      d  100.0249 secs
#> 26:    260    iris      ncol     2      e  500.0249 secs
#> 27:    276    iris      ncol     6      a 1500.0280 secs
#> 28:    278    iris      ncol     6      c  500.0251 secs
#> 29:    279    iris      ncol     6      d  500.0253 secs
#> 30:    296    iris      ncol    10      a 1500.0249 secs
#> 31:    320    iris      ncol    14      e  500.0247 secs
#> 32:    340    iris      ncol    18      e  500.0282 secs
#> 33:    347    iris      ncol    20      b 1500.0250 secs
#> 34:    363    iris      ncol    23      c  500.0251 secs
#> 35:    369    iris      ncol    24      d  500.0248 secs
#> 36:    373    iris      ncol    25      c  500.0248 secs
#> 37:    387    iris      ncol    28      b 1500.0280 secs
#> 38:    410    iris      ncol    32      e  500.0252 secs
#> 39:    421    iris      ncol    35      a 1500.0250 secs
#> 40:    436    iris      ncol    38      a 1500.0247 secs
#> 41:    444    iris      ncol    39      d  500.0281 secs
#> 42:    448    iris      ncol    40      c  500.0250 secs
#> 43:    456    iris      ncol    42      a 1500.0249 secs
#> 44:    459    iris      ncol    42      d  500.0247 secs
#> 45:    467    iris      ncol    44      b 1500.0278 secs
#> 46:    468    iris      ncol    44      c  500.0251 secs
#> 47:    475    iris      ncol    45      e  500.0250 secs
#> 48:    482    iris      ncol    47      b 1500.0248 secs
#> 49:    492    iris      ncol    49      b 1500.0279 secs
#> 50:    499    iris      ncol    50      d  500.0252 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 36m 22.1s
#>   Total    : 4d 03h 19m 43.4s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6393
#>   2:      2    iris      nrow     1      b estimated 1089.5937
#>   3:      3    iris      nrow     1      c estimated  338.5926
#>   4:      4    iris      nrow     1      d estimated  318.7913
#>   5:      5    iris      nrow     1      e estimated  317.9018
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.5448
#> 497:    497    iris      ncol    50      b estimated 1394.2752
#> 498:    498    iris      ncol    50      c estimated  617.8477
#> 499:    499    iris      ncol    50      d  observed  500.0252
#> 500:    500    iris      ncol    50      e estimated  578.9999
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.3s
#>   Remaining: 3d 17h 36m 22.1s
#>   Parallel : 0d 08h 58m 21.5s
#>   Total    : 4d 03h 19m 43.4s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1425.1251
#>   2:    461 estimated 1421.7316
#>   3:    472 estimated 1418.9392
#>   4:    462 estimated 1418.7857
#>   5:    457 estimated 1418.7857
#>  ---                           
#> 446:    185 estimated  133.4522
#> 447:    204 estimated  133.1998
#> 448:    189 estimated  133.1902
#> 449:    174 estimated  131.3727
#> 450:    179 estimated  130.2261
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6393    48
#>   2:      2 estimated 1089.5937    51
#>   3:      3 estimated  338.5926    37
#>   4:      4 estimated  318.7913    32
#>   5:      5 estimated  317.9018    69
#>  ---                                 
#> 446:    495 estimated  584.7345    15
#> 447:    496 estimated 1387.5448    17
#> 448:    497 estimated 1394.2752    13
#> 449:    498 estimated  617.8477     4
#> 450:    500 estimated  578.9999    17
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6393    48
#>   2:      2 estimated 1089.5937    51
#>   3:      3 estimated  338.5926    37
#>   4:      4 estimated  318.7913    32
#>   5:      5 estimated  317.9018    69
#>  ---                                 
#> 446:    495 estimated  584.7345    15
#> 447:    496 estimated 1387.5448    17
#> 448:    497 estimated 1394.2752    13
#> 449:    498 estimated  617.8477     4
#> 450:    500 estimated  578.9999    17
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3489.060
#>  2:    51 3598.692
#>  3:    37 3599.603
#>  4:    32 3597.983
#>  5:    69 3493.068
#>  6:    49 3487.932
#>  7:    53 3598.890
#>  8:    33 3596.992
#>  9:    70 3491.509
#> 10:    52 3594.755
#> 11:    54 3588.477
#> 12:    34 3593.878
#> 13:    71 3489.686
#> 14:    55 3581.615
#> 15:    68 3495.543
#> 16:    72 3483.434
#> 17:    46 3522.133
#> 18:    50 3598.778
#> 19:    38 3598.249
#> 20:    66 3508.371
#> 21:    43 3564.259
#> 22:    64 3516.348
#> 23:    67 3506.048
#> 24:    42 3573.545
#> 25:    62 3529.849
#> 26:    63 3525.788
#> 27:    47 3495.857
#> 28:    39 3597.072
#> 29:    56 3569.943
#> 30:    59 3545.789
#> 31:    41 3578.084
#> 32:    58 3549.604
#> 33:    61 3532.563
#> 34:    40 3582.259
#> 35:    57 3562.621
#> 36:    60 3536.014
#> 37:    44 3528.102
#> 38:    35 3596.978
#> 39:    36 3595.955
#> 40:    45 3527.302
#> 41:    65 3513.292
#> 42:    27 3597.205
#> 43:    25 3593.935
#> 44:    26 3589.995
#> 45:    28 3586.299
#> 46:    24 3598.286
#> 47:    29 3570.394
#> 48:    75 3599.895
#> 49:    20 3521.952
#> 50:    74 3470.311
#> 51:     9 3593.492
#> 52:    21 3515.866
#> 53:    12 3566.960
#> 54:     8 3598.544
#> 55:     5 3599.876
#> 56:     6 3598.819
#> 57:     7 3598.763
#> 58:    11 3577.126
#> 59:    81 3470.765
#> 60:    83 3597.274
#> 61:    82 3599.725
#> 62:    73 3484.981
#> 63:    79 3489.336
#> 64:     4 3597.515
#> 65:    86 3571.627
#> 66:    91 2300.420
#> 67:    77 3516.993
#> 68:    90 3532.909
#> 69:    88 3556.189
#> 70:     2 3599.748
#> 71:    76 3583.676
#> 72:    89 3547.271
#> 73:    84 3588.899
#> 74:    78 3501.160
#> 75:    85 3580.384
#> 76:    80 3476.513
#> 77:    87 3564.235
#> 78:     3 3599.855
#> 79:    10 3585.274
#> 80:    23 3596.160
#> 81:    13 3599.320
#> 82:    15 3597.270
#> 83:    22 3599.147
#> 84:    19 3572.451
#> 85:    14 3599.650
#> 86:    31 3549.200
#> 87:    16 3591.610
#> 88:    30 3567.953
#> 89:    17 3591.653
#> 90:    18 3587.659
#> 91:     1 3471.663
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
#>   1:      1 estimated 1105.6393     9
#>   2:      2 estimated 1089.5937     1
#>   3:      3 estimated  338.5926     9
#>   4:      4 estimated  318.7913     1
#>   5:      5 estimated  317.9018     2
#>  ---                                 
#> 446:    495 estimated  584.7345     9
#> 447:    496 estimated 1387.5448     2
#> 448:    497 estimated 1394.2752     8
#> 449:    498 estimated  617.8477     1
#> 450:    500 estimated  578.9999     1
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     9 32222.03
#>  2:     1 32225.86
#>  3:     2 32282.95
#>  4:     8 32282.79
#>  5:     6 32222.11
#>  6:     7 32222.67
#>  7:     4 32301.54
#>  8:    10 32221.64
#>  9:     3 32300.16
#> 10:     5 32300.37
```

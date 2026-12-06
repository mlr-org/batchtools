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
#> 499:    499    499 1796576906 1796576906 1796577406   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job04ec0aee2cefb405f315a1d81c2464ca     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0236 secs
#>  2:     42    iris      nrow     9      b 1100.0235 secs
#>  3:     47    iris      nrow    10      b 1100.0236 secs
#>  4:     66    iris      nrow    14      a 1100.0236 secs
#>  5:     73    iris      nrow    15      c  100.0236 secs
#>  6:     75    iris      nrow    15      e  100.0237 secs
#>  7:     86    iris      nrow    18      a 1100.0237 secs
#>  8:    100    iris      nrow    20      e  100.0257 secs
#>  9:    101    iris      nrow    21      a 1100.0235 secs
#> 10:    103    iris      nrow    21      c  100.0235 secs
#> 11:    123    iris      nrow    25      c  100.0236 secs
#> 12:    125    iris      nrow    25      e  100.0235 secs
#> 13:    161    iris      nrow    33      a 1100.0237 secs
#> 14:    165    iris      nrow    33      e  100.0269 secs
#> 15:    169    iris      nrow    34      d  100.0234 secs
#> 16:    183    iris      nrow    37      c  100.0236 secs
#> 17:    184    iris      nrow    37      d  100.0236 secs
#> 18:    203    iris      nrow    41      c  100.0235 secs
#> 19:    207    iris      nrow    42      b 1100.0236 secs
#> 20:    209    iris      nrow    42      d  100.0256 secs
#> 21:    220    iris      nrow    44      e  100.0235 secs
#> 22:    227    iris      nrow    46      b 1100.0236 secs
#> 23:    229    iris      nrow    46      d  100.0236 secs
#> 24:    231    iris      nrow    47      a 1100.0236 secs
#> 25:    244    iris      nrow    49      d  100.0236 secs
#> 26:    260    iris      ncol     2      e  500.0236 secs
#> 27:    276    iris      ncol     6      a 1500.0237 secs
#> 28:    278    iris      ncol     6      c  500.0235 secs
#> 29:    279    iris      ncol     6      d  500.0235 secs
#> 30:    296    iris      ncol    10      a 1500.0235 secs
#> 31:    320    iris      ncol    14      e  500.0258 secs
#> 32:    340    iris      ncol    18      e  500.0236 secs
#> 33:    347    iris      ncol    20      b 1500.0236 secs
#> 34:    363    iris      ncol    23      c  500.0236 secs
#> 35:    369    iris      ncol    24      d  500.0236 secs
#> 36:    373    iris      ncol    25      c  500.0260 secs
#> 37:    387    iris      ncol    28      b 1500.0236 secs
#> 38:    410    iris      ncol    32      e  500.0236 secs
#> 39:    421    iris      ncol    35      a 1500.0235 secs
#> 40:    436    iris      ncol    38      a 1500.0236 secs
#> 41:    444    iris      ncol    39      d  500.0260 secs
#> 42:    448    iris      ncol    40      c  500.0235 secs
#> 43:    456    iris      ncol    42      a 1500.0234 secs
#> 44:    459    iris      ncol    42      d  500.0235 secs
#> 45:    467    iris      ncol    44      b 1500.0235 secs
#> 46:    468    iris      ncol    44      c  500.0262 secs
#> 47:    475    iris      ncol    45      e  500.0235 secs
#> 48:    482    iris      ncol    47      b 1500.0236 secs
#> 49:    492    iris      ncol    49      b 1500.0236 secs
#> 50:    499    iris      ncol    50      d  500.0265 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 34m 25.8s
#>   Total    : 4d 03h 17m 47.0s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.4774
#>   2:      2    iris      nrow     1      b estimated 1089.4317
#>   3:      3    iris      nrow     1      c estimated  335.7904
#>   4:      4    iris      nrow     1      d estimated  315.6962
#>   5:      5    iris      nrow     1      e estimated  315.2339
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.6175
#> 497:    497    iris      ncol    50      b estimated 1394.7073
#> 498:    498    iris      ncol    50      c estimated  617.7223
#> 499:    499    iris      ncol    50      d  observed  500.0265
#> 500:    500    iris      ncol    50      e estimated  578.2076
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 34m 25.8s
#>   Parallel : 0d 08h 58m 8.6s
#>   Total    : 4d 03h 17m 47.0s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1421.9980
#>   2:    461 estimated 1420.6046
#>   3:    462 estimated 1417.4581
#>   4:    457 estimated 1417.4581
#>   5:    472 estimated 1415.5714
#>  ---                           
#> 446:    185 estimated  132.9247
#> 447:    204 estimated  132.5900
#> 448:    194 estimated  132.1402
#> 449:    174 estimated  131.3513
#> 450:    179 estimated  130.2046
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.4774    48
#>   2:      2 estimated 1089.4317    51
#>   3:      3 estimated  335.7904    37
#>   4:      4 estimated  315.6962    32
#>   5:      5 estimated  315.2339    69
#>  ---                                 
#> 446:    495 estimated  583.9420    15
#> 447:    496 estimated 1387.6175    17
#> 448:    497 estimated 1394.7073    13
#> 449:    498 estimated  617.7223     4
#> 450:    500 estimated  578.2076    18
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.4774    48
#>   2:      2 estimated 1089.4317    51
#>   3:      3 estimated  335.7904    37
#>   4:      4 estimated  315.6962    32
#>   5:      5 estimated  315.2339    69
#>  ---                                 
#> 446:    495 estimated  583.9420    15
#> 447:    496 estimated 1387.6175    17
#> 448:    497 estimated 1394.7073    13
#> 449:    498 estimated  617.7223     4
#> 450:    500 estimated  578.2076    18
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3486.973
#>  2:    51 3596.297
#>  3:    37 3598.512
#>  4:    32 3599.244
#>  5:    69 3494.820
#>  6:    49 3485.685
#>  7:    53 3596.400
#>  8:    33 3596.162
#>  9:    70 3492.086
#> 10:    52 3599.669
#> 11:    54 3584.884
#> 12:    67 3498.070
#> 13:    71 3489.103
#> 14:    55 3577.457
#> 15:    68 3496.105
#> 16:    72 3485.258
#> 17:    46 3519.513
#> 18:    50 3599.808
#> 19:    38 3597.600
#> 20:    62 3518.453
#> 21:    65 3512.011
#> 22:    43 3561.033
#> 23:    63 3516.133
#> 24:    66 3508.244
#> 25:    42 3570.833
#> 26:    35 3599.618
#> 27:    60 3533.302
#> 28:    47 3493.557
#> 29:    39 3596.584
#> 30:    56 3566.470
#> 31:    36 3599.894
#> 32:    41 3576.022
#> 33:    58 3545.210
#> 34:    59 3538.512
#> 35:    40 3581.892
#> 36:    57 3559.104
#> 37:    44 3525.817
#> 38:    61 3522.080
#> 39:    45 3524.820
#> 40:    34 3599.788
#> 41:    64 3514.253
#> 42:    27 3598.591
#> 43:    24 3599.797
#> 44:    25 3591.642
#> 45:    28 3585.974
#> 46:    29 3565.770
#> 47:    26 3586.832
#> 48:    74 3475.368
#> 49:    75 3599.820
#> 50:    30 3472.354
#> 51:     9 3587.528
#> 52:    31 3599.171
#> 53:     6 3593.095
#> 54:     8 3594.493
#> 55:    12 3561.018
#> 56:     5 3596.952
#> 57:    10 3576.673
#> 58:    11 3574.283
#> 59:    80 3484.884
#> 60:    84 3596.598
#> 61:    81 3476.801
#> 62:    83 3599.582
#> 63:    73 3491.763
#> 64:     4 3599.572
#> 65:    78 3510.855
#> 66:    79 3496.646
#> 67:    76 3576.377
#> 68:    87 3567.715
#> 69:    91 2160.934
#> 70:    90 3526.347
#> 71:    89 3550.034
#> 72:    77 3523.757
#> 73:     3 3598.898
#> 74:    88 3559.021
#> 75:    85 3585.699
#> 76:    86 3580.038
#> 77:    82 3469.986
#> 78:     1 3599.674
#> 79:     2 3599.757
#> 80:     7 3598.991
#> 81:    22 3597.379
#> 82:    18 3571.610
#> 83:    16 3587.531
#> 84:    21 3598.382
#> 85:    19 3567.448
#> 86:    13 3599.398
#> 87:    20 3599.391
#> 88:    17 3577.108
#> 89:    23 3599.325
#> 90:    15 3597.978
#> 91:    14 3599.717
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
#>   1:      1 estimated 1105.4774     4
#>   2:      2 estimated 1089.4317     4
#>   3:      3 estimated  335.7904     5
#>   4:      4 estimated  315.6962     2
#>   5:      5 estimated  315.2339     4
#>  ---                                 
#> 446:    495 estimated  583.9420     2
#> 447:    496 estimated 1387.6175     1
#> 448:    497 estimated 1394.7073     2
#> 449:    498 estimated  617.7223     7
#> 450:    500 estimated  578.2076     8
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     4 32274.82
#>  2:     5 32208.72
#>  3:     2 32214.88
#>  4:     9 32209.89
#>  5:     8 32209.05
#>  6:     3 32209.94
#>  7:    10 32287.51
#>  8:     6 32287.55
#>  9:     1 32274.88
#> 10:     7 32288.60
```

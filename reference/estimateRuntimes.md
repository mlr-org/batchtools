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
#> 499:    499    499 1796578813 1796578813 1796579313   <NA>       NA           1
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
#> 499: cfInteractive     <NA> joba7318d37ee128dbb381410811530e00a     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0231 secs
#>  2:     42    iris      nrow     9      b 1100.0219 secs
#>  3:     47    iris      nrow    10      b 1100.0215 secs
#>  4:     66    iris      nrow    14      a 1100.0216 secs
#>  5:     73    iris      nrow    15      c  100.0217 secs
#>  6:     75    iris      nrow    15      e  100.0215 secs
#>  7:     86    iris      nrow    18      a 1100.0216 secs
#>  8:    100    iris      nrow    20      e  100.0246 secs
#>  9:    101    iris      nrow    21      a 1100.0211 secs
#> 10:    103    iris      nrow    21      c  100.0217 secs
#> 11:    123    iris      nrow    25      c  100.0220 secs
#> 12:    125    iris      nrow    25      e  100.0217 secs
#> 13:    161    iris      nrow    33      a 1100.0217 secs
#> 14:    165    iris      nrow    33      e  100.0262 secs
#> 15:    169    iris      nrow    34      d  100.0213 secs
#> 16:    183    iris      nrow    37      c  100.0210 secs
#> 17:    184    iris      nrow    37      d  100.0220 secs
#> 18:    203    iris      nrow    41      c  100.0221 secs
#> 19:    207    iris      nrow    42      b 1100.0218 secs
#> 20:    209    iris      nrow    42      d  100.0251 secs
#> 21:    220    iris      nrow    44      e  100.0216 secs
#> 22:    227    iris      nrow    46      b 1100.0217 secs
#> 23:    229    iris      nrow    46      d  100.0236 secs
#> 24:    231    iris      nrow    47      a 1100.0213 secs
#> 25:    244    iris      nrow    49      d  100.0215 secs
#> 26:    260    iris      ncol     2      e  500.0214 secs
#> 27:    276    iris      ncol     6      a 1500.0211 secs
#> 28:    278    iris      ncol     6      c  500.0213 secs
#> 29:    279    iris      ncol     6      d  500.0215 secs
#> 30:    296    iris      ncol    10      a 1500.0214 secs
#> 31:    320    iris      ncol    14      e  500.0249 secs
#> 32:    340    iris      ncol    18      e  500.0217 secs
#> 33:    347    iris      ncol    20      b 1500.0222 secs
#> 34:    363    iris      ncol    23      c  500.0222 secs
#> 35:    369    iris      ncol    24      d  500.0223 secs
#> 36:    373    iris      ncol    25      c  500.0257 secs
#> 37:    387    iris      ncol    28      b 1500.0217 secs
#> 38:    410    iris      ncol    32      e  500.0216 secs
#> 39:    421    iris      ncol    35      a 1500.0220 secs
#> 40:    436    iris      ncol    38      a 1500.0222 secs
#> 41:    444    iris      ncol    39      d  500.0263 secs
#> 42:    448    iris      ncol    40      c  500.0220 secs
#> 43:    456    iris      ncol    42      a 1500.0234 secs
#> 44:    459    iris      ncol    42      d  500.0231 secs
#> 45:    467    iris      ncol    44      b 1500.0229 secs
#> 46:    468    iris      ncol    44      c  500.0252 secs
#> 47:    475    iris      ncol    45      e  500.0212 secs
#> 48:    482    iris      ncol    47      b 1500.0212 secs
#> 49:    492    iris      ncol    49      b 1500.0214 secs
#> 50:    499    iris      ncol    50      d  500.0250 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.1s
#>   Remaining: 3d 17h 34m 55.2s
#>   Total    : 4d 03h 18m 16.4s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1104.0356
#>   2:      2    iris      nrow     1      b estimated 1087.9902
#>   3:      3    iris      nrow     1      c estimated  335.7886
#>   4:      4    iris      nrow     1      d estimated  316.2279
#>   5:      5    iris      nrow     1      e estimated  316.0322
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.1359
#> 497:    497    iris      ncol    50      b estimated 1393.4655
#> 498:    498    iris      ncol    50      c estimated  615.7208
#> 499:    499    iris      ncol    50      d  observed  500.0250
#> 500:    500    iris      ncol    50      e estimated  576.2057
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.1s
#>   Remaining: 3d 17h 34m 55.2s
#>   Parallel : 0d 08h 58m 10.7s
#>   Total    : 4d 03h 18m 16.4s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.5968
#>   2:    461 estimated 1421.2035
#>   3:    457 estimated 1417.2167
#>   4:    462 estimated 1417.2167
#>   5:    472 estimated 1415.2100
#>  ---                           
#> 446:    204 estimated  134.2708
#> 447:    164 estimated  133.8224
#> 448:    185 estimated  133.4231
#> 449:    174 estimated  131.4720
#> 450:    179 estimated  130.3253
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.0356    48
#>   2:      2 estimated 1087.9902    52
#>   3:      3 estimated  335.7886    37
#>   4:      4 estimated  316.2279    32
#>   5:      5 estimated  316.0322    69
#>  ---                                 
#> 446:    495 estimated  581.1402    15
#> 447:    496 estimated 1387.1359    17
#> 448:    497 estimated 1393.4655    13
#> 449:    498 estimated  615.7208     4
#> 450:    500 estimated  576.2057    24
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1104.0356    48
#>   2:      2 estimated 1087.9902    52
#>   3:      3 estimated  335.7886    37
#>   4:      4 estimated  316.2279    32
#>   5:      5 estimated  316.0322    69
#>  ---                                 
#> 446:    495 estimated  581.1402    15
#> 447:    496 estimated 1387.1359    17
#> 448:    497 estimated 1393.4655    13
#> 449:    498 estimated  615.7208     4
#> 450:    500 estimated  576.2057    24
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3486.080
#>  2:    52 3598.917
#>  3:    37 3597.689
#>  4:    32 3599.278
#>  5:    69 3494.778
#>  6:    49 3481.980
#>  7:    53 3597.341
#>  8:    33 3597.638
#>  9:    70 3492.266
#> 10:    54 3587.154
#> 11:    67 3499.841
#> 12:    71 3489.996
#> 13:    55 3583.062
#> 14:    68 3498.116
#> 15:    72 3487.093
#> 16:    46 3518.272
#> 17:    50 3599.681
#> 18:    38 3598.154
#> 19:    63 3517.463
#> 20:    34 3599.981
#> 21:    43 3563.444
#> 22:    64 3514.383
#> 23:    66 3510.782
#> 24:    42 3573.644
#> 25:    35 3599.664
#> 26:    60 3538.252
#> 27:    47 3494.967
#> 28:    51 3595.816
#> 29:    39 3597.137
#> 30:    56 3574.689
#> 31:    41 3578.335
#> 32:    58 3552.825
#> 33:    36 3599.700
#> 34:    40 3581.405
#> 35:    57 3567.102
#> 36:    59 3545.704
#> 37:    44 3527.729
#> 38:    61 3528.445
#> 39:    45 3526.929
#> 40:    62 3522.537
#> 41:    65 3513.455
#> 42:    27 3598.756
#> 43:    25 3593.271
#> 44:    26 3590.884
#> 45:    28 3585.872
#> 46:    30 3563.943
#> 47:    24 3599.647
#> 48:    75 3599.889
#> 49:    20 3521.429
#> 50:    74 3474.140
#> 51:     9 3584.211
#> 52:    31 3599.731
#> 53:    12 3560.495
#> 54:     8 3594.393
#> 55:     5 3598.996
#> 56:     6 3597.142
#> 57:    11 3570.226
#> 58:    10 3575.573
#> 59:     4 3598.464
#> 60:    80 3480.516
#> 61:    83 3598.461
#> 62:    81 3472.820
#> 63:    82 3599.926
#> 64:    73 3491.289
#> 65:    79 3494.597
#> 66:    78 3507.276
#> 67:     3 3596.567
#> 68:    87 3567.913
#> 69:    86 3575.372
#> 70:    91 2037.882
#> 71:     2 3599.364
#> 72:    89 3549.340
#> 73:    88 3557.948
#> 74:    77 3524.490
#> 75:    76 3573.411
#> 76:    84 3590.132
#> 77:    85 3583.100
#> 78:    90 3525.681
#> 79:     1 3599.751
#> 80:     7 3599.862
#> 81:    22 3596.461
#> 82:    18 3571.929
#> 83:    13 3594.104
#> 84:    21 3598.917
#> 85:    19 3568.102
#> 86:    16 3581.622
#> 87:    23 3587.833
#> 88:    17 3576.634
#> 89:    29 3565.737
#> 90:    14 3598.068
#> 91:    15 3591.346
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
#>   1:      1 estimated 1104.0356     2
#>   2:      2 estimated 1087.9902     7
#>   3:      3 estimated  335.7886     7
#>   4:      4 estimated  316.2279     5
#>   5:      5 estimated  316.0322     8
#>  ---                                 
#> 446:    495 estimated  581.1402     2
#> 447:    496 estimated 1387.1359     7
#> 448:    497 estimated 1393.4655     8
#> 449:    498 estimated  615.7208     7
#> 450:    500 estimated  576.2057     8
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     2 32212.77
#>  2:     7 32212.17
#>  3:     5 32218.07
#>  4:     8 32279.04
#>  5:     3 32211.63
#>  6:     9 32289.75
#>  7:     6 32290.66
#>  8:    10 32279.23
#>  9:     1 32289.65
#> 10:     4 32212.27
```

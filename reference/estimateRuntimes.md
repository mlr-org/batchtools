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
#> 499:    499    499 1797634157 1797634157 1797634657   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job90972e9456ab85a7178e0eb2784d9d0e     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0309 secs
#>  2:     42    iris      nrow     9      b 1100.0305 secs
#>  3:     47    iris      nrow    10      b 1100.0292 secs
#>  4:     66    iris      nrow    14      a 1100.0289 secs
#>  5:     73    iris      nrow    15      c  100.0350 secs
#>  6:     75    iris      nrow    15      e  100.0304 secs
#>  7:     86    iris      nrow    18      a 1100.0306 secs
#>  8:    100    iris      nrow    20      e  100.0291 secs
#>  9:    101    iris      nrow    21      a 1100.0290 secs
#> 10:    103    iris      nrow    21      c  100.0286 secs
#> 11:    123    iris      nrow    25      c  100.0356 secs
#> 12:    125    iris      nrow    25      e  100.0299 secs
#> 13:    161    iris      nrow    33      a 1100.0308 secs
#> 14:    165    iris      nrow    33      e  100.0290 secs
#> 15:    169    iris      nrow    34      d  100.0290 secs
#> 16:    183    iris      nrow    37      c  100.0286 secs
#> 17:    184    iris      nrow    37      d  100.0310 secs
#> 18:    203    iris      nrow    41      c  100.0310 secs
#> 19:    207    iris      nrow    42      b 1100.0292 secs
#> 20:    209    iris      nrow    42      d  100.0289 secs
#> 21:    220    iris      nrow    44      e  100.0290 secs
#> 22:    227    iris      nrow    46      b 1100.0345 secs
#> 23:    229    iris      nrow    46      d  100.0301 secs
#> 24:    231    iris      nrow    47      a 1100.0307 secs
#> 25:    244    iris      nrow    49      d  100.0290 secs
#> 26:    260    iris      ncol     2      e  500.0289 secs
#> 27:    276    iris      ncol     6      a 1500.0335 secs
#> 28:    278    iris      ncol     6      c  500.0303 secs
#> 29:    279    iris      ncol     6      d  500.0308 secs
#> 30:    296    iris      ncol    10      a 1500.0291 secs
#> 31:    320    iris      ncol    14      e  500.0291 secs
#> 32:    340    iris      ncol    18      e  500.0338 secs
#> 33:    347    iris      ncol    20      b 1500.0305 secs
#> 34:    363    iris      ncol    23      c  500.0306 secs
#> 35:    369    iris      ncol    24      d  500.0292 secs
#> 36:    373    iris      ncol    25      c  500.0290 secs
#> 37:    387    iris      ncol    28      b 1500.0347 secs
#> 38:    410    iris      ncol    32      e  500.0327 secs
#> 39:    421    iris      ncol    35      a 1500.0293 secs
#> 40:    436    iris      ncol    38      a 1500.0290 secs
#> 41:    444    iris      ncol    39      d  500.0341 secs
#> 42:    448    iris      ncol    40      c  500.0308 secs
#> 43:    456    iris      ncol    42      a 1500.0313 secs
#> 44:    459    iris      ncol    42      d  500.0331 secs
#> 45:    467    iris      ncol    44      b 1500.0338 secs
#> 46:    468    iris      ncol    44      c  500.0306 secs
#> 47:    475    iris      ncol    45      e  500.0296 secs
#> 48:    482    iris      ncol    47      b 1500.0313 secs
#> 49:    492    iris      ncol    49      b 1500.0345 secs
#> 50:    499    iris      ncol    50      d  500.0312 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 35m 10.8s
#>   Total    : 4d 03h 18m 32.3s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1105.6442
#>   2:      2    iris      nrow     1      b estimated 1089.5987
#>   3:      3    iris      nrow     1      c estimated  337.7979
#>   4:      4    iris      nrow     1      d estimated  318.2364
#>   5:      5    iris      nrow     1      e estimated  317.9068
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1387.7505
#> 497:    497    iris      ncol    50      b estimated 1394.6413
#> 498:    498    iris      ncol    50      c estimated  617.8534
#> 499:    499    iris      ncol    50      d  observed  500.0312
#> 500:    500    iris      ncol    50      e estimated  579.0057
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 35m 10.8s
#>   Parallel : 0d 08h 58m 14.1s
#>   Total    : 4d 03h 18m 32.3s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1425.3306
#>   2:    461 estimated 1421.9371
#>   3:    472 estimated 1418.9052
#>   4:    462 estimated 1417.9516
#>   5:    457 estimated 1417.9516
#>  ---                           
#> 446:    164 estimated  134.0294
#> 447:    189 estimated  133.4970
#> 448:    185 estimated  133.2967
#> 449:    174 estimated  131.6794
#> 450:    179 estimated  130.5329
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6442    48
#>   2:      2 estimated 1089.5987    51
#>   3:      3 estimated  337.7979    37
#>   4:      4 estimated  318.2364    33
#>   5:      5 estimated  317.9068    70
#>  ---                                 
#> 446:    495 estimated  583.9403    15
#> 447:    496 estimated 1387.7505    18
#> 448:    497 estimated 1394.6413    13
#> 449:    498 estimated  617.8534     4
#> 450:    500 estimated  579.0057    17
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1105.6442    48
#>   2:      2 estimated 1089.5987    51
#>   3:      3 estimated  337.7979    37
#>   4:      4 estimated  318.2364    33
#>   5:      5 estimated  317.9068    70
#>  ---                                 
#> 446:    495 estimated  583.9403    15
#> 447:    496 estimated 1387.7505    18
#> 448:    497 estimated 1394.6413    13
#> 449:    498 estimated  617.8534     4
#> 450:    500 estimated  579.0057    17
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    48 3487.713
#>  2:    51 3596.850
#>  3:    37 3599.725
#>  4:    33 3597.256
#>  5:    70 3490.910
#>  6:    49 3484.754
#>  7:    53 3595.837
#>  8:    34 3593.952
#>  9:    71 3488.528
#> 10:    52 3594.399
#> 11:    54 3583.811
#> 12:    68 3494.240
#> 13:    72 3484.177
#> 14:    55 3575.672
#> 15:    69 3493.001
#> 16:    73 3478.351
#> 17:    46 3521.238
#> 18:    50 3599.857
#> 19:    38 3595.830
#> 20:    64 3514.849
#> 21:    66 3507.043
#> 22:    43 3566.610
#> 23:    65 3511.057
#> 24:    67 3505.182
#> 25:    42 3576.410
#> 26:    62 3526.846
#> 27:    63 3524.368
#> 28:    47 3493.729
#> 29:    39 3595.013
#> 30:    56 3563.966
#> 31:    58 3543.965
#> 32:    41 3581.305
#> 33:    60 3533.729
#> 34:    61 3530.187
#> 35:    40 3584.966
#> 36:    57 3557.821
#> 37:    59 3537.938
#> 38:    44 3532.033
#> 39:    36 3593.910
#> 40:    35 3595.496
#> 41:    45 3530.904
#> 42:    27 3599.574
#> 43:    26 3589.738
#> 44:    25 3592.374
#> 45:    28 3586.823
#> 46:    30 3565.337
#> 47:    24 3599.365
#> 48:    75 3599.550
#> 49:    20 3521.736
#> 50:    74 3475.545
#> 51:     9 3592.537
#> 52:    21 3516.031
#> 53:    12 3563.703
#> 54:     8 3597.486
#> 55:     5 3599.159
#> 56:     6 3596.361
#> 57:     7 3597.265
#> 58:    32 3599.133
#> 59:    11 3575.770
#> 60:    82 3599.737
#> 61:    83 3594.611
#> 62:    76 3586.837
#> 63:    79 3487.848
#> 64:    80 3477.876
#> 65:     4 3597.564
#> 66:    86 3572.095
#> 67:    91 2302.200
#> 68:    81 3470.605
#> 69:    78 3499.916
#> 70:    89 3546.286
#> 71:    87 3562.148
#> 72:    77 3517.161
#> 73:    88 3554.251
#> 74:     2 3599.992
#> 75:    84 3587.446
#> 76:    90 3530.003
#> 77:     3 3599.063
#> 78:    85 3582.262
#> 79:    10 3584.895
#> 80:    23 3597.066
#> 81:    13 3597.894
#> 82:    14 3597.904
#> 83:    31 3553.635
#> 84:    19 3573.683
#> 85:    15 3593.992
#> 86:    22 3598.068
#> 87:    18 3579.938
#> 88:    29 3571.893
#> 89:    16 3599.555
#> 90:    17 3591.350
#> 91:     1 3472.080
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
#>   1:      1 estimated 1105.6442     7
#>   2:      2 estimated 1089.5987     9
#>   3:      3 estimated  337.7979    10
#>   4:      4 estimated  318.2364     4
#>   5:      5 estimated  317.9068     1
#>  ---                                 
#> 446:    495 estimated  583.9403     4
#> 447:    496 estimated 1387.7505     7
#> 448:    497 estimated 1394.6413     8
#> 449:    498 estimated  617.8534    10
#> 450:    500 estimated  579.0057    10
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     7 32215.05
#>  2:     9 32293.07
#>  3:    10 32214.35
#>  4:     4 32218.41
#>  5:     1 32276.48
#>  6:     8 32291.97
#>  7:     5 32215.78
#>  8:     2 32294.12
#>  9:     6 32276.53
#> 10:     3 32215.01
```

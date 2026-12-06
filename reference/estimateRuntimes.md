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
#> 499:    499    499 1796572738 1796572738 1796573238   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job83ce92d9ccbb7878eb8028eddce18ad2     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0237 secs
#>  2:     42    iris      nrow     9      b 1100.0224 secs
#>  3:     47    iris      nrow    10      b 1100.0234 secs
#>  4:     66    iris      nrow    14      a 1100.0217 secs
#>  5:     73    iris      nrow    15      c  100.0227 secs
#>  6:     75    iris      nrow    15      e  100.0226 secs
#>  7:     86    iris      nrow    18      a 1100.0227 secs
#>  8:    100    iris      nrow    20      e  100.0219 secs
#>  9:    101    iris      nrow    21      a 1100.0259 secs
#> 10:    103    iris      nrow    21      c  100.0241 secs
#> 11:    123    iris      nrow    25      c  100.0223 secs
#> 12:    125    iris      nrow    25      e  100.0219 secs
#> 13:    161    iris      nrow    33      a 1100.0257 secs
#> 14:    165    iris      nrow    33      e  100.0234 secs
#> 15:    169    iris      nrow    34      d  100.0241 secs
#> 16:    183    iris      nrow    37      c  100.0212 secs
#> 17:    184    iris      nrow    37      d  100.0245 secs
#> 18:    203    iris      nrow    41      c  100.0228 secs
#> 19:    207    iris      nrow    42      b 1100.0219 secs
#> 20:    209    iris      nrow    42      d  100.0216 secs
#> 21:    220    iris      nrow    44      e  100.0268 secs
#> 22:    227    iris      nrow    46      b 1100.0224 secs
#> 23:    229    iris      nrow    46      d  100.0213 secs
#> 24:    231    iris      nrow    47      a 1100.0255 secs
#> 25:    244    iris      nrow    49      d  100.0224 secs
#> 26:    260    iris      ncol     2      e  500.0238 secs
#> 27:    276    iris      ncol     6      a 1500.0267 secs
#> 28:    278    iris      ncol     6      c  500.0231 secs
#> 29:    279    iris      ncol     6      d  500.0218 secs
#> 30:    296    iris      ncol    10      a 1500.0260 secs
#> 31:    320    iris      ncol    14      e  500.0221 secs
#> 32:    340    iris      ncol    18      e  500.0227 secs
#> 33:    347    iris      ncol    20      b 1500.0249 secs
#> 34:    363    iris      ncol    23      c  500.0243 secs
#> 35:    369    iris      ncol    24      d  500.0221 secs
#> 36:    373    iris      ncol    25      c  500.0216 secs
#> 37:    387    iris      ncol    28      b 1500.0282 secs
#> 38:    410    iris      ncol    32      e  500.0235 secs
#> 39:    421    iris      ncol    35      a 1500.0233 secs
#> 40:    436    iris      ncol    38      a 1500.0223 secs
#> 41:    444    iris      ncol    39      d  500.0260 secs
#> 42:    448    iris      ncol    40      c  500.0232 secs
#> 43:    456    iris      ncol    42      a 1500.0222 secs
#> 44:    459    iris      ncol    42      d  500.0212 secs
#> 45:    467    iris      ncol    44      b 1500.0255 secs
#> 46:    468    iris      ncol    44      c  500.0239 secs
#> 47:    475    iris      ncol    45      e  500.0232 secs
#> 48:    482    iris      ncol    47      b 1500.0219 secs
#> 49:    492    iris      ncol    49      b 1500.0293 secs
#> 50:    499    iris      ncol    50      d  500.0237 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 36m 1.9s
#>   Total    : 4d 03h 19m 23.1s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1106.4376
#>   2:      2    iris      nrow     1      b estimated 1090.2315
#>   3:      3    iris      nrow     1      c estimated  337.3895
#>   4:      4    iris      nrow     1      d estimated  317.8286
#>   5:      5    iris      nrow     1      e estimated  318.4326
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1384.6188
#> 497:    497    iris      ncol    50      b estimated 1391.5093
#> 498:    498    iris      ncol    50      c estimated  615.5209
#> 499:    499    iris      ncol    50      d  observed  500.0237
#> 500:    500    iris      ncol    50      e estimated  576.2729
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 36m 1.9s
#>   Parallel : 0d 08h 58m 15.7s
#>   Total    : 4d 03h 19m 23.1s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1423.1149
#>   2:    461 estimated 1419.7215
#>   3:    472 estimated 1416.5749
#>   4:    462 estimated 1415.9814
#>   5:    457 estimated 1415.9814
#>  ---                           
#> 446:    164 estimated  133.5229
#> 447:    185 estimated  133.1903
#> 448:    174 estimated  131.1729
#> 449:    204 estimated  130.9711
#> 450:    179 estimated  130.0261
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.4376    47
#>   2:      2 estimated 1090.2315    51
#>   3:      3 estimated  337.3895    36
#>   4:      4 estimated  317.8286    70
#>   5:      5 estimated  318.4326    33
#>  ---                                 
#> 446:    495 estimated  583.2075    15
#> 447:    496 estimated 1384.6188    19
#> 448:    497 estimated 1391.5093    13
#> 449:    498 estimated  615.5209     4
#> 450:    500 estimated  576.2729    26
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.4376    47
#>   2:      2 estimated 1090.2315    51
#>   3:      3 estimated  337.3895    36
#>   4:      4 estimated  317.8286    70
#>   5:      5 estimated  318.4326    33
#>  ---                                 
#> 446:    495 estimated  583.2075    15
#> 447:    496 estimated 1384.6188    19
#> 448:    497 estimated 1391.5093    13
#> 449:    498 estimated  615.5209     4
#> 450:    500 estimated  576.2729    26
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3491.499
#>  2:    51 3599.143
#>  3:    36 3599.489
#>  4:    70 3492.123
#>  5:    33 3599.114
#>  6:    48 3489.320
#>  7:    37 3596.710
#>  8:    71 3488.881
#>  9:    67 3498.223
#> 10:    52 3595.007
#> 11:    53 3599.687
#> 12:    72 3485.422
#> 13:    68 3496.881
#> 14:    54 3587.940
#> 15:    73 3479.830
#> 16:    69 3495.681
#> 17:    46 3517.744
#> 18:    50 3599.725
#> 19:    42 3568.076
#> 20:    63 3518.012
#> 21:    34 3598.738
#> 22:    43 3563.596
#> 23:    64 3515.763
#> 24:    41 3580.897
#> 25:    61 3531.206
#> 26:    59 3546.420
#> 27:    39 3596.671
#> 28:    56 3573.030
#> 29:    55 3583.417
#> 30:    49 3482.797
#> 31:    38 3599.938
#> 32:    57 3563.128
#> 33:    60 3537.662
#> 34:    40 3593.785
#> 35:    35 3599.218
#> 36:    58 3552.576
#> 37:    44 3535.539
#> 38:    62 3521.555
#> 39:    45 3534.739
#> 40:    66 3507.894
#> 41:    65 3511.813
#> 42:    27 3599.046
#> 43:    25 3587.861
#> 44:    24 3595.316
#> 45:    26 3599.737
#> 46:    29 3564.124
#> 47:    23 3599.312
#> 48:    75 3599.749
#> 49:    20 3520.705
#> 50:    74 3473.220
#> 51:     9 3592.000
#> 52:    21 3514.055
#> 53:     6 3591.723
#> 54:     8 3598.254
#> 55:    12 3557.056
#> 56:     5 3597.167
#> 57:    11 3571.337
#> 58:    10 3577.753
#> 59:    32 3599.951
#> 60:    82 3472.560
#> 61:    81 3482.688
#> 62:     3 3599.986
#> 63:     4 3598.404
#> 64:    79 3503.158
#> 65:    77 3526.887
#> 66:    85 3586.861
#> 67:    91 2297.533
#> 68:    83 3599.550
#> 69:    78 3513.520
#> 70:    89 3547.447
#> 71:    87 3566.639
#> 72:    86 3577.335
#> 73:    76 3588.747
#> 74:    84 3594.946
#> 75:    90 3524.703
#> 76:    80 3491.463
#> 77:    88 3557.686
#> 78:     1 3599.342
#> 79:     2 3599.987
#> 80:     7 3599.409
#> 81:    22 3597.533
#> 82:    19 3570.586
#> 83:    16 3584.903
#> 84:    30 3553.414
#> 85:    18 3573.619
#> 86:    13 3595.881
#> 87:    31 3542.703
#> 88:    17 3580.173
#> 89:    28 3571.208
#> 90:    15 3596.943
#> 91:    14 3598.868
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
#>   1:      1 estimated 1106.4376     2
#>   2:      2 estimated 1090.2315     6
#>   3:      3 estimated  337.3895     6
#>   4:      4 estimated  317.8286     9
#>   5:      5 estimated  318.4326     5
#>  ---                                 
#> 446:    495 estimated  583.2075    10
#> 447:    496 estimated 1384.6188     8
#> 448:    497 estimated 1391.5093     6
#> 449:    498 estimated  615.5209     4
#> 450:    500 estimated  576.2729     8
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     2 32225.69
#>  2:     6 32222.36
#>  3:     9 32282.67
#>  4:     5 32222.03
#>  5:     7 32295.74
#>  6:     8 32294.72
#>  7:     1 32219.97
#>  8:     3 32295.60
#>  9:    10 32282.62
#> 10:     4 32220.54
```

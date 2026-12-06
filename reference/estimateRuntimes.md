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
#> 499:    499    499 1796515864 1796515864 1796516364   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job24f058dd82bbd8e6b454fbf1bb51060e     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0299 secs
#>  2:     42    iris      nrow     9      b 1100.0282 secs
#>  3:     47    iris      nrow    10      b 1100.0315 secs
#>  4:     66    iris      nrow    14      a 1100.0305 secs
#>  5:     73    iris      nrow    15      c  100.0297 secs
#>  6:     75    iris      nrow    15      e  100.0277 secs
#>  7:     86    iris      nrow    18      a 1100.0278 secs
#>  8:    100    iris      nrow    20      e  100.0275 secs
#>  9:    101    iris      nrow    21      a 1100.0314 secs
#> 10:    103    iris      nrow    21      c  100.0302 secs
#> 11:    123    iris      nrow    25      c  100.0287 secs
#> 12:    125    iris      nrow    25      e  100.0281 secs
#> 13:    161    iris      nrow    33      a 1100.0279 secs
#> 14:    165    iris      nrow    33      e  100.0322 secs
#> 15:    169    iris      nrow    34      d  100.0315 secs
#> 16:    183    iris      nrow    37      c  100.0301 secs
#> 17:    184    iris      nrow    37      d  100.0279 secs
#> 18:    203    iris      nrow    41      c  100.0270 secs
#> 19:    207    iris      nrow    42      b 1100.0273 secs
#> 20:    209    iris      nrow    42      d  100.0332 secs
#> 21:    220    iris      nrow    44      e  100.0296 secs
#> 22:    227    iris      nrow    46      b 1100.0294 secs
#> 23:    229    iris      nrow    46      d  100.0277 secs
#> 24:    231    iris      nrow    47      a 1100.0271 secs
#> 25:    244    iris      nrow    49      d  100.0273 secs
#> 26:    260    iris      ncol     2      e  500.0318 secs
#> 27:    276    iris      ncol     6      a 1500.0304 secs
#> 28:    278    iris      ncol     6      c  500.0281 secs
#> 29:    279    iris      ncol     6      d  500.0282 secs
#> 30:    296    iris      ncol    10      a 1500.0283 secs
#> 31:    320    iris      ncol    14      e  500.0314 secs
#> 32:    340    iris      ncol    18      e  500.0291 secs
#> 33:    347    iris      ncol    20      b 1500.0287 secs
#> 34:    363    iris      ncol    23      c  500.0280 secs
#> 35:    369    iris      ncol    24      d  500.0282 secs
#> 36:    373    iris      ncol    25      c  500.0346 secs
#> 37:    387    iris      ncol    28      b 1500.0310 secs
#> 38:    410    iris      ncol    32      e  500.0300 secs
#> 39:    421    iris      ncol    35      a 1500.0288 secs
#> 40:    436    iris      ncol    38      a 1500.0283 secs
#> 41:    444    iris      ncol    39      d  500.0351 secs
#> 42:    448    iris      ncol    40      c  500.0310 secs
#> 43:    456    iris      ncol    42      a 1500.0298 secs
#> 44:    459    iris      ncol    42      d  500.0290 secs
#> 45:    467    iris      ncol    44      b 1500.0285 secs
#> 46:    468    iris      ncol    44      c  500.0347 secs
#> 47:    475    iris      ncol    45      e  500.0294 secs
#> 48:    482    iris      ncol    47      b 1500.0285 secs
#> 49:    492    iris      ncol    49      b 1500.0282 secs
#> 50:    499    iris      ncol    50      d  500.0281 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 38m 8.2s
#>   Total    : 4d 03h 21m 29.7s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1107.4833
#>   2:      2    iris      nrow     1      b estimated 1091.4377
#>   3:      3    iris      nrow     1      c estimated  337.6760
#>   4:      4    iris      nrow     1      d estimated  319.0618
#>   5:      5    iris      nrow     1      e estimated  318.3056
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1382.0677
#> 497:    497    iris      ncol    50      b estimated 1388.7573
#> 498:    498    iris      ncol    50      c estimated  618.6528
#> 499:    499    iris      ncol    50      d  observed  500.0281
#> 500:    500    iris      ncol    50      e estimated  579.4041
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.5s
#>   Remaining: 3d 17h 38m 8.2s
#>   Parallel : 0d 08h 58m 30.6s
#>   Total    : 4d 03h 21m 29.7s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1424.4451
#>   2:    461 estimated 1421.0518
#>   3:    457 estimated 1418.1509
#>   4:    462 estimated 1418.1509
#>   5:    472 estimated 1417.3041
#>  ---                           
#> 446:    164 estimated  133.7275
#> 447:    189 estimated  133.1945
#> 448:    204 estimated  132.4041
#> 449:    174 estimated  131.3775
#> 450:    179 estimated  130.2304
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.4833    47
#>   2:      2 estimated 1091.4377    51
#>   3:      3 estimated  337.6760    53
#>   4:      4 estimated  319.0618    32
#>   5:      5 estimated  318.3056    69
#>  ---                                 
#> 446:    495 estimated  585.5388    15
#> 447:    496 estimated 1382.0677    21
#> 448:    497 estimated 1388.7573    17
#> 449:    498 estimated  618.6528     4
#> 450:    500 estimated  579.4041    19
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1107.4833    47
#>   2:      2 estimated 1091.4377    51
#>   3:      3 estimated  337.6760    53
#>   4:      4 estimated  319.0618    32
#>   5:      5 estimated  318.3056    69
#>  ---                                 
#> 446:    495 estimated  585.5388    15
#> 447:    496 estimated 1382.0677    21
#> 448:    497 estimated 1388.7573    17
#> 449:    498 estimated  618.6528     4
#> 450:    500 estimated  579.4041    19
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3494.626
#>  2:    51 3599.953
#>  3:    53 3593.860
#>  4:    32 3599.907
#>  5:    69 3495.452
#>  6:    54 3587.115
#>  7:    33 3598.953
#>  8:    70 3493.727
#>  9:    48 3493.145
#> 10:    52 3597.381
#> 11:    55 3579.013
#> 12:    67 3502.250
#> 13:    71 3492.114
#> 14:    56 3568.610
#> 15:    68 3500.072
#> 16:    72 3489.731
#> 17:    46 3520.202
#> 18:    50 3599.442
#> 19:    38 3594.642
#> 20:    62 3518.440
#> 21:    43 3564.525
#> 22:    63 3516.836
#> 23:    64 3514.129
#> 24:    42 3574.325
#> 25:    36 3599.463
#> 26:    61 3527.683
#> 27:    39 3594.533
#> 28:    37 3598.776
#> 29:    57 3559.175
#> 30:    49 3487.233
#> 31:    41 3585.685
#> 32:    59 3540.240
#> 33:    35 3599.817
#> 34:    40 3592.468
#> 35:    58 3545.271
#> 36:    60 3535.428
#> 37:    44 3536.064
#> 38:    66 3509.710
#> 39:    45 3535.264
#> 40:    65 3512.393
#> 41:    34 3599.444
#> 42:    28 3593.619
#> 43:    24 3599.250
#> 44:    25 3590.098
#> 45:    27 3595.864
#> 46:    29 3566.397
#> 47:    23 3599.609
#> 48:    75 3599.699
#> 49:    12 3565.433
#> 50:    74 3476.553
#> 51:    10 3586.467
#> 52:    31 3597.786
#> 53:    20 3520.192
#> 54:     9 3591.894
#> 55:     6 3594.488
#> 56:     5 3597.587
#> 57:    11 3578.792
#> 58:     7 3598.071
#> 59:    81 3476.706
#> 60:    83 3599.378
#> 61:    82 3469.825
#> 62:    73 3492.249
#> 63:    79 3495.938
#> 64:    80 3485.032
#> 65:    76 3591.902
#> 66:    87 3571.376
#> 67:    91 2323.158
#> 68:    78 3506.877
#> 69:    89 3553.856
#> 70:    77 3521.957
#> 71:    90 3533.577
#> 72:     4 3595.984
#> 73:    88 3562.225
#> 74:    85 3590.244
#> 75:    86 3579.996
#> 76:    84 3596.864
#> 77:     3 3599.878
#> 78:     2 3599.647
#> 79:     8 3597.406
#> 80:    30 3562.056
#> 81:    18 3577.392
#> 82:    14 3599.319
#> 83:    22 3596.475
#> 84:    19 3570.716
#> 85:    17 3585.272
#> 86:    21 3599.496
#> 87:    13 3599.956
#> 88:    26 3585.582
#> 89:    16 3595.963
#> 90:    15 3598.727
#> 91:     1 3474.309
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
#>   1:      1 estimated 1107.4833     9
#>   2:      2 estimated 1091.4377     5
#>   3:      3 estimated  337.6760     1
#>   4:      4 estimated  319.0618     2
#>   5:      5 estimated  318.3056     3
#>  ---                                 
#> 446:    495 estimated  585.5388     6
#> 447:    496 estimated 1382.0677     2
#> 448:    497 estimated 1388.7573     1
#> 449:    498 estimated  618.6528     4
#> 450:    500 estimated  579.4041     2
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     9 32309.84
#>  2:     5 32234.04
#>  3:     1 32229.85
#>  4:     2 32239.41
#>  5:     3 32293.61
#>  6:     4 32308.87
#>  7:     6 32234.07
#>  8:     8 32234.01
#>  9:     7 32293.99
#> 10:    10 32310.56
```

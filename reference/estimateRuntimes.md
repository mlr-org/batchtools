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
#> 499:    499    499 1796579735 1796579735 1796580235   <NA>       NA           1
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
#> 499: cfInteractive     <NA> jobf347508b63586a3e570f80125bdfe605     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0219 secs
#>  2:     42    iris      nrow     9      b 1100.0204 secs
#>  3:     47    iris      nrow    10      b 1100.0210 secs
#>  4:     66    iris      nrow    14      a 1100.0208 secs
#>  5:     73    iris      nrow    15      c  100.0216 secs
#>  6:     75    iris      nrow    15      e  100.0208 secs
#>  7:     86    iris      nrow    18      a 1100.0208 secs
#>  8:    100    iris      nrow    20      e  100.0238 secs
#>  9:    101    iris      nrow    21      a 1100.0204 secs
#> 10:    103    iris      nrow    21      c  100.0202 secs
#> 11:    123    iris      nrow    25      c  100.0203 secs
#> 12:    125    iris      nrow    25      e  100.0203 secs
#> 13:    161    iris      nrow    33      a 1100.0206 secs
#> 14:    165    iris      nrow    33      e  100.0246 secs
#> 15:    169    iris      nrow    34      d  100.0211 secs
#> 16:    183    iris      nrow    37      c  100.0207 secs
#> 17:    184    iris      nrow    37      d  100.0206 secs
#> 18:    203    iris      nrow    41      c  100.0212 secs
#> 19:    207    iris      nrow    42      b 1100.0226 secs
#> 20:    209    iris      nrow    42      d  100.0253 secs
#> 21:    220    iris      nrow    44      e  100.0221 secs
#> 22:    227    iris      nrow    46      b 1100.0213 secs
#> 23:    229    iris      nrow    46      d  100.0214 secs
#> 24:    231    iris      nrow    47      a 1100.0208 secs
#> 25:    244    iris      nrow    49      d  100.0210 secs
#> 26:    260    iris      ncol     2      e  500.0250 secs
#> 27:    276    iris      ncol     6      a 1500.0226 secs
#> 28:    278    iris      ncol     6      c  500.0218 secs
#> 29:    279    iris      ncol     6      d  500.0213 secs
#> 30:    296    iris      ncol    10      a 1500.0209 secs
#> 31:    320    iris      ncol    14      e  500.0210 secs
#> 32:    340    iris      ncol    18      e  500.0242 secs
#> 33:    347    iris      ncol    20      b 1500.0212 secs
#> 34:    363    iris      ncol    23      c  500.0213 secs
#> 35:    369    iris      ncol    24      d  500.0222 secs
#> 36:    373    iris      ncol    25      c  500.0264 secs
#> 37:    387    iris      ncol    28      b 1500.0284 secs
#> 38:    410    iris      ncol    32      e  500.0211 secs
#> 39:    421    iris      ncol    35      a 1500.0214 secs
#> 40:    436    iris      ncol    38      a 1500.0214 secs
#> 41:    444    iris      ncol    39      d  500.0213 secs
#> 42:    448    iris      ncol    40      c  500.0207 secs
#> 43:    456    iris      ncol    42      a 1500.0207 secs
#> 44:    459    iris      ncol    42      d  500.0206 secs
#> 45:    467    iris      ncol    44      b 1500.0206 secs
#> 46:    468    iris      ncol    44      c  500.0202 secs
#> 47:    475    iris      ncol    45      e  500.0206 secs
#> 48:    482    iris      ncol    47      b 1500.0215 secs
#> 49:    492    iris      ncol    49      b 1500.0266 secs
#> 50:    499    iris      ncol    50      d  500.0227 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.1s
#>   Remaining: 3d 17h 38m 26.0s
#>   Total    : 4d 03h 21m 47.1s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1106.8350
#>   2:      2    iris      nrow     1      b estimated 1090.7896
#>   3:      3    iris      nrow     1      c estimated  336.7482
#>   4:      4    iris      nrow     1      d estimated  316.2274
#>   5:      5    iris      nrow     1      e estimated  317.0717
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1382.9415
#> 497:    497    iris      ncol    50      b estimated 1389.8321
#> 498:    498    iris      ncol    50      c estimated  619.8042
#> 499:    499    iris      ncol    50      d  observed  500.0227
#> 500:    500    iris      ncol    50      e estimated  579.9964
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.1s
#>   Remaining: 3d 17h 38m 26.0s
#>   Parallel : 0d 08h 58m 32.8s
#>   Total    : 4d 03h 21m 47.1s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1422.2377
#>   2:    461 estimated 1420.8444
#>   3:    462 estimated 1417.0186
#>   4:    457 estimated 1417.0186
#>   5:    472 estimated 1415.6120
#>  ---                           
#> 446:    194 estimated  133.2553
#> 447:    185 estimated  132.7891
#> 448:    189 estimated  131.7886
#> 449:    174 estimated  131.1712
#> 450:    179 estimated  130.0245
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.8350    47
#>   2:      2 estimated 1090.7896    51
#>   3:      3 estimated  336.7482    53
#>   4:      4 estimated  316.2274    70
#>   5:      5 estimated  317.0717    33
#>  ---                                 
#> 446:    495 estimated  586.9310    14
#> 447:    496 estimated 1382.9415    20
#> 448:    497 estimated 1389.8321    15
#> 449:    498 estimated  619.8042     4
#> 450:    500 estimated  579.9964    17
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.8350    47
#>   2:      2 estimated 1090.7896    51
#>   3:      3 estimated  336.7482    53
#>   4:      4 estimated  316.2274    70
#>   5:      5 estimated  317.0717    33
#>  ---                                 
#> 446:    495 estimated  586.9310    14
#> 447:    496 estimated 1382.9415    20
#> 448:    497 estimated 1389.8321    15
#> 449:    498 estimated  619.8042     4
#> 450:    500 estimated  579.9964    17
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3492.290
#>  2:    51 3599.986
#>  3:    53 3598.532
#>  4:    70 3491.953
#>  5:    33 3599.776
#>  6:    48 3490.111
#>  7:    54 3587.002
#>  8:    71 3489.061
#>  9:    34 3593.671
#> 10:    52 3596.603
#> 11:    55 3579.331
#> 12:    72 3485.901
#> 13:    68 3496.309
#> 14:    56 3568.395
#> 15:    73 3480.578
#> 16:    69 3496.072
#> 17:    46 3518.775
#> 18:    50 3599.607
#> 19:    38 3598.501
#> 20:    64 3515.738
#> 21:    35 3594.485
#> 22:    43 3571.858
#> 23:    65 3512.654
#> 24:    39 3599.578
#> 25:    36 3599.556
#> 26:    61 3531.175
#> 27:    40 3598.951
#> 28:    58 3547.278
#> 29:    57 3560.620
#> 30:    49 3484.255
#> 31:    42 3583.001
#> 32:    60 3536.240
#> 33:    62 3528.386
#> 34:    41 3587.670
#> 35:    37 3599.269
#> 36:    59 3540.374
#> 37:    44 3543.021
#> 38:    63 3517.575
#> 39:    45 3541.777
#> 40:    67 3505.597
#> 41:    66 3508.941
#> 42:    28 3594.167
#> 43:    29 3574.022
#> 44:    25 3593.036
#> 45:    27 3596.556
#> 46:    23 3598.669
#> 47:    24 3598.955
#> 48:    74 3480.304
#> 49:    75 3599.994
#> 50:    20 3520.089
#> 51:     8 3595.545
#> 52:    21 3517.446
#> 53:     6 3593.117
#> 54:     7 3598.060
#> 55:    12 3563.731
#> 56:     5 3594.888
#> 57:    10 3579.708
#> 58:    32 3599.957
#> 59:    11 3576.413
#> 60:    82 3599.456
#> 61:    84 3595.309
#> 62:    76 3594.782
#> 63:    83 3599.637
#> 64:    80 3488.706
#> 65:    77 3524.627
#> 66:    88 3558.032
#> 67:    91 2302.834
#> 68:    81 3480.686
#> 69:    79 3501.171
#> 70:    90 3528.341
#> 71:    78 3512.013
#> 72:     4 3595.346
#> 73:    86 3579.017
#> 74:    87 3571.142
#> 75:     2 3599.842
#> 76:    89 3549.534
#> 77:    85 3586.166
#> 78:     3 3599.209
#> 79:     9 3590.819
#> 80:    30 3564.715
#> 81:    19 3569.862
#> 82:    15 3592.804
#> 83:    22 3598.616
#> 84:    18 3573.499
#> 85:    14 3595.591
#> 86:    31 3553.502
#> 87:    13 3599.424
#> 88:    26 3590.783
#> 89:    17 3592.841
#> 90:    16 3598.945
#> 91:     1 3473.645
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
#>   1:      1 estimated 1106.8350     1
#>   2:      2 estimated 1090.7896     1
#>   3:      3 estimated  336.7482     3
#>   4:      4 estimated  316.2274     6
#>   5:      5 estimated  317.0717     7
#>  ---                                 
#> 446:    495 estimated  586.9310     2
#> 447:    496 estimated 1382.9415     7
#> 448:    497 estimated 1389.8321     5
#> 449:    498 estimated  619.8042     1
#> 450:    500 estimated  579.9964     1
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32312.54
#>  2:     3 32233.41
#>  3:     6 32296.83
#>  4:     7 32239.10
#>  5:    10 32233.99
#>  6:     8 32234.55
#>  7:     4 32296.61
#>  8:     5 32311.79
#>  9:     2 32234.41
#> 10:     9 32312.76
```

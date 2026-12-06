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
#> 499:    499    499 1796579262 1796579262 1796579762   <NA>       NA           1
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
#> 499: cfInteractive     <NA> job08acdbb3430c89250404b6cf4b784a13     <NA>     1
#> 500:          <NA>     <NA>                                <NA>     <NA>     1
rjoin(sjoin(tab, ids), getJobStatus(ids, reg = tmp)[, c("job.id", "time.running")])
#> Key: <job.id>
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>
#>  1:     32    iris      nrow     7      b 1100.0240 secs
#>  2:     42    iris      nrow     9      b 1100.0241 secs
#>  3:     47    iris      nrow    10      b 1100.0241 secs
#>  4:     66    iris      nrow    14      a 1100.0240 secs
#>  5:     73    iris      nrow    15      c  100.0239 secs
#>  6:     75    iris      nrow    15      e  100.0239 secs
#>  7:     86    iris      nrow    18      a 1100.0238 secs
#>  8:    100    iris      nrow    20      e  100.0275 secs
#>  9:    101    iris      nrow    21      a 1100.0239 secs
#> 10:    103    iris      nrow    21      c  100.0238 secs
#> 11:    123    iris      nrow    25      c  100.0238 secs
#> 12:    125    iris      nrow    25      e  100.0239 secs
#> 13:    161    iris      nrow    33      a 1100.0242 secs
#> 14:    165    iris      nrow    33      e  100.0276 secs
#> 15:    169    iris      nrow    34      d  100.0239 secs
#> 16:    183    iris      nrow    37      c  100.0237 secs
#> 17:    184    iris      nrow    37      d  100.0237 secs
#> 18:    203    iris      nrow    41      c  100.0237 secs
#> 19:    207    iris      nrow    42      b 1100.0238 secs
#> 20:    209    iris      nrow    42      d  100.0269 secs
#> 21:    220    iris      nrow    44      e  100.0241 secs
#> 22:    227    iris      nrow    46      b 1100.0238 secs
#> 23:    229    iris      nrow    46      d  100.0238 secs
#> 24:    231    iris      nrow    47      a 1100.0238 secs
#> 25:    244    iris      nrow    49      d  100.0238 secs
#> 26:    260    iris      ncol     2      e  500.0267 secs
#> 27:    276    iris      ncol     6      a 1500.0238 secs
#> 28:    278    iris      ncol     6      c  500.0240 secs
#> 29:    279    iris      ncol     6      d  500.0238 secs
#> 30:    296    iris      ncol    10      a 1500.0238 secs
#> 31:    320    iris      ncol    14      e  500.0238 secs
#> 32:    340    iris      ncol    18      e  500.0281 secs
#> 33:    347    iris      ncol    20      b 1500.0252 secs
#> 34:    363    iris      ncol    23      c  500.0239 secs
#> 35:    369    iris      ncol    24      d  500.0238 secs
#> 36:    373    iris      ncol    25      c  500.0237 secs
#> 37:    387    iris      ncol    28      b 1500.0238 secs
#> 38:    410    iris      ncol    32      e  500.0239 secs
#> 39:    421    iris      ncol    35      a 1500.0238 secs
#> 40:    436    iris      ncol    38      a 1500.0238 secs
#> 41:    444    iris      ncol    39      d  500.0238 secs
#> 42:    448    iris      ncol    40      c  500.0243 secs
#> 43:    456    iris      ncol    42      a 1500.0240 secs
#> 44:    459    iris      ncol    42      d  500.0240 secs
#> 45:    467    iris      ncol    44      b 1500.0238 secs
#> 46:    468    iris      ncol    44      c  500.0240 secs
#> 47:    475    iris      ncol    45      e  500.0240 secs
#> 48:    482    iris      ncol    47      b 1500.0238 secs
#> 49:    492    iris      ncol    49      b 1500.0274 secs
#> 50:    499    iris      ncol    50      d  500.0239 secs
#>     job.id problem algorithm     x      y   time.running
#>      <int>  <char>    <char> <int> <char>     <difftime>

# Estimate runtimes:
est = estimateRuntimes(tab, reg = tmp)
print(est)
#> Runtime Estimate for 500 jobs with 1 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 37m 33.0s
#>   Total    : 4d 03h 20m 54.3s
rjoin(tab, est$runtimes)
#> Key: <job.id>
#>      job.id problem algorithm     x      y      type   runtime
#>       <int>  <char>    <char> <int> <char>    <fctr>     <num>
#>   1:      1    iris      nrow     1      a estimated 1106.8378
#>   2:      2    iris      nrow     1      b estimated 1090.7922
#>   3:      3    iris      nrow     1      c estimated  338.6309
#>   4:      4    iris      nrow     1      d estimated  317.6968
#>   5:      5    iris      nrow     1      e estimated  318.5413
#>  ---                                                          
#> 496:    496    iris      ncol    50      a estimated 1382.9437
#> 497:    497    iris      ncol    50      b estimated 1390.1938
#> 498:    498    iris      ncol    50      c estimated  616.8065
#> 499:    499    iris      ncol    50      d  observed  500.0239
#> 500:    500    iris      ncol    50      e estimated  576.9989
print(est, n = 10)
#> Runtime Estimate for 500 jobs with 10 CPUs
#>   Done     : 0d 09h 43m 21.2s
#>   Remaining: 3d 17h 37m 33.0s
#>   Parallel : 0d 08h 58m 23.6s
#>   Total    : 4d 03h 20m 54.3s

# Submit jobs with longest runtime first:
ids = est$runtimes[type == "estimated"][order(runtime, decreasing = TRUE)]
print(ids)
#>      job.id      type   runtime
#>       <int>    <fctr>     <num>
#>   1:    466 estimated 1424.2401
#>   2:    461 estimated 1420.8468
#>   3:    472 estimated 1418.0594
#>   4:    462 estimated 1417.1061
#>   5:    457 estimated 1417.1061
#>  ---                           
#> 446:    185 estimated  133.4519
#> 447:    194 estimated  133.4501
#> 448:    174 estimated  131.7946
#> 449:    204 estimated  131.0999
#> 450:    179 estimated  130.6479
if (FALSE) { # \dontrun{
submitJobs(ids, reg = tmp)
} # }

# Group jobs into chunks with runtime < 1h
ids = est$runtimes[type == "estimated"]
ids[, chunk := binpack(runtime, 3600)]
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.8378    47
#>   2:      2 estimated 1090.7922    51
#>   3:      3 estimated  338.6309    54
#>   4:      4 estimated  317.6968    70
#>   5:      5 estimated  318.5413    33
#>  ---                                 
#> 446:    495 estimated  583.1335    15
#> 447:    496 estimated 1382.9437    20
#> 448:    497 estimated 1390.1938    14
#> 449:    498 estimated  616.8065     4
#> 450:    500 estimated  576.9989    22
print(ids)
#> Key: <job.id>
#>      job.id      type   runtime chunk
#>       <int>    <fctr>     <num> <int>
#>   1:      1 estimated 1106.8378    47
#>   2:      2 estimated 1090.7922    51
#>   3:      3 estimated  338.6309    54
#>   4:      4 estimated  317.6968    70
#>   5:      5 estimated  318.5413    33
#>  ---                                 
#> 446:    495 estimated  583.1335    15
#> 447:    496 estimated 1382.9437    20
#> 448:    497 estimated 1390.1938    14
#> 449:    498 estimated  616.8065     4
#> 450:    500 estimated  576.9989    22
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:    47 3492.346
#>  2:    51 3594.474
#>  3:    54 3590.226
#>  4:    70 3492.223
#>  5:    33 3597.132
#>  6:    48 3490.167
#>  7:    55 3583.632
#>  8:    71 3490.622
#>  9:    34 3593.027
#> 10:    52 3599.774
#> 11:    56 3572.501
#> 12:    72 3488.451
#> 13:    57 3566.079
#> 14:    73 3483.620
#> 15:    69 3495.689
#> 16:    46 3519.054
#> 17:    50 3599.356
#> 18:    38 3597.996
#> 19:    65 3512.364
#> 20:    35 3594.677
#> 21:    39 3594.614
#> 22:    66 3511.593
#> 23:    43 3578.933
#> 24:    36 3599.483
#> 25:    61 3531.929
#> 26:    53 3599.838
#> 27:    40 3598.253
#> 28:    58 3551.480
#> 29:    37 3599.988
#> 30:    49 3484.800
#> 31:    42 3584.324
#> 32:    62 3528.028
#> 33:    41 3585.698
#> 34:    59 3541.928
#> 35:    60 3537.981
#> 36:    44 3545.177
#> 37:    64 3514.738
#> 38:    63 3517.001
#> 39:    45 3543.932
#> 40:    68 3506.694
#> 41:    67 3508.648
#> 42:    28 3594.057
#> 43:    25 3590.451
#> 44:    24 3598.980
#> 45:    27 3595.778
#> 46:    23 3598.626
#> 47:    26 3588.365
#> 48:    74 3475.986
#> 49:    75 3599.906
#> 50:    20 3520.205
#> 51:     9 3590.915
#> 52:    31 3599.446
#> 53:     6 3593.274
#> 54:     8 3595.956
#> 55:    12 3560.106
#> 56:     5 3595.215
#> 57:    10 3579.438
#> 58:    32 3599.380
#> 59:    11 3573.461
#> 60:    82 3599.735
#> 61:    84 3596.004
#> 62:    83 3599.729
#> 63:     3 3599.750
#> 64:    80 3486.382
#> 65:    78 3511.628
#> 66:    87 3570.733
#> 67:    88 3560.298
#> 68:    81 3479.106
#> 69:    91 2161.271
#> 70:    89 3549.403
#> 71:    77 3524.976
#> 72:    76 3589.735
#> 73:    85 3585.101
#> 74:    79 3497.982
#> 75:    90 3530.687
#> 76:    86 3579.090
#> 77:     4 3598.878
#> 78:     2 3599.724
#> 79:     7 3596.292
#> 80:    22 3597.935
#> 81:    18 3571.348
#> 82:    15 3587.490
#> 83:    21 3598.826
#> 84:    19 3566.008
#> 85:    16 3582.853
#> 86:    30 3551.579
#> 87:    17 3576.332
#> 88:    29 3566.788
#> 89:    14 3597.365
#> 90:    13 3599.950
#> 91:     1 3472.052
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
#>   1:      1 estimated 1106.8378     1
#>   2:      2 estimated 1090.7922     8
#>   3:      3 estimated  338.6309     6
#>   4:      4 estimated  317.6968     1
#>   5:      5 estimated  318.5413     9
#>  ---                                 
#> 446:    495 estimated  583.1335     4
#> 447:    496 estimated 1382.9437     8
#> 448:    497 estimated 1390.1938     2
#> 449:    498 estimated  616.8065     6
#> 450:    500 estimated  576.9989    10
print(ids[, list(runtime = sum(runtime)), by = chunk])
#>     chunk  runtime
#>     <int>    <num>
#>  1:     1 32293.42
#>  2:     8 32303.58
#>  3:     6 32230.14
#>  4:     9 32233.49
#>  5:     4 32231.33
#>  6:     2 32303.43
#>  7:     3 32229.87
#>  8:     5 32303.15
#>  9:    10 32294.11
#> 10:     7 32230.54
```

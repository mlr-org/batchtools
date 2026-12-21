# Scheduler test containers

Containers with a real scheduler for testing the batchtools cluster functions by hand.
The scheduler backends cannot be tested on CRAN or in the regular CI, so these boxes are meant as an extra check when backend code changes, or before a release.
They are not part of the built package.

Each scheduler has its own directory with a `Dockerfile` and a `run.sh`.
`run.sh` builds the image, installs the current checkout into it and runs the matching test file from `tests/testthat/`.
Those test files are skipped unless the environment variable `BATCHTOOLS_TEST_SCHEDULER` names the scheduler, so a normal `devtools::test()` never needs a scheduler.

Requires docker.

## Slurm

A single container runs munge, `slurmctld` and `slurmd`, acting as head and compute node.
Slurm is built from the SchedMD source tarball.
A `job_submit.lua` plugin prints an `sbatch: INFO: ...` banner on every submission, as some sites do, to check that batch ids are still parsed correctly.

```sh
schedulers/slurm/run.sh                          # run tests/testthat/test_ClusterFunctionsSlurm.R
schedulers/slurm/run.sh --slurm-version 24.11.7  # same against another Slurm release
schedulers/slurm/run.sh --shell                  # interactive shell as user 'tester'
schedulers/slurm/run.sh --accounting             # with job accounting, so that sacct works
```

Checked versions: 25.11.9 (default), 24.11.7, 24.05.8.
Slurm 23.11 and older do not work: they cannot run without cgroups, which are not available in an unprivileged container.
The first build of a version compiles Slurm and takes a few minutes, later runs reuse the cached image.

`--accounting` builds the image `batchtools-slurm:<version>-accounting` from the `accounting` target of the same Dockerfile.
It adds MariaDB and `slurmdbd` to the container and enables `AccountingStorageType=accounting_storage/slurmdbd`, so that `sacct` works.
It also sets `MinJobAge=5`, so finished jobs drop out of `squeue` quickly.
The tests for `makeClusterFunctionsSlurm(sacct = TRUE)` need this image and are skipped in the default one.
The default image stays without accounting, like many sites, and covers the error a misconfigured `sacct = TRUE` gives.

Not covered yet: multiple nodes.

## Adding a scheduler

1. Create `schedulers/<name>/` with a `Dockerfile` and a `run.sh` modelled on the Slurm one.
2. Add `tests/testthat/test_ClusterFunctions<Name>.R`, with `skip_if_not_scheduler("<name>")` at the top of each test.
3. Document it in this file.

Contributions for other schedulers are welcome.

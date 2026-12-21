# Manual live check of the integration branch on a Slurm cluster.
# Run interactively on a login node from ~/batchtools-dev, section by section, and look at the output.
# Every section prints what to expect. Uses the site's batchtools config (cluster functions, template, resources).
#
# Setup (shell, once):
#   module load R
#   R_LIBS_USER= Rscript -e 'install.packages("<path to batchtools-integration.tar.gz or checkout>", repos = NULL, lib = "~/R/batchtools-integration")'
#   or: R CMD INSTALL --preclean -l ~/R/batchtools-integration <checkout>
# Jobs and external testJob() sessions must load that library too, and .libPaths() only affects this session.
# sbatch passes the environment on to the job, so set R_LIBS before starting R, e.g. in ~/batchtools-dev/.envrc:
#   export R_LIBS=$HOME/R/batchtools-integration
# Step through this file, do not source it.

library(batchtools)
library(data.table)
packageVersion("batchtools") # expect the version in DESCRIPTION
stopifnot(identical(find.package("batchtools"), path.expand("~/R/batchtools-integration/batchtools")))

stopifnot(basename(getwd()) == "batchtools-dev")
root = file.path(getwd(), "registries", format(Sys.time(), "%Y%m%d-%H%M%S"))
dir.create(root, recursive = TRUE)
newReg = function(name) makeRegistry(file.path(root, name), seed = 1)

# 0. Jobs load the same batchtools ----------------------------------------------
reg = newReg("libpath")
batchMap(function(x) find.package("batchtools"), 1, reg = reg)
submitJobs(reg = reg)
waitForJobs(reg = reg)
loadResult(1, reg = reg) # expect ~/R/batchtools-integration/batchtools, otherwise stop here

# 1. Batch ids from sbatch --parsable (#337) --------------------------------
reg = newReg("ids")
reg$cluster.functions$name # expect "Slurm"
batchMap(function(x) x^2, 1:4, reg = reg)
ids = findJobs(reg = reg)
ids$chunk = c(1L, 1L, 2L, 3L) # one chunk of 2 jobs, two single jobs
submitJobs(ids, reg = reg)
getJobTable(reg = reg)[, .(job.id, batch.id)] # expect plain numeric ids, jobs 1 and 2 share one
waitForJobs(reg = reg) # expect TRUE
unlist(reduceResultsList(reg = reg)) # expect 1 4 9 16

# stdout and stderr of sbatch now come back separately
res = batchtools::runOSCommand("sbatch", c("--parsable", "--wrap=true", "--time=1", "--mem=10"), stderr = NA)
res$output # expect only the job id
res$stderr # expect whatever the site prints on stderr, often character(0)

# 2. Array jobs ----------------------------------------------------------------
reg = newReg("array")
batchMap(function(x) x + 1, 1:3, reg = reg)
ids = findJobs(reg = reg)
ids$chunk = 1L
submitJobs(ids, resources = list(chunks.as.arrayjobs = TRUE), reg = reg)
getJobTable(reg = reg)[, .(job.id, batch.id)] # expect "<id>_1" .. "<id>_3"
waitForJobs(reg = reg)
unlist(reduceResultsList(reg = reg)) # expect 2 3 4

# 3. Atomic RDS writes on NFS (#316) -------------------------------------------
list.files(file.path(reg$file.dir, c("updates", "results")), pattern = "tmp$", recursive = TRUE) # expect character(0)
sweepRegistry(reg = reg) # expect no errors

# 4. Requeue keeps job files (#280, PR #343) ----------------------------------
reg = newReg("requeue")
batchMap(
  function(x) {
    Sys.sleep(90)
    x
  },
  1,
  reg = reg
)
submitJobs(reg = reg)
list.files(file.path(reg$file.dir, "jobs")) # expect a .rds and a .job file, they stay after the job started
# wait until it runs:
while (nrow(findRunning(reg = reg)) == 0L) {
  Sys.sleep(5)
}
list.files(file.path(reg$file.dir, "jobs")) # still there (before #343 they were deleted at job start)
system(paste("scontrol requeue", getJobTable(reg = reg)$batch.id))
# Slurm keeps a requeued job pending for about 2 minutes (BeginTime), then it starts again.
system(paste("squeue -j", getJobTable(reg = reg)$batch.id)) # expect PD (BeginTime), later R
waitForJobs(reg = reg, timeout = 600) # expect TRUE
loadResult(1, reg = reg) # expect 1
getLog(1, reg = reg) # expect the start lines, twice if the site appends to logs of requeued jobs

# 5. Walltime exceeded --------------------------------------------------------
reg = newReg("timeout")
batchMap(function(x) Sys.sleep(600), 1, reg = reg)
submitJobs(resources = list(walltime = 60), reg = reg)
waitForJobs(reg = reg, timeout = 600) # expect FALSE after Slurm kills the job
getStatus(reg = reg) # expect the job as expired (no result, no error)
tail(getLog(1, reg = reg)) # expect Slurm's "DUE TO TIME LIMIT" line

# 6. killJobs and listing -----------------------------------------------------
reg = newReg("kill")
batchMap(function(x) Sys.sleep(600), 1:2, reg = reg)
submitJobs(reg = reg)
Sys.sleep(30)
getStatus(reg = reg) # expect 2 running (or queued)
killJobs(reg = reg) # expect 2 killed
Sys.sleep(10)
getStatus(reg = reg) # expect 0 running, 0 queued

# 7. Messages and helpers (#260, #239, #341) ----------------------------------
reg = newReg("messages")
batchMap(identity, 1:2, reg = reg)
getLog(1, missing.as.empty = TRUE, reg = reg) # expect character(0), no error
try(getLog(1, reg = reg)) # expect "Log file ... not available"
reg$work.dir = file.path(root, "does-not-exist")
saveRegistry(reg = reg)
submitJobs(1, reg = reg)
waitForJobs(reg = reg)
getErrorMessages(reg = reg) # expect "Work dir does not exist: '<path>' (node: '<node name>')"

tmp = makeRegistry(NA, make.default = FALSE)
batchMap(identity, 1, reg = tmp)
submitJobs(reg = tmp) # expect a warning that the registry is in tempdir()
killJobs(reg = tmp)

# 8. testJob (#275, #289) -----------------------------------------------------
reg = newReg("testjob")
batchMap(function(x) if (x == 2) stop("boom") else x + 1, 1:2, reg = reg)
eval = function(...) "shadowed"
testJob(1, external = TRUE, reg = reg) # expect 2
rm(eval)
# the user's error handler is only kept in interactive sessions (#289)
if (interactive()) {
  options(error = recover)
  testJob(2, reg = reg) # expect to land in recover(), choose 0 to leave
  options(error = NULL)
}

# Cleanup ---------------------------------------------------------------------
# unlink(root, recursive = TRUE)

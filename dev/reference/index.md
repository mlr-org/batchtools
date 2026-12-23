# Package index

## Overview

- [`batchtools`](https://batchtools.mlr-org.com/dev/reference/batchtools-package.md)
  [`batchtools-package`](https://batchtools.mlr-org.com/dev/reference/batchtools-package.md)
  : batchtools: Tools for Computation on Batch Systems
- [`sitrep()`](https://batchtools.mlr-org.com/dev/reference/sitrep.md) :
  Situation Report: Check the Setup of batchtools

## Registry

- [`makeRegistry()`](https://batchtools.mlr-org.com/dev/reference/makeRegistry.md)
  : Registry Constructor
- [`makeExperimentRegistry()`](https://batchtools.mlr-org.com/dev/reference/makeExperimentRegistry.md)
  : ExperimentRegistry Constructor
- [`assertRegistry()`](https://batchtools.mlr-org.com/dev/reference/assertRegistry.md)
  : assertRegistry
- [`loadRegistry()`](https://batchtools.mlr-org.com/dev/reference/loadRegistry.md)
  : Load a Registry from the File System
- [`saveRegistry()`](https://batchtools.mlr-org.com/dev/reference/saveRegistry.md)
  : Store the Registry to the File System
- [`syncRegistry()`](https://batchtools.mlr-org.com/dev/reference/syncRegistry.md)
  : Synchronize the Registry
- [`sweepRegistry()`](https://batchtools.mlr-org.com/dev/reference/sweepRegistry.md)
  : Check Consistency and Remove Obsolete Information
- [`removeRegistry()`](https://batchtools.mlr-org.com/dev/reference/removeRegistry.md)
  : Remove a Registry from the File System
- [`getDefaultRegistry()`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)
  [`setDefaultRegistry()`](https://batchtools.mlr-org.com/dev/reference/getDefaultRegistry.md)
  : Get and Set the Default Registry

## Define Jobs

- [`batchMap()`](https://batchtools.mlr-org.com/dev/reference/batchMap.md)
  : Map Operation for Batch Systems
- [`batchReduce()`](https://batchtools.mlr-org.com/dev/reference/batchReduce.md)
  : Reduce Operation for Batch Systems
- [`batchMapResults()`](https://batchtools.mlr-org.com/dev/reference/batchMapResults.md)
  : Map Over Results to Create New Jobs
- [`addProblem()`](https://batchtools.mlr-org.com/dev/reference/addProblem.md)
  [`removeProblems()`](https://batchtools.mlr-org.com/dev/reference/addProblem.md)
  : Define Problems for Experiments
- [`addAlgorithm()`](https://batchtools.mlr-org.com/dev/reference/addAlgorithm.md)
  [`removeAlgorithms()`](https://batchtools.mlr-org.com/dev/reference/addAlgorithm.md)
  : Define Algorithms for Experiments
- [`addExperiments()`](https://batchtools.mlr-org.com/dev/reference/addExperiments.md)
  : Add Experiments to the Registry

## Submit Jobs

- [`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
  : Submit Jobs to the Batch Systems
- [`batchExport()`](https://batchtools.mlr-org.com/dev/reference/batchExport.md)
  : Export Objects to the Slaves
- [`waitForJobs()`](https://batchtools.mlr-org.com/dev/reference/waitForJobs.md)
  : Wait for Termination of Jobs
- [`chunk()`](https://batchtools.mlr-org.com/dev/reference/chunk.md)
  [`lpt()`](https://batchtools.mlr-org.com/dev/reference/chunk.md)
  [`binpack()`](https://batchtools.mlr-org.com/dev/reference/chunk.md) :
  Chunk Jobs for Sequential Execution
- [`setJobNames()`](https://batchtools.mlr-org.com/dev/reference/JobNames.md)
  [`getJobNames()`](https://batchtools.mlr-org.com/dev/reference/JobNames.md)
  : Set and Retrieve Job Names

## Query Job Information

- [`getStatus()`](https://batchtools.mlr-org.com/dev/reference/getStatus.md)
  : Summarize the Computational Status
- [`findJobs()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findExperiments()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findSubmitted()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findNotSubmitted()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findStarted()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findNotStarted()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findDone()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findNotDone()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findErrors()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findOnSystem()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findRunning()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findQueued()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findExpired()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  [`findTagged()`](https://batchtools.mlr-org.com/dev/reference/findJobs.md)
  : Find and Filter Jobs
- [`getJobTable()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md)
  [`getJobStatus()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md)
  [`getJobResources()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md)
  [`getJobPars()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md)
  [`getJobTags()`](https://batchtools.mlr-org.com/dev/reference/getJobTable.md)
  : Query Job Information
- [`summarizeExperiments()`](https://batchtools.mlr-org.com/dev/reference/summarizeExperiments.md)
  : Quick Summary over Experiments

## Retrieve Results

- [`reduceResults()`](https://batchtools.mlr-org.com/dev/reference/reduceResults.md)
  : Reduce Results
- [`reduceResultsList()`](https://batchtools.mlr-org.com/dev/reference/reduceResultsList.md)
  [`reduceResultsDataTable()`](https://batchtools.mlr-org.com/dev/reference/reduceResultsList.md)
  : Apply Functions on Results
- [`loadResult()`](https://batchtools.mlr-org.com/dev/reference/loadResult.md)
  : Load the Result of a Single Job
- [`unwrap()`](https://batchtools.mlr-org.com/dev/reference/unwrap.md)
  [`flatten()`](https://batchtools.mlr-org.com/dev/reference/unwrap.md)
  : Unwrap Nested Data Frames

## Debugging

- [`resetJobs()`](https://batchtools.mlr-org.com/dev/reference/resetJobs.md)
  : Reset the Computational State of Jobs
- [`testJob()`](https://batchtools.mlr-org.com/dev/reference/testJob.md)
  : Run Jobs Interactively
- [`showLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md)
  [`getLog()`](https://batchtools.mlr-org.com/dev/reference/showLog.md)
  : Inspect Log Files
- [`getErrorMessages()`](https://batchtools.mlr-org.com/dev/reference/getErrorMessages.md)
  : Retrieve Error Messages
- [`grepLogs()`](https://batchtools.mlr-org.com/dev/reference/grepLogs.md)
  : Grep Log Files for a Pattern

## Remove Jobs

- [`killJobs()`](https://batchtools.mlr-org.com/dev/reference/killJobs.md)
  : Kill Jobs
- [`clearRegistry()`](https://batchtools.mlr-org.com/dev/reference/clearRegistry.md)
  : Remove All Jobs
- [`removeExperiments()`](https://batchtools.mlr-org.com/dev/reference/removeExperiments.md)
  : Remove Experiments

## Additional objects

- [`makeJob()`](https://batchtools.mlr-org.com/dev/reference/JobExperiment.md)
  : Jobs and Experiments
- [`makeJobCollection()`](https://batchtools.mlr-org.com/dev/reference/JobCollection.md)
  : JobCollection Constructor

## Cluster functions: in the R session

Jobs run in the R session that submits them or in its child processes.
Keep the session open until all jobs have finished.

- [`makeClusterFunctionsInteractive()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsInteractive.md)
  : ClusterFunctions for Sequential Execution in the Running R Session
- [`makeClusterFunctionsMulticore()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsMulticore.md)
  : ClusterFunctions for Parallel Multicore Execution
- [`makeClusterFunctionsSocket()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSocket.md)
  : ClusterFunctions for Parallel Socket Execution

## Cluster functions: background processes

Jobs run as background processes without a queue.
[`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
returns after the last job has started, then the session can be closed.

- [`makeClusterFunctionsSSH()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSSH.md)
  : ClusterFunctions for Remote SSH Execution
- [`Worker`](https://batchtools.mlr-org.com/dev/reference/Worker.md) :
  Create a Linux-Worker
- [`makeClusterFunctionsDocker()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsDocker.md)
  : ClusterFunctions for Docker

## Cluster functions: schedulers

Jobs go to the queue of a scheduler. The session can be closed as soon
as
[`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md)
has returned.

- [`makeClusterFunctionsSlurm()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSlurm.md)
  : ClusterFunctions for Slurm Systems
- [`makeClusterFunctionsSGE()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsSGE.md)
  : ClusterFunctions for SGE Systems
- [`makeClusterFunctionsLSF()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsLSF.md)
  : ClusterFunctions for LSF Systems
- [`makeClusterFunctionsOpenLava()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsOpenLava.md)
  : ClusterFunctions for OpenLava
- [`makeClusterFunctionsTORQUE()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsTORQUE.md)
  : ClusterFunctions for OpenPBS/TORQUE Systems
- [`makeClusterFunctionsHyperQueue()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctionsHyperQueue.md)
  : ClusterFunctions for HyperQueue

## Writing your own cluster functions

- [`makeClusterFunctions()`](https://batchtools.mlr-org.com/dev/reference/makeClusterFunctions.md)
  : ClusterFunctions Constructor
- [`cfKillJob()`](https://batchtools.mlr-org.com/dev/reference/cfKillJob.md)
  : Cluster Functions Helper to Kill Batch Jobs
- [`cfBrewTemplate()`](https://batchtools.mlr-org.com/dev/reference/cfBrewTemplate.md)
  : Cluster Functions Helper to Write Job Description Files
- [`cfReadBrewTemplate()`](https://batchtools.mlr-org.com/dev/reference/cfReadBrewTemplate.md)
  : Cluster Functions Helper to Parse a Brew Template
- [`cfHandleUnknownSubmitError()`](https://batchtools.mlr-org.com/dev/reference/cfHandleUnknownSubmitError.md)
  : Cluster Functions Helper to Handle Unknown Errors
- [`makeSubmitJobResult()`](https://batchtools.mlr-org.com/dev/reference/makeSubmitJobResult.md)
  : Create a SubmitJobResult
- [`runHook()`](https://batchtools.mlr-org.com/dev/reference/runHook.md)
  : Trigger Evaluation of Custom Function
- [`runOSCommand()`](https://batchtools.mlr-org.com/dev/reference/runOSCommand.md)
  : Run OS Commands on Local or Remote Machines

## Miscellaneous

- [`addJobTags()`](https://batchtools.mlr-org.com/dev/reference/Tags.md)
  [`removeJobTags()`](https://batchtools.mlr-org.com/dev/reference/Tags.md)
  [`getUsedJobTags()`](https://batchtools.mlr-org.com/dev/reference/Tags.md)
  : Add or Remove Job Tags
- [`btlapply()`](https://batchtools.mlr-org.com/dev/reference/btlapply.md)
  [`btmapply()`](https://batchtools.mlr-org.com/dev/reference/btlapply.md)
  : Synchronous Apply Functions
- [`ijoin()`](https://batchtools.mlr-org.com/dev/reference/JoinTables.md)
  [`ljoin()`](https://batchtools.mlr-org.com/dev/reference/JoinTables.md)
  [`rjoin()`](https://batchtools.mlr-org.com/dev/reference/JoinTables.md)
  [`ojoin()`](https://batchtools.mlr-org.com/dev/reference/JoinTables.md)
  [`sjoin()`](https://batchtools.mlr-org.com/dev/reference/JoinTables.md)
  [`ajoin()`](https://batchtools.mlr-org.com/dev/reference/JoinTables.md)
  [`ujoin()`](https://batchtools.mlr-org.com/dev/reference/JoinTables.md)
  : Inner, Left, Right, Outer, Semi and Anti Join for Data Tables
- [`execJob()`](https://batchtools.mlr-org.com/dev/reference/execJob.md)
  : Execute a Single Job
- [`doJobCollection()`](https://batchtools.mlr-org.com/dev/reference/doJobCollection.md)
  : Execute Jobs of a JobCollection
- [`estimateRuntimes()`](https://batchtools.mlr-org.com/dev/reference/estimateRuntimes.md)
  [`print(`*`<RuntimeEstimate>`*`)`](https://batchtools.mlr-org.com/dev/reference/estimateRuntimes.md)
  : Estimate Remaining Runtimes

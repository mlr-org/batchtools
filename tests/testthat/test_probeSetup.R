test_that("job runs with a local backend and leaves nothing behind", {
  local_clean_setup()
  write_conf("cluster.functions = makeClusterFunctionsInteractive()")
  set.seed(1)
  seed = .Random.seed
  x = probeSetup()
  expect_s3_class(x, "SetupProbe")
  expect_equal(x$status, "ok")
  expect_equal(x$backend, "Interactive")
  expect_identical(x$problems, character(0))
  expect_identical(x$notes, character(0))
  expect_identical(x$file.dir, NA_character_)
  expect_match(x$steps[["Finished"]], "yes")
  expect_match(x$steps[["Started"]], Sys.info()[["nodename"]], fixed = TRUE)
  expect_match(x$log, "[batchtools job.id=1]", fixed = TRUE, all = FALSE)
  expect_identical(.Random.seed, seed)
  expect_false(fs::dir_exists(".batchtools-test"))
  expect_null(batchtools$default.registry)
  expect_output(print(x), "on this machine, not on a cluster")
})

test_that("no configuration file", {
  local_clean_setup()
  x = probeSetup()
  expect_equal(x$status, "ok")
  expect_output(print(x), "none found")
})

test_that("configuration is run once and its settings apply to the job", {
  local_clean_setup()
  write_conf(
    "cat('x', file = 'runs', append = TRUE)",
    "default.resources = list(walltime = 60)",
    "source = 'def.R'"
  )
  writeLines("cat('sourced')", "def.R")
  x = probeSetup(resources = list(ncpus = 1))
  expect_equal(x$status, "ok")
  expect_equal(readLines("runs", warn = FALSE), "x")
  expect_match(x$log, "sourced", all = FALSE)
  expect_equal(x$resources, list(ncpus = 1, walltime = 60))
})

test_that("broken configuration stops before a job is submitted", {
  local_clean_setup()
  write_conf("stop('broken config')")
  x = probeSetup()
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "broken config"))
  expect_true(has_problem(x, "sitrep()"))
  expect_false(fs::dir_exists(".batchtools-test"))
  expect_output(print(x), "broken config")
})

test_that("skipped configuration file is a problem", {
  skip_on_os("windows")
  local_clean_setup()
  write_conf("")
  fs::file_chmod("batchtools.conf.R", "000")
  skip_if(fs::file_access("batchtools.conf.R", "read"), "running as root")
  x = probeSetup()
  expect_equal(x$status, "ok")
  expect_true(has_problem(x, "cannot be read"))
})

test_that("working directory is not writable", {
  skip_on_os("windows")
  d = local_clean_setup()
  fs::file_chmod(d, "555")
  withr::defer(fs::file_chmod(d, "755"))
  skip_if(fs::file_access(d, "write"), "running as root")
  x = probeSetup()
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "cannot be created"))
  expect_identical(x$file.dir, NA_character_)
})

test_that("explainProbe", {
  bt = c("### [bt]: This is batchtools v0.10.0", "### [bt]: Starting job [batchtools job.id=1]")
  explain = function(status, log = NULL, ...) {
    state = list(status = status, batch.id = "7", error = NA_character_, seconds = NA_real_, log = log, result = NULL)
    explainProbe(insert(state, list(...)), "Slurm", "/some/dir")
  }
  expect_failed = function(x, pattern) {
    expect_equal(x$status, "failed")
    expect_length(x$problems, 1)
    expect_match(x$problems, pattern, fixed = TRUE)
  }

  x = explain("expired")
  expect_failed(x, "probably cannot access")
  expect_failed(x, "/some/dir")
  expect_failed(explain("expired", "slurm_script: line 15: Rscript: command not found"), "R was not found")
  expect_failed(explain("expired", "sh: 1: /opt/R/bin/Rscript: not found"), "R was not found")
  expect_failed(
    explain("expired", c("module: command not found", "Rscript: command not found")),
    "R was not found"
  )
  for (quotes in list(c("\u2018", "\u2019"), c("'", "'"))) {
    log = sprintf("there is no package called %sbatchtools%s", quotes[1L], quotes[2L])
    expect_failed(explain("expired", log), "batchtools is not installed")
  }
  for (log in list("module: command not found", character(0))) {
    expect_failed(explain("expired", log), "before batchtools started")
  }
  expect_failed(
    explain("expired", c(bt, "slurmstepd: error: *** JOB 7 ON c1 CANCELLED AT 2026-12-22 DUE TO TIME LIMIT ***")),
    "walltime"
  )
  # messages in the language of the user
  expect_failed(explain("expired", "slurm_script: Zeile 15: Rscript: Kommando nicht gefunden."), "R was not found")
  expect_failed(explain("expired", "es gibt kein Paket namens 'batchtools'"), "batchtools is not installed")
  expect_failed(explain("expired", "there is no package called 'data.table'"), "'data.table'")
  log = "/opt/R/lib/R/bin/exec/R: error while loading shared libraries: libblas.so.3: No such file or directory"
  expect_failed(explain("expired", log), "libblas.so.3")
  expect_failed(explain("expired", c("Error: package or namespace load failed", "Halted")), "R started")
  expect_failed(explain("expired", c(bt, "TERM_OWNER: job killed by owner.")), "TERM_OWNER")
  expect_failed(explain("expired", c(bt, "TERM_CPULIMIT: job killed after reaching LSF CPU usage limit.")), "CPU time")
  expect_failed(explain("expired", c(bt, "TERM_MEMLIMIT: job killed after reaching memory limit.")), "more memory")
  # reached before batchtools started
  expect_failed(explain("expired", "error: *** JOB 7 ON c1 CANCELLED DUE TO TIME LIMIT ***"), "walltime")
  expect_failed(
    explain("expired", c(bt, "slurm_script: line 15:  123 Killed   Rscript -e")),
    "probably because it needed more memory"
  )
  expect_failed(
    explain("expired", c(bt, "slurmstepd: error: Detected 1 oom_kill event")),
    "probably because it needed more memory"
  )
  expect_failed(explain("expired", bt), "stopped before it was finished")

  expect_failed(explain("error", bt, error = "Error loading registry dependencies: foo"), "dependencies: foo")
  expect_failed(explain("done", bt, seconds = 1), "result")

  for (status in c("queued", "running")) {
    x = explain(status)
    expect_equal(x$status, "pending")
    expect_length(x$problems, 0)
  }

  job = list(node = "c1", R = as.character(getRversion()), batchtools = as.character(packageVersion("batchtools")))
  x = explain("done", bt, seconds = 1, result = job)
  expect_equal(x$status, "ok")
  expect_length(c(x$problems, x$notes), 0)
  x = explain("done", bt, seconds = 1, result = insert(job, list(R = "3.1.0", batchtools = "0.9.7")))
  expect_equal(x$status, "ok")
  expect_length(x$problems, 0)
  expect_match(x$notes, "3.1.0", fixed = TRUE, all = FALSE)
  expect_match(x$notes, "0.9.7", fixed = TRUE, all = FALSE)
  # patch versions of R are compatible
  patch = sprintf("%s.99", sub("\\.[0-9]+$", "", getRversion()))
  expect_length(explain("done", bt, seconds = 1, result = insert(job, list(R = patch)))$notes, 0)
})

test_that("failed job shows the end of its log and keeps the folder until the next call", {
  local_clean_setup()
  write_conf("packages = 'notInstalled'")
  x = probeSetup()
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "notInstalled"))
  expect_true(fs::dir_exists(".batchtools-test"))
  expect_equal(x$file.dir, as.character(fs::path_abs(".batchtools-test")))
  expect_equal(readLines(".batchtools-test/.gitignore"), "*")
  out = capture.output(print(x))
  expect_match(out, ".batchtools-test", fixed = TRUE, all = FALSE)
  expect_match(out, tail(x$log, 1), fixed = TRUE, all = FALSE)

  write_conf("")
  x = probeSetup()
  expect_equal(x$status, "ok")
  expect_false(fs::dir_exists(".batchtools-test"))
})

test_that("only the last lines of the log are printed", {
  x = setClasses(
    list(
      status = "failed",
      registry = NA_character_,
      backend = "Slurm",
      workers = NULL,
      steps = c(Finished = "no"),
      problems = "foo",
      notes = character(0),
      log = sprintf("line%i.", 1:9),
      file.dir = "/some/dir"
    ),
    "SetupProbe"
  )
  out = capture.output(print(x))
  expect_equal(sum(grepl("line[0-9]\\.", out)), 5)
  expect_match(out, "line9.", fixed = TRUE, all = FALSE)
})

test_that("submission error", {
  local_clean_setup()
  # fails when the template is brewed, so no scheduler is needed
  write_conf(
    "cf = makeClusterFunctionsSlurm('slurm-simple', scheduler.latency = 0, fs.latency = 0)",
    "cf$listJobsQueued = cf$listJobsRunning = NULL",
    "cluster.functions = cf"
  )
  x = probeSetup(resources = list(ncpus = 1))
  expect_equal(x$status, "failed")
  expect_match(x$steps[["Submitted"]], "no")
  expect_true(has_problem(x, "Resource 'walltime' is not set"))
  expect_match(x$steps[["Resources"]], "ncpus = 1", fixed = TRUE)
  expect_true(fs::dir_exists(".batchtools-test"))

  skip_on_os("windows")
  x = probeSetup(resources = list(ncpus = 1, memory = 100, walltime = 60))
  expect_true(has_problem(x, "sbatch"))
  expect_false(has_problem(x, "walltime' is not set"))
})

test_that("queued job stays pending and can be continued, restarted and cancelled", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  x = probeSetup(timeout = 1)
  expect_equal(x$status, "pending")
  expect_identical(x$problems, character(0))
  expect_equal(x$batch.id, "101")
  expect_match(x$steps[["Started"]], "queue")
  expect_output(print(x), "probeSetup(pending = \"cancel\")", fixed = TRUE)
  expect_output(print(x), x$file.dir, fixed = TRUE)

  queue$start()
  x = probeSetup(timeout = 0)
  expect_equal(x$steps[["Started"]], "yes")
  batchtools$probe = NULL # as in a new R session
  x = probeSetup(timeout = 0)
  expect_equal(x$status, "pending")
  expect_equal(x$batch.id, "101")
  expect_equal(queue$submitted(), 1)
  expect_length(x$notes, 0)
  expect_match(probeSetup(list(ncpus = 2), timeout = 0)$notes, "'resources'", fixed = TRUE)

  x = probeSetup(timeout = 0, pending = "restart")
  expect_equal(x$batch.id, "102")
  expect_equal(queue$cancelled(), "101")

  batchtools$probe = NULL
  x = probeSetup(pending = "cancel")
  expect_equal(x$status, "cancelled")
  expect_equal(queue$cancelled(), c("101", "102"))
  expect_false(fs::dir_exists(".batchtools-test"))
  # nothing to cancel is not an error
  x = probeSetup(pending = "cancel")
  expect_equal(x$status, "cancelled")
  expect_output(print(x), "cancelled")
  expect_equal(queue$submitted(), 2)
})

test_that("pending job which is gone at the next call", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  probeSetup(timeout = 0)
  queue$vanish()
  x = probeSetup(timeout = 0)
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "probably cannot access"))
  # a failed probe is replaced
  x = probeSetup(timeout = 0)
  expect_equal(x$status, "pending")
  expect_equal(x$batch.id, "102")
  expect_length(queue$cancelled(), 0)
})

test_that("folder which was not created by probeSetup() is not touched", {
  local_clean_setup()
  fs::dir_create(".batchtools-test/registry")
  writeLines("foo", ".batchtools-test/registry/bar")
  for (pending in c("continue", "restart", "cancel")) {
    expect_error(probeSetup(pending = pending), "was not created by probeSetup()", fixed = TRUE)
  }
  expect_equal(readLines(".batchtools-test/registry/bar"), "foo")
})

test_that("symbolic link inside the folder is not followed", {
  skip_on_os("windows")
  local_clean_setup()
  fs::dir_create(c("other", ".batchtools-test"))
  writeLines("foo", "other/bar")
  saveRDS(list(created.by = "probeSetup", status = "failed"), ".batchtools-test/probe.rds")
  fs::link_create(fs::path_abs("other"), ".batchtools-test/registry")
  expect_equal(probeSetup()$status, "ok")
  expect_equal(readLines("other/bar"), "foo")
})

test_that("symbolic link is not followed", {
  skip_on_os("windows")
  local_clean_setup()
  fs::dir_create("other")
  saveRDS(list(created.by = "probeSetup", status = "failed"), "other/probe.rds")
  fs::link_create(fs::path_abs("other"), ".batchtools-test")
  expect_error(probeSetup(), "was not created by probeSetup()", fixed = TRUE)
  expect_true(fs::file_exists("other/probe.rds"))
})

test_that("backend changed while a job is pending", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  probeSetup(timeout = 0)
  slurm = readLines("batchtools.conf.R")
  write_conf("cluster.functions = makeClusterFunctionsInteractive()")
  for (pending in c("continue", "restart", "cancel")) {
    expect_error(probeSetup(pending = pending), "job 101.*Slurm.*Interactive")
  }
  expect_length(queue$cancelled(), 0)
  write_conf(slurm)
  expect_equal(probeSetup(pending = "cancel")$status, "cancelled")
  expect_equal(queue$cancelled(), "101")
})

test_that("broken configuration does not touch a pending job", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  probeSetup(timeout = 0)
  slurm = readLines("batchtools.conf.R")
  write_conf("stop('broken config')")
  x = probeSetup(pending = "cancel")
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "broken config"))
  expect_match(x$notes, "still pending")
  write_conf(slurm)
  expect_equal(probeSetup(timeout = 0)$batch.id, "101")
})

test_that("submission stops at the timeout", {
  skip_on_os("windows")
  queue = local_fake_scheduler("sleep = 0")
  queue$fail("sbatch", "Socket timed out on send/recv operation")
  time = system.time(x <- probeSetup(timeout = 1))[["elapsed"]]
  expect_lt(time, 20)
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "did not accept the job"))
  expect_true(has_problem(x, "Socket timed out"))
  expect_true(has_problem(x, "try again later"))
  queue$repair("sbatch")
  expect_equal(probeSetup(timeout = 0)$status, "pending")
})

test_that("interrupted wait can be continued", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  interrupt = structure(class = c("interrupt", "condition"), list(message = "", call = NULL))
  with_mocked_bindings(
    tryCatch(probeSetup(), interrupt = function(e) NULL),
    getProbeState = function(...) stop(interrupt),
    .package = "batchtools"
  )
  batchtools$probe = NULL
  x = probeSetup(timeout = 0)
  expect_equal(x$status, "pending")
  expect_equal(x$batch.id, "101")
  expect_equal(queue$submitted(), 1)
})

test_that("interrupted before the job was submitted", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  interrupt = structure(class = c("interrupt", "condition"), list(message = "", call = NULL))
  with_mocked_bindings(
    tryCatch(probeSetup(), interrupt = function(e) NULL),
    submitJobs = function(...) stop(interrupt),
    .package = "batchtools"
  )
  x = probeSetup(timeout = 0)
  expect_equal(x$batch.id, "101")
  expect_equal(queue$submitted(), 1)
})

test_that("files which arrive late", {
  local_clean_setup()
  # the job is gone at once, its files are only there after some queries
  write_conf(
    "state = new.env()",
    "state$n = 0",
    "cluster.functions = makeClusterFunctions('Late',",
    "  submitJob = function(reg, jc) { state$jc = jc; makeSubmitJobResult(0L, 'job1') },",
    "  listJobsRunning = function(reg) {",
    "    state$n = state$n + 1",
    "    if (state$n == 3) doJobCollection(state$jc, output = state$jc$log.file)",
    "    character(0)",
    "  },",
    "  store.job.collection = FALSE, fs.latency = 20)"
  )
  x = probeSetup(timeout = 0)
  expect_equal(x$status, "ok")
})

test_that("jobs cannot be listed", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  probeSetup(timeout = 0)
  queue$fail("squeue", "slurm_load_jobs error")
  x = probeSetup(timeout = 60)
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "slurm_load_jobs error"))
  expect_true(has_problem(x, "101"))
  expect_true(fs::dir_exists(".batchtools-test"))
  # still known, so it can be cancelled later
  queue$repair("squeue")
  expect_equal(probeSetup(pending = "cancel")$status, "cancelled")
  expect_equal(queue$cancelled(), "101")
})

test_that("job cannot be cancelled", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  probeSetup(timeout = 0)
  queue$fail("scancel", "")
  expect_error(probeSetup(pending = "cancel"), "101")
  expect_true(fs::dir_exists(".batchtools-test"))
  queue$repair("scancel")
  expect_equal(probeSetup(pending = "cancel")$status, "cancelled")
})

test_that("jobs of Multicore are only known to the same session", {
  skip_on_os(c("windows", "solaris"))
  local_clean_setup()
  write_conf(
    "cluster.functions = makeClusterFunctionsMulticore(1)",
    "source = 'wait.R'"
  )
  writeLines("while (!file.exists('go')) Sys.sleep(0.1)", "wait.R")
  expect_equal(probeSetup(timeout = 0)$status, "pending")
  writeLines("", "go")
  expect_equal(probeSetup(timeout = 60)$status, "ok")
})

test_that("settings of an existing registry", {
  local_clean_setup()
  write_conf("stop('not used')")
  fs::dir_create("project")
  reg = makeRegistry(fs::path_abs("project/reg"), conf.file = NA_character_, make.default = FALSE)
  reg$default.resources = list(walltime = 60)
  reg$packages = "notInstalled"
  saveRegistry(reg)

  for (writeable in c(TRUE, FALSE)) {
    reg$writeable = writeable
    before = as.list.environment(reg, all.names = TRUE)
    status = data.table::copy(reg$status)
    files = function() fs::dir_info(reg$file.dir, recurse = TRUE)[, c("path", "size", "modification_time")]
    files.before = files()
    x = probeSetup(reg = reg)
    expect_equal(x$status, "failed")
    expect_true(has_problem(x, "notInstalled"))
    expect_equal(x$resources, list(walltime = 60))
    expect_equal(x$file.dir, as.character(fs::path_abs("project/.batchtools-test")))
    expect_output(print(x), "project/reg", fixed = TRUE)
    expect_false(fs::dir_exists(".batchtools-test"))
    after = as.list.environment(reg, all.names = TRUE)
    expect_identical(after[order(names(after))], before[order(names(before))])
    expect_equal(reg$status, status)
    expect_identical(files(), files.before)
  }

  expect_error(probeSetup(reg = "foo"), "Registry")
  # the default registry is not used
  batchtools$default.registry = reg
  expect_true(has_problem(probeSetup(), "not used"))
})

test_that("pending job of an existing registry", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  reg = makeRegistry(fs::path_abs("reg"), make.default = FALSE)
  x = probeSetup(timeout = 0, reg = reg)
  expect_equal(x$status, "pending")
  expect_output(print(x), "probeSetup(pending = \"cancel\", reg = reg)", fixed = TRUE)
  expect_output(print(x), "probeSetup(reg = reg)", fixed = TRUE)
  expect_equal(nrow(reg$status), 0)
  expect_equal(probeSetup(pending = "cancel", reg = reg)$status, "cancelled")
  expect_equal(queue$cancelled(), "101")
})

test_that("wrong backend in a new session, then the right one again", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  probeSetup(timeout = 0)
  batchtools$probe = NULL
  slurm = readLines("batchtools.conf.R")
  write_conf("cluster.functions = makeClusterFunctionsInteractive()")
  expect_error(probeSetup(), "job 101")
  write_conf(slurm)
  expect_equal(probeSetup(timeout = 0)$status, "pending")
  expect_equal(probeSetup(pending = "cancel")$status, "cancelled")
  expect_equal(queue$cancelled(), "101")
})

test_that("corrected configuration is used for a pending job", {
  skip_on_os("windows")
  local_fake_scheduler()
  probeSetup(timeout = 0)
  conf = readLines("batchtools.conf.R")
  write_conf(conf, "cluster.functions$listJobsRunning = function(reg) stop('wrong states')")
  expect_true(has_problem(probeSetup(timeout = 0), "wrong states"))
  write_conf(conf)
  expect_equal(probeSetup(timeout = 0)$status, "pending")
})

test_that("job which is not found is not reported as cancelled without a note", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  probeSetup(timeout = 0)
  queue$vanish()
  x = probeSetup(pending = "cancel")
  expect_equal(x$status, "cancelled")
  expect_match(x$notes, "101 was not found, so nothing was cancelled")
  expect_length(queue$cancelled(), 0)
})

test_that("job of Multicore in another session", {
  skip_on_os(c("windows", "solaris"))
  local_clean_setup()
  write_conf("cluster.functions = makeClusterFunctionsMulticore(1)", "source = 'wait.R'")
  writeLines("while (!file.exists('go')) Sys.sleep(0.1)", "wait.R")
  probeSetup(timeout = 0)
  batchtools$probe = NULL
  x = probeSetup(timeout = 0)
  expect_equal(x$status, "failed")
  expect_true(has_problem(x, "another R session"))
  writeLines("", "go")
  Sys.sleep(2)
  expect_equal(probeSetup(timeout = 0)$status, "ok")
})

test_that("folder of another user", {
  local_clean_setup()
  fs::dir_create(".batchtools-test")
  saveRDS(list(created.by = "probeSetup", status = "failed", user = "colleague"), ".batchtools-test/probe.rds")
  expect_error(probeSetup(), "colleague")
  expect_true(fs::dir_exists(".batchtools-test"))
})

test_that("no timeout", {
  local_clean_setup()
  write_conf("")
  expect_equal(probeSetup(timeout = Inf)$status, "ok")
  expect_message(withr::with_options(list(batchtools.verbose = TRUE), probeSetup(timeout = Inf)), "until it is done")
})

test_that("folder cannot be filled", {
  local_clean_setup()
  write_conf("")
  with_mocked_bindings(
    x <- probeSetup(),
    saveProbeInfo = function(...) stop("disk full"),
    .package = "batchtools"
  )
  expect_true(has_problem(x, "disk full"))
  expect_equal(probeSetup()$status, "ok")
})

test_that("working directory was deleted", {
  skip_on_os(c("windows", "solaris"))
  d = local_clean_setup()
  gone = fs::dir_create("gone")
  withr::with_dir(gone, {
    fs::dir_delete(fs::path(d, "gone"))
    expect_error(probeSetup(), "working directory does not exist")
  })
})

test_that("interrupt during the submission does not lose the job", {
  skip_on_os("windows")
  queue = local_fake_scheduler()
  # raised by submitJobs() right after the scheduler accepted the job
  write_conf(
    readLines("batchtools.conf.R"),
    "cluster.functions$hooks = list(post.submit.job = function(reg, ...) if (file.exists('int')) stop(structure(class = c('interrupt', 'condition'), list(message = '', call = NULL))))"
  )
  writeLines("", "int")
  tryCatch(probeSetup(), interrupt = function(e) NULL)
  fs::file_delete("int")
  expect_equal(probeSetup(timeout = 0)$batch.id, "101")
  expect_equal(queue$submitted(), 1)
})

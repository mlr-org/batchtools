brewBips = function(resources = list(), ids = 1L, array.jobs = FALSE) {
  reg = makeTestRegistry()
  batchMap(identity, seq_len(max(ids)), reg = reg)
  jc = makeJobCollection(ids, resources = resources, reg = reg)
  jc$array.jobs = array.jobs
  readLines(cfBrewTemplate(reg, cfReadBrewTemplate(findTemplateFile("slurm-bips"), "##"), jc))
}

test_that("slurm-bips template renders defaults", {
  lines = brewBips()
  expect_true(all(
    c(
      "#SBATCH --qos='medium'",
      "#SBATCH --time=1440",
      "#SBATCH --ntasks=1",
      "#SBATCH --cpus-per-task=1",
      "#SBATCH --mem=1024"
    ) %in%
      lines
  ))
  expect_false(any(startsWith(lines, "##")))
  # shQuote() quotes differently on Windows
  expect_true(any(grepl("Rscript[\"']? -e 'batchtools::doJobCollection", lines)))
})

test_that("slurm-bips template derives time and QoS", {
  expect_true(all(c("#SBATCH --time=60", "#SBATCH --qos='short'") %in% brewBips(list(walltime = 3600L))))
  expect_true(all(c("#SBATCH --time=2880", "#SBATCH --qos='long'") %in% brewBips(list(walltime = 21600L, days = 2))))
  expect_true("#SBATCH --time=90" %in% brewBips(list(hours = 1.5)))
  expect_true("#SBATCH --time=60" %in% brewBips(list(qos = "short")))
  expect_error(brewBips(list(walltime = 21600L, qos = "short")), "walltime = NULL")
  expect_error(brewBips(list(qos = "bogus")), "Invalid QoS")
})

test_that("slurm-bips template checks memory options", {
  lines = brewBips(list(memory = NULL, mem_per_cpu = 2048L))
  expect_true("#SBATCH --mem-per-cpu=2048" %in% lines)
  expect_false(any(startsWith(lines, "#SBATCH --mem=")))
  expect_error(brewBips(list(memory = 1024L, mem_per_cpu = 2048L)), "memory = NULL")
})

test_that("slurm-bips template throttles array jobs", {
  expect_true("#SBATCH --array=1-3" %in% brewBips(ids = 1:3, array.jobs = TRUE))
  expect_true("#SBATCH --array=1-3%2" %in% brewBips(list(array.throttle = 2L), ids = 1:3, array.jobs = TRUE))
  expect_false(any(grepl("--array", brewBips(list(array.throttle = 2L)), fixed = TRUE)))
})

test_that("slurm-bips template selects the GPU partition", {
  expect_true("#SBATCH --partition='gpu'" %in% brewBips(list(gpus = 1L, partition = "compute")))
  expect_true("#SBATCH --partition='gpu'" %in% brewBips(list(gpus = 1L)))
  lines = brewBips(list(partition = "gpu"))
  expect_true("#SBATCH --partition='gpu'" %in% lines)
  expect_false(any(grepl("--gpus", lines, fixed = TRUE)))
})

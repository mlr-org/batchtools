required = list(
  "slurm-simple" = c("ncpus", "walltime", "memory"),
  "sge-simple" = "queue",
  "lsf-simple" = c("queue", "walltime", "memory"),
  "openlava-simple" = c("queue", "walltime", "memory")
)
resources = list(ncpus = 2L, walltime = 3600L, memory = 1024L, queue = "default")

brewTemplate = function(template, resources, reg) {
  jc = makeJobCollection(1, resources = resources, reg = reg)
  text = cfReadBrewTemplate(findTemplateFile(template), "##")
  cfBrewTemplate(reg, text, jc)
}

test_that("example templates render with all required resources", {
  reg = makeTestRegistry()
  batchMap(identity, 1, reg = reg)

  for (template in names(required)) {
    fn = brewTemplate(template, resources, reg)
    expect_true(fs::file_exists(fn), info = template)
  }
})

test_that("example templates stop if a required resource is missing", {
  reg = makeTestRegistry()
  batchMap(identity, 1, reg = reg)

  for (template in names(required)) {
    for (r in required[[template]]) {
      res = resources[setdiff(names(resources), r)]
      expect_error(
        brewTemplate(template, res, reg),
        sprintf("Resource '%s' is not set", r),
        info = sprintf("%s: %s", template, r)
      )
    }
  }
})

test_that("example templates keep thread exports and Rscript on separate lines", {
  reg = makeTestRegistry()
  batchMap(identity, 1, reg = reg)

  for (template in names(required)) {
    lines = readLines(brewTemplate(template, c(resources, list(omp.threads = 2L, blas.threads = 3L)), reg))
    expect_true(
      all(c("export OMP_NUM_THREADS=2", "export OPENBLAS_NUM_THREADS=3", "export MKL_NUM_THREADS=3") %in% lines),
      info = template
    )
    expect_true(any(startsWith(lines, "Rscript")), info = template)
  }
})

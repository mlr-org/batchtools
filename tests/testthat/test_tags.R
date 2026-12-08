test_that("tags work", {
  reg = makeTestRegistry()
  batchMap(identity, 1:10, reg = reg)
  expect_equal(getUsedJobTags(reg = reg), character())
  expect_data_table(findTagged(tags = "foo", reg = reg), nrows = 0, ncols = 1)
  expect_data_table(removeJobTags(reg = reg, tags = "foo"), nrows = 0, ncols = 1)

  expect_data_table(addJobTags(1:4, "walltime", reg = reg), nrows = 4, key = "job.id")
  expect_data_table(addJobTags(3:7, "broken", reg = reg), nrows = 5, key = "job.id")
  expect_set_equal(getUsedJobTags(reg = reg), c("walltime", "broken"))
  expect_set_equal(getUsedJobTags(1:2, reg = reg), c("walltime"))

  addJobTags(tags = c("foo", "bar"), reg = reg)
  x = getJobTags(reg = reg)
  expect_true(all(stri_detect_fixed(x$tags, "foo")))
  expect_true(all(stri_detect_fixed(x$tags, "bar")))
  x = removeJobTags(tags = c("foo", "bar"), reg = reg)
  expect_data_table(x, ncols = 1, nrows = 10, key = "job.id")
  x = getJobTags(reg = reg)
  expect_false(any(stri_detect_fixed(x$tags, "foo"), na.rm = TRUE))
  expect_false(any(stri_detect_fixed(x$tags, "bar"), na.rm = TRUE))

  x = getJobTags(reg = reg)
  expect_data_table(x, nrows = 10, ncols = 2, key = "job.id")
  expect_character(x$tags, min.len = 1L)

  x = findTagged(tags = "broken", reg = reg)
  expect_data_table(x, nrows = 5, ncols = 1, key = "job.id")
  expect_equal(x$job.id, 3:7)

  x = findTagged(tags = "whoops", reg = reg)
  expect_data_table(x, nrows = 0, ncols = 1, key = "job.id")

  x = removeJobTags(9:3, "walltime", reg = reg)
  expect_data_table(x, ncols = 1, nrows = 2, key = "job.id")
  expect_equal(x$job.id, 3:4)
  x = getJobTags(reg = reg)
  expect_equal(x$tags, c(rep("walltime", 2), rep("broken", 5), rep(NA_character_, 3)))

  checkTables(reg)
})

test_that("batchMap passes an argument named tags to the function", {
  reg = makeTestRegistry()
  ids = batchMap(function(tags) tags, tags = c("a", "b"), reg = reg)
  expect_data_table(ids, nrows = 2L)
  expect_data_table(reg$tags, nrows = 0L)
})

test_that("addExperiments tags new jobs (#120)", {
  reg = makeTestExperimentRegistry()
  addProblem("p1", data = 1, reg = reg)
  addAlgorithm("a1", fun = function(job, data, instance, x) x, reg = reg)
  ids = addExperiments(algo.designs = list(a1 = data.table(x = 1:2)), tags = "first", reg = reg)
  expect_equal(findTagged("first", reg = reg)$job.id, ids$job.id)

  # duplicates are skipped and not tagged
  ids = addExperiments(algo.designs = list(a1 = data.table(x = 2:3)), tags = c("second", "more"), reg = reg)
  expect_equal(ids$job.id, 3L)
  expect_equal(findTagged("second", reg = reg)$job.id, 3L)
  expect_equal(findTagged("more", reg = reg)$job.id, 3L)
  expect_equal(findTagged("first", reg = reg)$job.id, 1:2)

  ids = addExperiments(algo.designs = list(a1 = data.table(x = 3L)), tags = "none.new", reg = reg)
  expect_data_table(ids, nrows = 0L)
  expect_equal(getUsedJobTags(reg = reg), c("first", "second", "more"))

  expect_error(addExperiments(tags = "no spaces", reg = reg), "tags")
  expect_data_table(findExperiments(reg = reg), nrows = 3L)
  checkTables(reg)
})

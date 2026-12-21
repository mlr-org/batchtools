test_that("parseSlurmBatchId", {
  expect_identical(parseSlurmBatchId("1556425"), "1556425")
  expect_identical(parseSlurmBatchId("1556425;cluster1"), "1556425")
  expect_identical(parseSlurmBatchId(c("", "  42933105  ")), "42933105")
  # banner lines on stdout as in #314 must not be picked up
  expect_identical(
    parseSlurmBatchId(c("This is crazy", "and uncalled for", "5555555", "and even more stuff")),
    "5555555"
  )
  expect_identical(parseSlurmBatchId("Submitted batch job 1556425"), NA_character_)
  expect_identical(parseSlurmBatchId(character(0L)), NA_character_)
})

test_that("parseLSFBatchId", {
  expect_identical(parseLSFBatchId("Job <12345> is submitted to queue <normal>."), "12345")
  expect_identical(parseLSFBatchId("Job <12345> is submitted to default queue <normal>."), "12345")
  # resource defaults announced by an esub before the submit line, as in #244
  out = c(
    "Memory limit not specified, using default of 4 GB per core.",
    "Wall time set to 24:00.",
    "Job <987654> is submitted to queue <short>."
  )
  expect_identical(parseLSFBatchId(out), "987654")
  expect_identical(parseLSFBatchId("Request aborted by esub. Job not submitted."), NA_character_)
})

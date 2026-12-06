test_that("runOSCommand", {
  skip_on_os(c("windows", "solaris")) # system2 is broken on solaris
  x = runOSCommand("ls", find.package("batchtools"))
  expect_list(x, names = "named", len = 5L)
  expect_names(names(x), permutation.of = c("sys.cmd", "sys.args", "exit.code", "output", "stderr"))
  expect_null(x$stderr)
  expect_identical(x$exit.code, 0L)
  expect_true(all(c("DESCRIPTION", "NAMESPACE", "NEWS.md") %chin% x$output))
})

test_that("command not found", {
  skip_on_os("solaris") # system2 is broken on solaris
  res = runOSCommand("notfoundcommand")
  expect_list(res, len = 5)
  expect_identical(res$exit.code, 127L)
  expect_identical(res$output, "command not found")
  expect_error(OSError("Command not found", res), pattern = "Command not found")
  expect_error(OSError("Command not found", res), pattern = "'notfoundcommand'")
  expect_error(OSError("Command not found", res), pattern = "exit code 127")
})

test_that("stdin", {
  skip_on_os(c("windows", "solaris")) # system2 is broken on solaris

  tf = fs::file_temp()
  lines = letters
  writeLines(letters, con = tf)
  res = runOSCommand("cat", stdin = tf)
  expect_identical(res$exit.code, 0L)
  expect_identical(res$output, letters)
  fs::file_delete(tf)
})

test_that("stderr is merged by default and separated with stderr = NA", {
  skip_on_os(c("windows", "solaris")) # system2 is broken on solaris
  args = c("-c", shQuote("echo info >&2; echo answer"))

  res = runOSCommand("sh", args)
  expect_set_equal(res$output, c("info", "answer"))
  expect_null(res$stderr)

  res = runOSCommand("sh", args, stderr = NA)
  expect_identical(res$output, "answer")
  expect_identical(res$stderr, "info")

  res = runOSCommand("sh", c("-c", shQuote("echo answer")), stderr = NA)
  expect_identical(res$stderr, character(0L))
})

test_that("OSError reports separated stderr", {
  skip_on_os(c("windows", "solaris")) # system2 is broken on solaris
  res = runOSCommand("sh", c("-c", shQuote("echo broken >&2; exit 3")), stderr = NA)
  expect_identical(res$exit.code, 3L)
  expect_error(OSError("Failed", res), "broken")
})

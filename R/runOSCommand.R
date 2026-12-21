#' @title Run OS Commands on Local or Remote Machines
#'
#' @description
#' This is a helper function to run arbitrary OS commands on local or remote machines.
#' The interface is similar to \code{\link[base]{system2}}, but it always returns the exit status
#' \emph{and} the output.
#'
#' @param sys.cmd [\code{character(1)}]\cr
#'   Command to run.
#' @param sys.args [\code{character}]\cr
#'   Arguments for \code{sys.cmd}.
#' @param stdin [\code{character(1)}]\cr
#'   Argument passed to \code{\link[base]{system2}}.
#' @param stdout [\code{logical(1)} | \code{character(1)}]\cr
#'   Argument passed to \code{\link[base]{system2}}.
#'   The default \code{TRUE} captures standard output in \dQuote{output}.
#' @param stderr [\code{logical(1)} | \code{character(1)}]\cr
#'   Argument passed to \code{\link[base]{system2}}.
#'   The default \code{TRUE} merges standard error into \dQuote{output}.
#'   Set to \code{NA} to capture standard error separately in \dQuote{stderr}, so that
#'   informational messages of the scheduler do not end up in the output to parse.
#' @param nodename [\code{character(1)}]\cr
#'   Name of the SSH node to run the command on. If set to \dQuote{localhost} (default), the command
#'   is not piped through SSH.
#' @return [\code{named list}] with \dQuote{sys.cmd}, \dQuote{sys.args}, \dQuote{exit.code} (integer), \dQuote{output} (character)
#'   and \dQuote{stderr} (character, \code{NULL} unless \code{stderr = NA}).
#' @export
#' @family ClusterFunctionsHelper
#' @examples
#' \dontrun{
#' runOSCommand("ls")
#' runOSCommand("ls", "-al")
#' runOSCommand("notfound")
#' }
runOSCommand = function(
  sys.cmd,
  sys.args = character(0L),
  stdin = "",
  stdout = TRUE,
  stderr = TRUE,
  nodename = "localhost"
) {
  assertCharacter(sys.cmd, any.missing = FALSE, len = 1L)
  assertCharacter(sys.args, any.missing = FALSE)
  assert(checkFlag(stdout), checkString(stdout))
  assert(checkFlag(stderr, na.ok = TRUE), checkString(stderr))
  assertString(nodename, min.chars = 1L)

  if (!isLocalHost(nodename)) {
    command = sprintf("%s %s", sys.cmd, stri_flatten(sys.args, " "))
    # The shQuote'ing appears to be necessary even on R >= 4.5
    command = shQuote(command)
    command = stri_replace_all_fixed(command, "\\$", "$")
    sys.args = c("-q", nodename, command)
    sys.cmd = "ssh"
  }

  "!DEBUG [runOSCommand]: cmd: `sys.cmd` `stri_flatten(sys.args, ' ')`"

  output.stderr = NULL
  if (nzchar(Sys.which(sys.cmd))) {
    capture.stderr = identical(stderr, NA)
    if (capture.stderr) {
      stderr = fs::file_temp()
      on.exit(fs::file_delete(stderr[fs::file_exists(stderr)]))
    }
    res = suppressWarnings(system2(
      command = sys.cmd,
      args = sys.args,
      stdin = stdin,
      stdout = stdout,
      stderr = stderr,
      wait = TRUE
    ))
    output = as.character(res)
    exit.code = attr(res, "status") %??% 0L
    if (capture.stderr) {
      output.stderr = if (fs::file_exists(stderr)) readLines(stderr, warn = FALSE) else character(0L)
    }
  } else {
    output = "command not found"
    exit.code = 127L
  }

  "!DEBUG [runOSCommand]: OS result (stdin '`stdin`', exit code `exit.code`):"
  "!DEBUG [runOSCommand]: `paste0(output, sep = '\n')`"
  "!DEBUG [runOSCommand]: stderr: `paste0(output.stderr, sep = '\n')`"

  return(list(sys.cmd = sys.cmd, sys.args = sys.args, exit.code = exit.code, output = output, stderr = output.stderr))
}

isLocalHost = function(nodename) {
  is.null(nodename) || nodename %chin% c("localhost", "127.0.0.1", "::1")
}

OSError = function(msg, res) {
  cmd = stri_flatten(c(res$sys.cmd, res$sys.args), collapse = " ") %??% NA_character_
  exit.code = res$exit.code %??% NA_integer_
  output = stri_flatten(c(res$output, res$stderr), "\n") %??% ""

  stopf("%s (exit code %i);\ncmd: '%s'\noutput:\n%s", msg, exit.code, cmd, output)
}

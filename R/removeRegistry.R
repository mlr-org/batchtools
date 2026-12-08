#' @title Remove a Registry from the File System
#'
#' @description
#' All files will be erased from the file system, including all results.
#' If you wish to remove only intermediate files, use [sweepRegistry()].
#'
#' @param wait (`numeric(1)`)\cr
#'   Seconds to wait before proceeding. This is a safety measure to not
#'   accidentally remove your precious files. Set to 0 in
#'   non-interactive scripts to disable this precaution.
#' @template reg
#'
#' @return (`character(1)`): Path of the deleted file directory.
#' @export
#' @family Registry
#' @examples
#' \dontshow{ batchtools:::example_push_temp(1) }
#' tmp = makeRegistry(file.dir = NA, make.default = FALSE)
#' removeRegistry(0, tmp)
removeRegistry = function(wait = 5, reg = getDefaultRegistry()) {
  assertRegistry(reg, writeable = TRUE, sync = TRUE, running.ok = FALSE)
  assertNumber(wait, lower = 0)

  if (wait > 0) {
    info("This deletes all files in '%s'. Proceeding in %g seconds ...", reg$file.dir, wait)
    Sys.sleep(wait)
  }

  if (identical(batchtools$default.registry$file.dir, reg$file.dir)) {
    info("Unsetting registry as default")
    setDefaultRegistry(NULL)
  }

  info("Recursively removing files in '%s' ...", reg$file.dir)
  fs::dir_delete(reg$file.dir)
}

# makeRegistry(overwrite = TRUE): only ever deletes a directory holding a registry
removeRegistryDir = function(file.dir, work.dir) {
  if (!fs::file_exists(fs::path(file.dir, "registry.rds"))) {
    stopf("Refusing to overwrite '%s': directory does not contain a registry (no file 'registry.rds')", file.dir)
  }
  # file.dir may be a symlink, e.g. to a scratch file system
  real.dir = fs::path_real(file.dir)
  if (fs::path_has_parent(fs::path_real(work.dir), real.dir)) {
    stopf("Refusing to overwrite '%s': it contains the work.dir '%s'", file.dir, work.dir)
  }

  default.dir = batchtools$default.registry$file.dir
  if (!is.null(default.dir) && fs::dir_exists(default.dir) && fs::path_real(default.dir) == real.dir) {
    info("Unsetting registry as default")
    setDefaultRegistry(NULL)
  }
  info("Removing existing registry in '%s' ...", file.dir)
  fs::dir_delete(real.dir)
  # keeps a symlinked file.dir from dangling
  fs::dir_create(real.dir)
}

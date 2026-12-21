#' @title Find a batchtools Configuration File
#'
#' @description
#' This function returns the path to the first configuration file found in the following locations:
#'   \enumerate{
#'    \item{File \dQuote{batchtools.conf.R} in the path specified by the environment variable \dQuote{R_BATCHTOOLS_SEARCH_PATH}.}
#'    \item{File \dQuote{batchtools.conf.R} in the current working directory.}
#'    \item{File \dQuote{config.R} in the user configuration directory as reported by `rappdirs::user_config_dir("batchtools", expand = FALSE)` (depending on OS, e.g., on linux this usually resolves to \dQuote{~/.config/batchtools/config.R}).}
#'    \item{\dQuote{.batchtools.conf.R} in the home directory (\dQuote{~}).}
#'    \item{\dQuote{config.R} in the site config directory as reported by `rappdirs::site_config_dir("batchtools")` (depending on OS). This file can be used for admins to set sane defaults for a computation site.}
#'   }
#' @return (`character(1)`) Path to the configuration file or `NA` if no configuration file was found.
#' @keywords internal
#' @export
findConfFile = function() {
  x = confFileCandidates()
  x = x[fs::file_access(x, "read")]
  if (length(x) == 0L) NA_character_ else x[1L]
}

# in search order, a file reachable by several routes is listed once
confFileCandidates = function() {
  env = Sys.getenv("R_BATCHTOOLS_SEARCH_PATH")
  x = c(
    if (nzchar(env)) fs::path_abs(fs::path(env, "batchtools.conf.R")),
    fs::path_abs("batchtools.conf.R"),
    fs::path(user_config_dir("batchtools", expand = FALSE), "config.R"),
    fs::path_abs(fs::path("~", ".batchtools.conf.R")),
    fs::path(site_config_dir("batchtools"), "config.R")
  )
  x = fs::as_fs_path(x)
  x[!duplicated(realPath(x))]
}

# fs::path_real() fails for files which do not exist
realPath = function(x) {
  x = fs::path_abs(x)
  exists = fs::file_exists(x)
  x[exists] = fs::path_real(x[exists])
  as.character(x)
}

# creates no directories, so it can also be used without a registry
readSystemConf = function(envir, conf.file) {
  envir$cluster.functions = makeClusterFunctionsInteractive()
  envir$default.resources = list()
  envir$temp.dir = fs::path_temp()
  envir$compress = "gzip"

  if (!is.na(conf.file)) {
    assertString(conf.file)
    info("Sourcing configuration file '%s' ...", conf.file)
    sys.source(conf.file, envir = envir, keep.source = FALSE)

    assertClass(envir$cluster.functions, "ClusterFunctions")
    assertList(envir$default.resources, names = "unique")
  } else {
    info("No readable configuration file found")
  }
}

setSystemConf = function(reg, conf.file) {
  # the sourced file could change the working directory
  path = if (is.na(conf.file)) NA_character_ else as.character(fs::path_abs(conf.file))
  readSystemConf(reg, conf.file)
  if (!is.na(conf.file)) {
    fs::dir_create(reg$temp.dir)
  }

  # only a record, set last because the sourced file could overwrite it
  reg$conf.file = path
}

# the settings a new registry would get now, or the error condition if the file is broken
readNewConf = function(conf.file) {
  local_options(list(batchtools.verbose = FALSE))
  # configuration files may use and change the arguments of makeRegistry()
  envir = new.env(parent = asNamespace("batchtools"))
  envir$file.dir = "registry"
  envir$work.dir = getwd()
  envir$packages = envir$namespaces = envir$source = envir$load = character(0L)
  envir$seed = 1L
  envir$writeable = TRUE
  envir$version = packageVersion("batchtools")
  tryCatch(
    {
      readSystemConf(envir, conf.file)
      envir
    },
    error = identity
  )
}

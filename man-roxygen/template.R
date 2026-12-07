#' @param template [\code{character(1)}]\cr
#'   Either a path to a \pkg{brew} template file (with extension \dQuote{tmpl}), or a short descriptive name enabling the following heuristic for the file lookup:
#'   \enumerate{
#'     \item \dQuote{batchtools.[template].tmpl} in the path specified by the environment variable \dQuote{R_BATCHTOOLS_SEARCH_PATH}.
#'     \item \dQuote{batchtools.[template].tmpl} in the current working directory.
#'     \item \dQuote{[template].tmpl} in the user config directory (see \code{\link[rappdirs]{user_config_dir}}); on linux this is usually \dQuote{~/.config/batchtools/[template].tmpl}.
#'     \item \dQuote{.batchtools.[template].tmpl} in the home directory.
#'     \item \dQuote{[template].tmpl} in the site config directory (see \code{\link[rappdirs]{site_config_dir}}).
#'     \item \dQuote{[template].tmpl} in the package installation directory in the subfolder \dQuote{templates}.
#'   }
#'   The template is plain text (usually a shell script) which is processed with \code{\link[brew]{brew}} for each job and then passed to the scheduler.
#'   batchtools does not interpret scheduler directives such as \dQuote{#SBATCH} itself.
#'   All fields of the \code{\link{JobCollection}} are available as variables, including the named list \code{resources} passed to \code{\link{submitJobs}}.
#'   Use \code{resources} to pass arbitrary values into the template, e.g. the name of a conda environment.
#'   See the section on template files in \code{vignette("batchtools")}.

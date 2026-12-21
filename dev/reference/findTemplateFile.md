# Find a batchtools Template File

This function returns the path to a template file on the file system.

## Usage

``` r
findTemplateFile(template)
```

## Arguments

- template:

  (`character(1)`)  
  Either a path to a brew template file (with extension “tmpl”), or a
  short descriptive name enabling the following heuristic for the file
  lookup:

  1.  `batchtools.[template].tmpl` in the path specified by the
      environment variable “R_BATCHTOOLS_SEARCH_PATH”.

  2.  `batchtools.[template].tmpl` in the current working directory.

  3.  `[template].tmpl` in the user config directory (see
      [`rappdirs::user_config_dir()`](https://rappdirs.r-lib.org/reference/user_data_dir.html));
      on linux this is usually `~/.config/batchtools/[template].tmpl`.

  4.  `.batchtools.[template].tmpl` in the home directory.

  5.  `[template].tmpl` in the site config directory (see
      [`rappdirs::site_config_dir()`](https://rappdirs.r-lib.org/reference/site_data_dir.html)).

  6.  `[template].tmpl` in the package installation directory in the
      subfolder “templates”.

  The template is plain text (usually a shell script) which is processed
  with [`brew::brew()`](https://rdrr.io/pkg/brew/man/brew.html) for each
  job and then passed to the scheduler. batchtools does not interpret
  scheduler directives such as “#SBATCH” itself. All fields of the
  [JobCollection](https://batchtools.mlr-org.com/dev/reference/JobCollection.md)
  are available as variables, including the named list `resources`
  passed to
  [`submitJobs()`](https://batchtools.mlr-org.com/dev/reference/submitJobs.md).
  Use `resources` to pass arbitrary values into the template, e.g. the
  name of a conda environment. See the section on template files in
  [`vignette("batchtools")`](https://batchtools.mlr-org.com/dev/articles/batchtools.md).

## Value

(`character`) Path to the file or `NA` if no template file was found.

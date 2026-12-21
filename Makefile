all: format doc

# The user config may select SSH or a scheduler, the tests expect the defaults of CI
CLEAN_CONFIG = XDG_CONFIG_HOME=$$(mktemp -d)

.PHONY: format
format:
	air format .

.PHONY: lint
lint:
	jarl check .

# Informational, not required in CI
.PHONY: typecheck
typecheck:
	ry check .

.PHONY: doc
doc: format
	Rscript -e "usethis::use_tidy_description()"
	Rscript -e "devtools::document()"

.PHONY: check
check: doc
	$(CLEAN_CONFIG) Rscript -e "devtools::check()"

# Adds CRAN incoming checks (URLs, spelling, timestamps)
.PHONY: check-cran
check-cran: doc
	$(CLEAN_CONFIG) Rscript -e "devtools::check(remote = TRUE, manual = TRUE)"

# Catches Suggests used unconditionally
.PHONY: check-nosuggests
check-nosuggests: doc
	$(CLEAN_CONFIG) Rscript -e "devtools::check(env_vars = c('_R_CHECK_DEPENDS_ONLY_' = 'true'))"

.PHONY: build
build: doc
	Rscript -e "devtools::build()"

.PHONY: install
install: doc
	Rscript -e "pak::local_install(upgrade = FALSE)"

.PHONY: deps
deps:
	Rscript -e "pak::local_install_dev_deps()"

.PHONY: test
test:
	$(CLEAN_CONFIG) Rscript -e "devtools::test(reporter = 'summary')"

.PHONY: coverage
coverage:
	$(CLEAN_CONFIG) Rscript -e "covr::report(covr::package_coverage(\".\"), file = \"coverage.html\")"

.PHONY: site
site: doc
	$(CLEAN_CONFIG) Rscript -e "pkgdown::build_site()"

.PHONY: release
release: clean doc site

# make bump BUMP=patch|minor|major|dev
BUMP ?= dev
.PHONY: bump
bump:
	Rscript -e "usethis::use_version('$(BUMP)')"

# make release-issue VERSION=1.2.0
.PHONY: release-issue
release-issue:
	$(if $(VERSION),,$(error VERSION required, e.g. make release-issue VERSION=1.2.0))
	Rscript -e "usethis::use_release_issue('$(VERSION)')"

# After CRAN acceptance: tags vX.Y.Z from DESCRIPTION, NEWS.md section as body
.PHONY: gh-release
gh-release:
	Rscript -e "usethis::use_github_release()"

.PHONY: thanks
thanks:
	Rscript -e "usethis::use_tidy_thanks()"

.PHONY: clean
clean:
	-rm -rf vignettes/*_cache vignettes/*_files
	-rm -f coverage.html
	-rm man/*.Rd
	Rscript -e "pkgbuild::clean_dll()"
	$(MAKE) doc

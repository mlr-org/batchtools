#!/bin/bash
# Run the batchtools Slurm tests in a single-node Slurm container. See schedulers/README.md.
set -euo pipefail

usage() {
  cat <<USAGE
Usage: schedulers/slurm/run.sh [--slurm-version X.Y.Z] [--accounting] [--shell] [--no-build]

Builds the image batchtools-slurm:<version> (cached by docker), installs this checkout
into it and runs tests/testthat/test_ClusterFunctionsSlurm.R as user 'tester'.

  --slurm-version X.Y.Z  Slurm release to build (default: 25.11.9)
  --accounting           enable job accounting (MariaDB and slurmdbd, so that sacct works),
                         image batchtools-slurm:<version>-accounting
  --shell                open an interactive shell as 'tester' instead of running the tests
  --no-build             use an existing image instead of (re)building it
  --help                 show this help
USAGE
}

slurm_version="25.11.9"
mode="test"
build=1
accounting=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --slurm-version)
      [[ $# -ge 2 ]] || { echo "--slurm-version needs a value, e.g. 24.11.7" >&2; exit 2; }
      slurm_version="$2"; shift 2 ;;
    --accounting) accounting=1; shift ;;
    --shell) mode="shell"; shift ;;
    --no-build) build=0; shift ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Unknown option '$1'." >&2; usage >&2; exit 2 ;;
  esac
done

if [[ ! "$slurm_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Invalid Slurm version '$slurm_version'. Use a full release such as 25.11.9." >&2
  exit 2
fi

if ! command -v docker > /dev/null || ! docker info > /dev/null 2>&1; then
  echo "docker not found or not running." >&2
  exit 1
fi

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
image="batchtools-slurm:${slurm_version}"
target="slurm"
if [[ "$accounting" -eq 1 ]]; then
  image="${image}-accounting"
  target="accounting"
fi

echo "Slurm ${slurm_version}, image ${image}, checkout ${repo_root}, mode ${mode}" >&2

if [[ "$build" -eq 1 ]]; then
  docker build --quiet --build-arg "SLURM_VERSION=${slurm_version}" --target "$target" -t "$image" \
    -f "${repo_root}/schedulers/slurm/Dockerfile" "$repo_root" > /dev/null
elif ! docker image inspect "$image" > /dev/null 2>&1; then
  echo "Image ${image} does not exist. Run without --no-build first." >&2
  exit 1
fi

# The mount is read-only and the package has compiled code, so install from a copy.
# --preclean drops object files built on the host.
install='cp -a /src/. /tmp/batchtools-src && R CMD INSTALL --preclean --no-docs /tmp/batchtools-src > /tmp/install.log 2>&1 || { cat /tmp/install.log >&2; exit 1; }'
test_cmd='Rscript -e "testthat::test_file(\"/tmp/batchtools-src/tests/testthat/test_ClusterFunctionsSlurm.R\", package = \"batchtools\", load_package = \"installed\", stop_on_failure = TRUE)"'

docker_args=(--rm --hostname batchtools-slurm -v "${repo_root}:/src:ro" -e BATCHTOOLS_TEST_SCHEDULER=slurm)
if [[ "$mode" == "shell" ]]; then
  docker run -it "${docker_args[@]}" "$image" bash -c "${install} && cd /home/tester && exec runuser -u tester -- bash"
else
  docker run "${docker_args[@]}" "$image" bash -c "${install} && chmod -R a+rX /tmp/batchtools-src && cd /home/tester && runuser -u tester -- ${test_cmd}"
fi

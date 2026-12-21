#!/bin/bash
# Starts munge and the Slurm daemons, waits for the node to become idle, then runs the command.
set -euo pipefail

fail() {
  echo "$1" >&2
  scontrol show node >&2 2> /dev/null || true
  tail -n 20 /var/log/slurm/*.log >&2 || true
  exit 1
}

# entrypoint-accounting.sh starts munged earlier, for slurmdbd.
if ! pgrep -x munged > /dev/null; then
  install -d -o munge -g munge -m 0755 /run/munge
  runuser -u munge -- munged || fail "munged failed to start"
fi
slurmctld || fail "slurmctld failed to start"
slurmd || fail "slurmd failed to start (Slurm before 24.05 cannot run without cgroups here)"

for _ in $(seq 60); do
  if [[ "$(sinfo -h -N -o %T 2> /dev/null)" == "idle" ]]; then
    exec "$@"
  fi
  sleep 1
done

fail "Slurm node did not become idle within 60 s"

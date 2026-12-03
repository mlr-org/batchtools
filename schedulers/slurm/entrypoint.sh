#!/bin/bash
# Starts munge and the Slurm daemons, waits for the node to become idle, then runs the command.
set -euo pipefail

install -d -o munge -g munge -m 0755 /run/munge
runuser -u munge -- munged
slurmctld
slurmd

for _ in $(seq 60); do
  if [[ "$(sinfo -h -N -o %T 2> /dev/null)" == "idle" ]]; then
    exec "$@"
  fi
  sleep 1
done

echo "Slurm node did not become idle within 60 s" >&2
scontrol show node >&2 || true
tail -n 20 /var/log/slurm/*.log >&2 || true
exit 1

#!/bin/bash
# Starts munge, MariaDB and slurmdbd, registers the cluster, then hands over to entrypoint.sh.
set -euo pipefail

fail() {
  echo "$1" >&2
  tail -n 20 /var/log/slurm/slurmdbd.log >&2 2> /dev/null || true
  exit 1
}

install -d -o munge -g munge -m 0755 /run/munge
runuser -u munge -- munged || fail "munged failed to start"

install -d -o mysql -g mysql /run/mysqld
mysqld_safe --bind-address=127.0.0.1 > /dev/null 2>&1 &
for _ in $(seq 30); do
  mysqladmin ping --silent > /dev/null 2>&1 && break
  sleep 1
done
mysqladmin ping --silent > /dev/null 2>&1 || fail "MariaDB failed to start"
mysql -e "CREATE USER IF NOT EXISTS 'slurm'@'localhost' IDENTIFIED BY 'slurm'; GRANT ALL ON slurm_acct_db.* TO 'slurm'@'localhost';"

slurmdbd || fail "slurmdbd failed to start"
for _ in $(seq 30); do
  sacctmgr -n list cluster > /dev/null 2>&1 && break
  sleep 1
done
sacctmgr -n list cluster > /dev/null 2>&1 || fail "slurmdbd did not answer within 30 s"
sacctmgr -i add cluster batchtools > /dev/null
sacctmgr -i add account batchtools Cluster=batchtools > /dev/null
sacctmgr -i add user tester Account=batchtools > /dev/null

exec /usr/local/bin/entrypoint.sh "$@"

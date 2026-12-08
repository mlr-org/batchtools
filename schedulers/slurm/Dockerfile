# Single-node Slurm with R and the dependencies of batchtools, for manual backend tests.
# Build from the repository root: docker build -f schedulers/slurm/Dockerfile .
# The 'accounting' target adds MariaDB and slurmdbd so that sacct works, see run.sh --accounting.
FROM rocker/r-ver:4.6 AS slurm

ARG SLURM_VERSION=25.11.9

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    build-essential bzip2 curl libmunge-dev liblua5.3-dev munge pkg-config python3 \
  && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL "https://download.schedmd.com/slurm/slurm-${SLURM_VERSION}.tar.bz2" | tar -xj -C /tmp \
  && cd "/tmp/slurm-${SLURM_VERSION}" \
  && ./configure --prefix=/usr/local --sysconfdir=/etc/slurm --disable-dependency-tracking > /dev/null \
  && make -j"$(nproc)" > /dev/null \
  && make install > /dev/null \
  && cd / && rm -rf /tmp/slurm-* \
  && ldconfig

RUN useradd -m -s /bin/bash tester \
  && mkdir -p /var/spool/slurmctld /var/spool/slurmd /var/log/slurm \
  && ([ -f /etc/munge/munge.key ] || mungekey --create)

COPY DESCRIPTION /tmp/deps/DESCRIPTION
RUN Rscript -e 'install.packages("pak")' \
  && Rscript -e 'pak::local_install_deps("/tmp/deps", dependencies = NA); pak::pkg_install(c("testthat", "withr"))' \
  && rm -rf /tmp/deps

COPY schedulers/slurm/slurm.conf schedulers/slurm/cgroup.conf schedulers/slurm/job_submit.lua /etc/slurm/
COPY schedulers/slurm/entrypoint.sh /usr/local/bin/entrypoint.sh

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["bash"]


FROM slurm AS accounting

ARG SLURM_VERSION=25.11.9

RUN apt-get update \
  && apt-get install -y --no-install-recommends libmariadb-dev mariadb-server \
  && rm -rf /var/lib/apt/lists/*

# Rebuilt so that configure finds mysql_config and builds the accounting_storage/mysql plugin.
RUN curl -fsSL "https://download.schedmd.com/slurm/slurm-${SLURM_VERSION}.tar.bz2" | tar -xj -C /tmp \
  && cd "/tmp/slurm-${SLURM_VERSION}" \
  && ./configure --prefix=/usr/local --sysconfdir=/etc/slurm --disable-dependency-tracking > /dev/null \
  && make -j"$(nproc)" > /dev/null \
  && make install > /dev/null \
  && cd / && rm -rf /tmp/slurm-* \
  && ldconfig \
  && test -f /usr/local/lib/slurm/accounting_storage_mysql.so

COPY schedulers/slurm/slurmdbd.conf /etc/slurm/slurmdbd.conf
COPY schedulers/slurm/entrypoint-accounting.sh /usr/local/bin/entrypoint-accounting.sh

# A low MinJobAge purges finished jobs from squeue quickly, so tests can check that sacct takes over.
RUN chmod 600 /etc/slurm/slurmdbd.conf \
  && sed -i \
    -e 's|^AccountingStorageType=.*|AccountingStorageType=accounting_storage/slurmdbd\nAccountingStorageHost=batchtools-slurm|' \
    -e 's|^JobCompType=.*|&\nMinJobAge=5|' \
    /etc/slurm/slurm.conf \
  && grep -q '^MinJobAge=5$' /etc/slurm/slurm.conf

ENTRYPOINT ["/usr/local/bin/entrypoint-accounting.sh"]


# Default target, the plain 'slurm' stage.
FROM slurm

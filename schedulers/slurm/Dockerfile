# Single-node Slurm with R and the dependencies of batchtools, for manual backend tests.
# Build from the repository root: docker build -f schedulers/slurm/Dockerfile .
FROM rocker/r-ver:4.6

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

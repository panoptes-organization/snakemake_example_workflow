#!/usr/bin/env bash

set -e

# Any arguments are passed on to Snakemake, e.g.
# `bash run_local.sh --config simulate_retry=True`.

mkdir -p logs/cluster_log
mkdir -p logs/local_log

snakemake \
--snakefile Snakefile \
--use-conda \
--configfile config.yaml \
--local-cores 2 \
--cores 2 \
--rerun-incomplete \
--logger panoptes \
--logger-panoptes-address "http://127.0.0.1:5000" \
"$@"

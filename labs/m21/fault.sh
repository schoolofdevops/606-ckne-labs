#!/usr/bin/env bash
# labs/m21/fault.sh: breaks two things in namespace m21-lab (Part 3). Run from labs/m21.
#   1. a NetworkPolicy on ledger that lets only "reports" in, so "batch" is dropped (fault-policy.yaml)
#   2. a client "sync" that asks DNS for a name that does not exist (fault-sync.yaml)
# Then it waits 75 seconds, so Prometheus has scraped the new numbers more than twice and a 2-minute rate has data.
# About 80 seconds.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m21"
$K get namespace m21-lab >/dev/null 2>&1 || { echo "fault: no ckne-m21 cluster. Run bash labs/m21/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K apply -f fault-policy.yaml -f fault-sync.yaml >/dev/null
$K -n m21-lab rollout status deployment/sync --timeout=300s >/dev/null
echo "fault: a policy and a new client are in place. Waiting 75 seconds for Prometheus to scrape."
sleep 75
echo "fault: done."

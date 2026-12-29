#!/usr/bin/env bash
# labs/m21/task-prep.sh: prepare the closing timed task of Day 2 (namespace m21-task). Run from labs/m21 after Part 4.
# Removes the earlier task namespace, starts inventory and four clients (task-app.yaml), writes task-policy.yaml
# (a copy of task-policy.orig.yaml) and applies it. Then it waits (up to 3 minutes) until Prometheus has numbers for the
# namespace, so the timer starts when the data is there. About 25 seconds.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m21"
$K get namespace m21-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m21 cluster. Run bash labs/m21/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K delete namespace m21-task --ignore-not-found --wait=true >/dev/null
$K create namespace m21-task >/dev/null
$K apply -f task-app.yaml >/dev/null
cp task-policy.orig.yaml task-policy.yaml
$K apply -f task-policy.yaml >/dev/null
$K -n m21-task wait --for=condition=Ready pod --all --timeout=300s >/dev/null
for i in $(seq 1 36); do
  bash "$HERE/q.sh" 'sum by (source_workload) (rate(hubble_drop_total{source_namespace="m21-task"}[2m]))' 2>/dev/null | grep -q '^[0-9]' && break
  sleep 5
done
echo "task-prep: ready. Start your timer now."

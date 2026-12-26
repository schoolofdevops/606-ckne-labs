#!/usr/bin/env bash
# labs/m10/task-prep.sh: prepare the closing timed task of Day 2 (namespaces m10-task and m10-ledger). Run from labs/m10 after the core parts.
# Removes the earlier task namespaces, starts Deployment and Service billing and the pod probe in m10-task,
# and Service ledger in m10-ledger. About 1 minute (measured: planning/lab-tests/m10.md).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m10"
$K get namespace m10-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m10 cluster. Run bash labs/m10/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K delete namespace m10-task m10-ledger --ignore-not-found --wait=true >/dev/null
$K create namespace m10-task >/dev/null
$K create namespace m10-ledger >/dev/null
$K apply -f task-app.yaml >/dev/null
$K -n m10-task rollout status deployment/billing --timeout=300s >/dev/null
$K -n m10-ledger rollout status deployment/ledger --timeout=300s >/dev/null
$K -n m10-task wait --for=condition=Ready pod/probe --timeout=300s >/dev/null
echo "task-prep: ready. Start your timer now."

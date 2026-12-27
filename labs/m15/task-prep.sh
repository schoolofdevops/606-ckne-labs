#!/usr/bin/env bash
# labs/m15/task-prep.sh: prepare the closing timed task of Day 4 (namespace m15-task). Run from labs/m15 after the core parts.
# Removes the earlier task namespace, starts api, db and three caller pods, puts m15-task in the mesh, writes task-policy.yaml
# (a copy of task-policy.orig.yaml) and applies it, so the task starts with two faults in the policies.
# Measured: 7 seconds.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m15"
$K get namespace m15-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m15 cluster. Run bash labs/m15/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K delete namespace m15-task --ignore-not-found --wait=true >/dev/null
$K create namespace m15-task >/dev/null
$K label namespace m15-task istio.io/dataplane-mode=ambient >/dev/null
$K apply -f task-app.yaml >/dev/null
cp task-policy.orig.yaml task-policy.yaml
$K apply -f task-policy.yaml >/dev/null
$K -n m15-task rollout status deployment/api --timeout=300s >/dev/null
$K -n m15-task rollout status deployment/db --timeout=300s >/dev/null
$K -n m15-task wait --for=condition=Ready pod --all --timeout=300s >/dev/null
sleep 5
echo "task-prep: ready. Start your timer now."

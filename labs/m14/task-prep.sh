#!/usr/bin/env bash
# labs/m14/task-prep.sh: prepare the closing timed task of Day 3 (namespaces m14-task and m14-task-out). Run from labs/m14 after the core parts.
# Removes the earlier task namespaces and the mesh-wide policy of Part 5, starts api, db, caller and plain-client, puts m14-task in the
# mesh, writes task-policy.yaml (a copy of task-policy.orig.yaml) and applies it, so the task starts with two workloads that still accept plain text.
# Measured: 6 to 7 seconds.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m14"
$K get namespace m14-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m14 cluster. Run bash labs/m14/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K delete namespace m14-task m14-task-out --ignore-not-found --wait=true >/dev/null
$K -n istio-system delete peerauthentication default --ignore-not-found >/dev/null
$K create namespace m14-task >/dev/null
$K create namespace m14-task-out >/dev/null
$K label namespace m14-task istio.io/dataplane-mode=ambient >/dev/null
$K apply -f task-app.yaml >/dev/null
cp task-policy.orig.yaml task-policy.yaml
$K apply -f task-policy.yaml >/dev/null
$K -n m14-task rollout status deployment/api --timeout=300s >/dev/null
$K -n m14-task rollout status deployment/db --timeout=300s >/dev/null
$K -n m14-task wait --for=condition=Ready pod --all --timeout=300s >/dev/null
$K -n m14-task-out wait --for=condition=Ready pod --all --timeout=300s >/dev/null
sleep 5
echo "task-prep: ready. Start your timer now."

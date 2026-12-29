#!/usr/bin/env bash
# labs/m22/task-prep.sh: prepare the closing timed task of Day 3 (namespace m22-task). Run from labs/m22 after the core parts.
# Removes the earlier task namespace and evidence.json, starts stock, orders and intruder, writes task-policy.yaml (a copy of
# task-policy.orig.yaml) and applies it, so the task starts with one caller refused. About 12 to 13 seconds.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m22"
$K get namespace m22-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m22 cluster. Run bash labs/m22/setup.sh first." >&2; exit 1; }
cd "$HERE"
rm -f evidence.json
$K delete namespace m22-task --ignore-not-found --wait=true >/dev/null
$K create namespace m22-task >/dev/null
cp task-policy.orig.yaml task-policy.yaml
$K apply -f task-app.yaml -f task-policy.yaml >/dev/null
$K -n m22-task rollout status deployment/stock --timeout=300s >/dev/null
$K -n m22-task rollout status deployment/orders --timeout=300s >/dev/null
$K -n m22-task wait --for=condition=Ready pod/intruder --timeout=300s >/dev/null
# Let the caller send for a while, so the buffer holds the refused flows.
sleep 10
echo "task-prep: ready. Start your timer now."

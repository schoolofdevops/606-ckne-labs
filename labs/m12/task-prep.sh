#!/usr/bin/env bash
# labs/m12/task-prep.sh: prepare the closing timed task of Day 1 (namespaces m12-task and m12-task-b). Run from labs/m12 after the core parts.
# Removes the earlier task namespaces, starts db, api and the sender pods, writes task-policy.yaml (a copy of
# task-policy.orig.yaml) and applies it, so the task starts with the policy broken. About 15 seconds (measured: planning/lab-tests/m12.md).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m12"
$K get namespace m12-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m12 cluster. Run bash labs/m12/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K delete namespace m12-task m12-task-b --ignore-not-found --wait=true >/dev/null
$K create namespace m12-task >/dev/null
$K create namespace m12-task-b >/dev/null
$K label namespace m12-task-b team=batch >/dev/null
$K apply -f task-app.yaml >/dev/null
cp task-policy.orig.yaml task-policy.yaml
$K apply -f task-policy.yaml >/dev/null
$K -n m12-task rollout status deployment/db --timeout=300s >/dev/null
$K -n m12-task wait --for=condition=Ready pod --all --timeout=300s >/dev/null
$K -n m12-task-b wait --for=condition=Ready pod --all --timeout=300s >/dev/null
echo "task-prep: ready. Start your timer now."

#!/usr/bin/env bash
# labs/m9/task-prep.sh: prepare the closing timed task of Day 1 (namespace m9-task). Run from labs/m9 after the core parts.
# Resets the lab path, starts Deployment billing (2 pods), Service billing and pod probe. About 1 minute (measured: planning/lab-tests/m9.md).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m9"
$K get namespace m9-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m9 cluster. Run bash labs/m9/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K -n kube-system scale deployment/coredns --replicas=2 >/dev/null
$K delete namespace m9-task --ignore-not-found --wait=true >/dev/null
$K create namespace m9-task >/dev/null
$K apply -n m9-task -f task-app.yaml >/dev/null
$K -n m9-task rollout status deployment/billing --timeout=300s >/dev/null
$K -n m9-task wait --for=condition=Ready pod/probe --timeout=300s >/dev/null
echo "task-prep: ready. Start your timer now."

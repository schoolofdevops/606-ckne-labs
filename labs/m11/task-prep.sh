#!/usr/bin/env bash
# labs/m11/task-prep.sh: prepare the closing timed task of Day 3 (namespace m11-task). Run from labs/m11 after the core parts.
# Removes the earlier task namespace, copies the lab CA into it, starts checkout, the pod probe and the Issuer lab-ca,
# writes task-tls.yaml (a copy of task-tls.orig.yaml) and applies it, so the task starts with the objects broken. About 1 minute (measured: planning/lab-tests/m11.md).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m11"
$K get namespace m11-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m11 cluster. Run bash labs/m11/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K delete namespace m11-task --ignore-not-found --wait=true >/dev/null
$K create namespace m11-task >/dev/null
$K -n m11-lab get secret lab-ca -o yaml | sed -e 's/namespace: m11-lab/namespace: m11-task/' -e '/resourceVersion:/d' -e '/uid:/d' -e '/creationTimestamp:/d' | $K apply -f - >/dev/null
$K -n m11-lab get configmap lab-ca-cert -o yaml | sed -e 's/namespace: m11-lab/namespace: m11-task/' -e '/resourceVersion:/d' -e '/uid:/d' -e '/creationTimestamp:/d' | $K apply -f - >/dev/null
$K apply -f task-app.yaml >/dev/null
cp task-tls.orig.yaml task-tls.yaml
$K apply -f task-tls.yaml >/dev/null
$K -n m11-task rollout status deployment/checkout --timeout=300s >/dev/null
$K -n m11-task wait --for=condition=Ready pod/probe --timeout=300s >/dev/null
echo "task-prep: ready. Start your timer now."

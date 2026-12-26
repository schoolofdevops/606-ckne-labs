#!/usr/bin/env bash
# labs/m8/task-prep.sh: prepare the closing timed task of the Day 4 lab (Week 2).
# Run from labs/m8 (cd labs/m8), after the core parts. It starts the namespace m8-task (Deployment and Service billing,
# pod probe), then plays a colleague: it writes coredns-task.yaml (a copy of coredns-task.orig.yaml), applies it to the
# ConfigMap coredns and restarts the CoreDNS pods.
# It takes about 1 minute (measured: see planning/lab-tests/m8.md). Safe to run again: it starts from a clean namespace
# and resets the file.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m8"
$K get namespace m8-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m8 cluster. Go to the top folder (cd ../..), run bash labs/m8/setup.sh, then cd labs/m8" >&2; exit 1; }
cd "$HERE"
$K delete namespace m8-task --ignore-not-found --wait=true >/dev/null
$K create namespace m8-task >/dev/null
$K apply -f task-app.yaml >/dev/null
cp coredns-task.orig.yaml coredns-task.yaml
$K apply -f coredns-task.yaml >/dev/null 2>&1
$K -n kube-system rollout restart deployment/coredns >/dev/null
$K -n kube-system rollout status deployment/coredns --timeout=180s >/dev/null
$K -n m8-task wait --for=condition=Ready pod/probe --timeout=300s >/dev/null
$K -n m8-task rollout status deployment/billing --timeout=300s >/dev/null
sleep 5
echo "task-prep: ready. Start your timer now."

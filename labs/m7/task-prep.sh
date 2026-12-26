#!/usr/bin/env bash
# labs/m7/task-prep.sh: prepare the closing timed task of the Day 3 lab (Week 2).
# Run from labs/m7 (cd labs/m7), after Part 4. It plays a colleague: it starts the namespace m7-task with a Deployment
# api, a Service api (NodePort 30090) and a client pod probe, then changes the cluster's Cilium settings and restarts the
# Cilium agents. The file is task-api.yaml (a copy of task-api.orig.yaml in this folder).
# It takes about 1 to 2 minutes (measured: see planning/lab-tests/m7.md).
# Safe to run again: it starts from a clean namespace and resets the file.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m7"
say() { echo "task-prep: $*"; }
$K -n m7-lab get serviceaccount default >/dev/null 2>&1 || { echo "task-prep: no ckne-m7 cluster. Go to the top folder (cd ../..), run bash labs/m7/setup.sh, then cd labs/m7" >&2; exit 1; }
cd "$HERE"
# Part 3 must be done: the task starts from a cluster where Cilium replaces kube-proxy.
if $K -n kube-system get daemonset kube-proxy >/dev/null 2>&1; then
  echo "task-prep: kube-proxy still runs. Finish Part 3 first (Cilium must replace it), then run this again." >&2; exit 1
fi
$K delete namespace m7-task --ignore-not-found --wait=true >/dev/null
cp task-api.orig.yaml task-api.yaml
$K create namespace m7-task >/dev/null
$K apply -f task-probe.yaml -f task-api.yaml >/dev/null
$K -n m7-task wait --for=condition=Ready pod/probe --timeout=180s >/dev/null
$K -n m7-task rollout status deployment/api --timeout=180s >/dev/null
# The colleague's change: Cilium's kube-proxy replacement is switched off, and the agents are restarted.
helm upgrade cilium cilium --repo https://helm.cilium.io/ --version 1.20.6 -n kube-system --kubeconfig "$HERE/kubeconfig" --kube-context kind-ckne-m7 \
  --reuse-values --set kubeProxyReplacement=false >/dev/null
$K -n kube-system rollout restart daemonset/cilium >/dev/null
$K -n kube-system rollout status daemonset/cilium --timeout=300s >/dev/null
sleep 5
say "ready. Start your timer now."

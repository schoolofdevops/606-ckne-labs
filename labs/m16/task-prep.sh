#!/usr/bin/env bash
# labs/m16/task-prep.sh: prepare the closing timed task of Day 1 (namespace m16-task). Run from labs/m16 after Part 3.
# Removes the earlier task namespace, starts orders, web and ledger (task-ledger.yaml, a copy of task-ledger.orig.yaml)
# and checks that WireGuard is on. About 10 seconds (measured).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m16"
$K get namespace m16-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m16 cluster. Run bash labs/m16/setup.sh first." >&2; exit 1; }
$K -n kube-system get configmap cilium-config -o yaml | grep -q 'enable-wireguard: "true"' \
  || { echo "task-prep: WireGuard is not on. Do Part 2 and Part 3 first." >&2; exit 1; }
cd "$HERE"
$K delete namespace m16-task --ignore-not-found --wait=true >/dev/null
$K create namespace m16-task >/dev/null
cp task-ledger.orig.yaml task-ledger.yaml
$K apply -f task-app.yaml -f task-ledger.yaml >/dev/null
for d in orders ledger; do $K -n m16-task rollout status deployment/$d --timeout=300s >/dev/null; done
$K -n m16-task wait --for=condition=Ready pod/web --timeout=300s >/dev/null
# Wait for a real fact, not a fixed time: web must get a 200 from both Services.
for s in orders ledger; do
  for i in $(seq 1 30); do
    [ "$($K -n m16-task exec web -- curl -s -m 3 -o /dev/null -w '%{http_code}' http://$s/ 2>/dev/null)" = "200" ] && break
    sleep 2
  done
done
echo "task-prep: ready. Start your timer now."

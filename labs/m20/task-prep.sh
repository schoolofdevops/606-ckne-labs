#!/usr/bin/env bash
# labs/m20/task-prep.sh: prepare the closing timed task of Day 1 (namespace m20-task). Run from labs/m20 after Part 4.
# Removes the earlier task namespace, starts the model server tsim, its picker, a Gateway and a route, then writes
# task-pool.yaml (a copy of task-pool.orig.yaml) and applies it. The task starts with the pool broken.
# About 60 seconds (not yet measured: planning/lab-tests/m20-notes.md lists it).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m20"
$K get namespace m20-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m20 cluster. Run bash labs/m20/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K delete namespace m20-task --ignore-not-found --wait=true >/dev/null
$K create namespace m20-task >/dev/null
# A new namespace gets its default ServiceAccount a moment later: pods need it (wait for the fact, at most 60 seconds).
for i in $(seq 1 30); do $K -n m20-task get serviceaccount default >/dev/null 2>&1 && break; sleep 2; done
cp task-pool.orig.yaml task-pool.yaml
$K apply -f task-app.yaml -f task-pool.yaml >/dev/null
for d in tsim task-epp; do $K -n m20-task rollout status "deployment/$d" --timeout=300s >/dev/null; done
for i in $(seq 1 60); do
  [ "$($K -n m20-task get gateway task-gw -o jsonpath='{.status.conditions[?(@.type=="Programmed")].status}' 2>/dev/null)" = "True" ] && break
  sleep 3
done
# Wait until the gateway has accepted the route (at most 90 seconds).
for i in $(seq 1 30); do
  [ "$($K -n m20-task get httproute task-route -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)" = "True" ] && break
  sleep 3
done
echo "task-prep: ready. Start your timer now."

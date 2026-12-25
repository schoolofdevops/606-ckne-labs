#!/usr/bin/env bash
# labs/m6/task-prep.sh: prepare the closing timed task of the Day 2 lab (Week 2).
# Run from labs/m6 (cd labs/m6), after Part 6. It plays a colleague: it starts the namespace m6-task with a Deployment
# api, a Service api, a Service ledger with its EndpointSlice, and a client pod probe. The files are task-api.yaml and
# task-ledger.yaml (copies of the *.orig.yaml files in this folder). It takes a few seconds.
# Safe to run again: it starts from a clean namespace and resets the two files.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m6"
say() { echo "task-prep: $*"; }
$K -n m6-lab get serviceaccount default >/dev/null 2>&1 || { echo "task-prep: no ckne-m6 cluster. Go to the top folder (cd ../..), run bash labs/m6/setup.sh, then cd labs/m6" >&2; exit 1; }
cd "$HERE"
ext=$(docker inspect -f '{{.NetworkSettings.Networks.kind.IPAddress}}' ckne-m6-external 2>/dev/null || true)
[ -n "$ext" ] || { echo "task-prep: the container ckne-m6-external is not running. Run bash labs/m6/setup.sh again." >&2; exit 1; }
$K delete namespace m6-task --ignore-not-found --wait=true >/dev/null
cp task-api.orig.yaml task-api.yaml
sed "s/EXTERNAL_IP/$ext/" task-ledger.orig.yaml > task-ledger.yaml
$K create namespace m6-task >/dev/null
$K apply -f task-probe.yaml -f task-api.yaml -f task-ledger.yaml >/dev/null
$K -n m6-task wait --for=condition=Ready pod/probe --timeout=180s >/dev/null
# Wait until the api pods are Running, so that the first look shows their state at once.
$K -n m6-task wait --for=jsonpath='{.status.phase}'=Running pod -l app=api --timeout=180s >/dev/null
sleep 5
say "ready. Start your timer now."

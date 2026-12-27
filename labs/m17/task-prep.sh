#!/usr/bin/env bash
# labs/m17/task-prep.sh: prepare the closing timed task of Day 2 (namespace m17-task). Run from labs/m17 after Part 3.
# Removes the earlier task namespace and policy, starts the pod billing, writes task-policy.yaml (a copy of
# task-policy.orig.yaml) and applies it. About 6 seconds (measured).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m17"
$K get namespace m17-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m17 cluster. Run bash labs/m17/setup.sh first." >&2; exit 1; }
$K -n kube-system get configmap cilium-config -o yaml | grep -q 'enable-egress-gateway: "true"' \
  || { echo "task-prep: the egress gateway is not on. Do Part 2 first." >&2; exit 1; }
$K get nodes -l egress-gw=true --no-headers 2>/dev/null | grep -q . \
  || { echo "task-prep: no node has the label egress-gw=true. Do Part 2 first." >&2; exit 1; }
EXTIP=$(docker inspect ckne-m17-ext --format '{{.NetworkSettings.Networks.kind.IPAddress}}')
cd "$HERE"
$K delete ciliumegressgatewaypolicy billing-out --ignore-not-found >/dev/null
$K delete namespace m17-task --ignore-not-found --wait=true >/dev/null
$K create namespace m17-task >/dev/null
$K apply -f task-app.yaml >/dev/null
$K -n m17-task wait --for=condition=Ready pod/billing --timeout=300s >/dev/null
# A different last number: the written destination is a place the task does not use.
sed "s#OUTSIDE-ADDRESS#${EXTIP%.*}.250#" task-policy.orig.yaml > task-policy.yaml
$K apply -f task-policy.yaml >/dev/null
sleep 5
echo "task-prep: ready. Start your timer now."

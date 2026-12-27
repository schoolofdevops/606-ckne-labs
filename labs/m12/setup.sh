#!/usr/bin/env bash
# labs/m12/setup.sh: build the practice cluster for Week 4, Day 1 (network policies).
# Run it from the top folder of your labs clone:  bash labs/m12/setup.sh
# It creates a 2-node kind cluster named ckne-m12 (one control plane node, one worker) with Cilium (kube-proxy
# replacement) and Hubble, then starts the applications of app.yaml in three namespaces:
# m12-lab (vote, redis, the pod client), m12-ops (label team=ops) and m12-dev (label team=dev), each with sender pods.
# The namespace m12-lab is the default of the context kind-ckne-m12. Kubeconfig: labs/m12/kubeconfig (your ~/.kube/config is never changed).
# Safe to run again: it deletes the earlier ckne-m12 cluster first.
# Measured: see planning/lab-tests/m12.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m12
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"
for ns in m12-lab m12-ops m12-dev; do kubectl create namespace "$ns" >/dev/null; done
kubectl label namespace m12-ops team=ops >/dev/null
kubectl label namespace m12-dev team=dev >/dev/null
kubectl config set-context --current --namespace=m12-lab >/dev/null
ckne_log "starting vote, redis and the sender pods (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl -n m12-lab rollout status deployment/vote --timeout=300s >/dev/null
kubectl -n m12-lab rollout status deployment/redis --timeout=300s >/dev/null
kubectl -n m12-lab wait --for=condition=Ready pod/client --timeout=300s >/dev/null
kubectl -n m12-ops wait --for=condition=Ready pod --all --timeout=300s >/dev/null
kubectl -n m12-dev wait --for=condition=Ready pod --all --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes; vote, redis and client in m12-lab; sender pods in m12-ops and m12-dev). Kubeconfig: labs/m12/kubeconfig, context kind-$NAME, namespace m12-lab."

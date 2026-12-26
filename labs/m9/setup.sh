#!/usr/bin/env bash
# labs/m9/setup.sh: build the practice cluster for Week 3, Day 1 (troubleshooting Service traffic).
# Run it from the top folder of your labs clone:  bash labs/m9/setup.sh
# It creates a 3-node kind cluster named ckne-m9 (one control plane node, two workers) with Cilium (kube-proxy
# replacement) and Hubble, then starts in the namespace m9-lab: the Deployment and Service vote and a pod client.
# The namespace m9-lab is the default of the context kind-ckne-m9. Kubeconfig: labs/m9/kubeconfig (your ~/.kube/config is never changed).
# Safe to run again: it deletes the earlier ckne-m9 cluster first.
# Measured: see planning/lab-tests/m9.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m9
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 3
export KUBECONFIG="$KC"
cd "$HERE"
kubectl create namespace m9-lab >/dev/null
kubectl config set-context --current --namespace=m9-lab >/dev/null
ckne_log "starting the vote pods and the client pod (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl rollout status deployment/vote --timeout=300s >/dev/null
kubectl wait --for=condition=Ready pod/client --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (3 nodes, vote and client in m9-lab). Kubeconfig: labs/m9/kubeconfig, context kind-$NAME, namespace m9-lab."

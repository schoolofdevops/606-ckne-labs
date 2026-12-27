#!/usr/bin/env bash
# labs/m16/setup.sh: build the practice cluster for Week 5, Day 1 (encryption in transit).
# Run it from the top folder of your labs clone:  bash labs/m16/setup.sh
# It creates a 2-node kind cluster named ckne-m16 (one control plane node, one worker) with Cilium (kube-proxy
# replacement, tunnel mode) and Hubble. Encryption is OFF at the start. Then it starts the applications of app.yaml
# in the namespace m16-lab: vote (worker node), client (control plane node) and tap (capture pod, worker node).
# Kubeconfig: labs/m16/kubeconfig (your ~/.kube/config is never changed). Default namespace of the context: m16-lab.
# Safe to run again: it deletes the earlier ckne-m16 cluster first.
# Measured: 317 to 342 s (5 to 6 minutes, mostly image pulls); peak memory about 3.0 GiB.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m16
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"
kubectl create namespace m16-lab >/dev/null
kubectl config set-context --current --namespace=m16-lab >/dev/null
ckne_log "starting vote, client and tap (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl -n m16-lab rollout status deployment/vote --timeout=300s >/dev/null
kubectl -n m16-lab wait --for=condition=Ready pod/client pod/tap --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes; vote and tap on the worker, client on the control plane node). Kubeconfig: labs/m16/kubeconfig, context kind-$NAME, namespace m16-lab."

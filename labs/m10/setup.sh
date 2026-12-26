#!/usr/bin/env bash
# labs/m10/setup.sh: build the practice cluster for Week 3, Day 2 (Gateway API traffic management).
# Run it from the top folder of your labs clone:  bash labs/m10/setup.sh
# It creates a 2-node kind cluster named ckne-m10 (one control plane node, one worker) with Cilium (kube-proxy
# replacement, Gateway API enabled), then adds an address pool for Gateways and the namespaces m10-lab and m10-team.
# In m10-lab it starts vote (version 1), vote-v2 (version 2) and a pod client.
# It also writes broken-route.yaml, a copy of broken-route.orig.yaml, for Part 5.
# The namespace m10-lab is the default of the context kind-ckne-m10. Kubeconfig: labs/m10/kubeconfig (your ~/.kube/config is never changed).
# Safe to run again: it deletes the earlier ckne-m10 cluster first.
# Measured: see planning/lab-tests/m10.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m10
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"
ckne_log "adding the address pool for Gateways"
kubectl apply -f lb-pool.yaml >/dev/null
kubectl create namespace m10-lab >/dev/null
kubectl create namespace m10-team >/dev/null
kubectl config set-context --current --namespace=m10-lab >/dev/null
cp broken-route.orig.yaml broken-route.yaml
ckne_log "starting the vote pods and the client pod (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl rollout status deployment/vote --timeout=300s >/dev/null
kubectl rollout status deployment/vote-v2 --timeout=300s >/dev/null
kubectl wait --for=condition=Ready pod/client --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes, vote, vote-v2 and client in m10-lab, namespace m10-team empty). Kubeconfig: labs/m10/kubeconfig, context kind-$NAME, namespace m10-lab."

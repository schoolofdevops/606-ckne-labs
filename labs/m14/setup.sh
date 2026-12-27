#!/usr/bin/env bash
# labs/m14/setup.sh: build the practice cluster for Week 4, Day 3 (mutual TLS between pods).
# Run it from the top folder of your labs clone:  bash labs/m14/setup.sh
# It creates a 2-node kind cluster named ckne-m14 (one control plane node, one worker) with Cilium (kube-proxy
# replacement) and Hubble, installs Istio in ambient mode (no add-ons, no waypoint), then starts the applications of
# app.yaml: namespace m14-lab (vote, redis, the pod client; NOT in the mesh yet) and namespace m14-out (the pod
# plain-client, which stays outside the mesh). The namespace m14-lab is the default of the context kind-ckne-m14.
# Kubeconfig: labs/m14/kubeconfig (your ~/.kube/config is never changed).
# Setup also writes copies of the files the lab edits (none in the guided parts; task-policy.yaml comes from task-prep.sh).
# Safe to run again: it deletes the earlier ckne-m14 cluster first.
# Measured: 329 s cold (images already on the host), 388 s on the first run, while images were pulled. Peak memory of the two nodes about 3.3 GiB (docker stats).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m14
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium istioctl
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"

# Istio ambient, the same install as clusters/mesh.sh but without the Prometheus add-on (this day needs no metrics).
v=$(istioctl version --remote=false 2>/dev/null | sed -n 's/^client version: \([0-9.]*\).*/\1/p')
[ "$v" = "$ISTIO_VERSION" ] || echo "setup: note: istioctl is $v; the lab was written for $ISTIO_VERSION."
ckne_log "installing Istio $ISTIO_VERSION in ambient mode (no add-ons)"
istioctl install --set profile=ambient --skip-confirmation >/dev/null 2>&1 || ckne_die "istioctl install failed. Run it by hand to see the message."
kubectl -n istio-system rollout status daemonset/ztunnel --timeout=300s >/dev/null
kubectl -n istio-system rollout status daemonset/istio-cni-node --timeout=300s >/dev/null
kubectl -n istio-system rollout status deployment/istiod --timeout=300s >/dev/null

cd "$HERE"
for ns in m14-lab m14-out; do kubectl create namespace "$ns" >/dev/null; done
kubectl config set-context --current --namespace=m14-lab >/dev/null
ckne_log "starting vote, redis and the client pods (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl -n m14-lab rollout status deployment/vote --timeout=300s >/dev/null
kubectl -n m14-lab rollout status deployment/redis --timeout=300s >/dev/null
kubectl -n m14-lab wait --for=condition=Ready pod/client --timeout=300s >/dev/null
kubectl -n m14-out wait --for=condition=Ready pod/plain-client --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes, Istio ambient; vote, redis and client in m14-lab; plain-client in m14-out). Kubeconfig: labs/m14/kubeconfig, context kind-$NAME, namespace m14-lab."

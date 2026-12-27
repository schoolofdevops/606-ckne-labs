#!/usr/bin/env bash
# labs/m15/setup.sh: build the practice cluster for Week 4, Day 4 (authorization and workload identity).
# Run it from the top folder of your labs clone:  bash labs/m15/setup.sh
# It creates a 2-node kind cluster named ckne-m15 (one control plane node, one worker) with Cilium (kube-proxy
# replacement) and Hubble, installs Istio in ambient mode (no add-ons; the waypoint is deployed by the lab itself),
# then starts the applications of app.yaml in namespace m15-lab and puts that namespace in the ambient mesh
# (the label you learned on Week 4, Day 3). m15-lab is the default namespace of the context kind-ckne-m15.
# Kubeconfig: labs/m15/kubeconfig (your ~/.kube/config is never changed).
# The files you edit are copies of *.orig.yaml files; the only one is task-policy.yaml, which task-prep.sh writes.
# Safe to run again: it deletes the earlier ckne-m15 cluster first.
# Measured: 318 to 379 seconds from a cold start (about 5 to 7 minutes), peak 3.2 to 3.5 GiB for the two node containers.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m15
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium istioctl
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"

# Istio ambient, the same install as m14 (no add-on: this day needs no metrics).
v=$(istioctl version --remote=false 2>/dev/null | sed -n 's/^client version: \([0-9.]*\).*/\1/p')
[ "$v" = "$ISTIO_VERSION" ] || echo "setup: note: istioctl is $v; the lab was written for $ISTIO_VERSION."
ckne_log "installing Istio $ISTIO_VERSION in ambient mode (no add-ons)"
istioctl install --set profile=ambient --skip-confirmation >/dev/null 2>&1 || ckne_die "istioctl install failed. Run it by hand to see the message."
kubectl -n istio-system rollout status daemonset/ztunnel --timeout=300s >/dev/null
kubectl -n istio-system rollout status daemonset/istio-cni-node --timeout=300s >/dev/null
kubectl -n istio-system rollout status deployment/istiod --timeout=300s >/dev/null

cd "$HERE"
kubectl create namespace m15-lab >/dev/null
kubectl label namespace m15-lab istio.io/dataplane-mode=ambient >/dev/null
kubectl config set-context --current --namespace=m15-lab >/dev/null
ckne_log "starting vote, redis and the caller pods (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl -n m15-lab rollout status deployment/vote --timeout=300s >/dev/null
kubectl -n m15-lab rollout status deployment/redis --timeout=300s >/dev/null
kubectl -n m15-lab wait --for=condition=Ready pod/cart pod/batch --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes, Istio ambient; vote, redis, cart and batch in m15-lab, in the mesh). Kubeconfig: labs/m15/kubeconfig, context kind-$NAME, namespace m15-lab."

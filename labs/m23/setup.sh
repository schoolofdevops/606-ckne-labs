#!/usr/bin/env bash
# labs/m23/setup.sh: build the practice cluster for Week 6, Day 4 (tracing network performance).
# Run it from the top folder of your labs clone:  bash labs/m23/setup.sh
# It creates a 2-node kind cluster named ckne-m23 (one control plane node, one worker) with Cilium (kube-proxy
# replacement) and Hubble. Then it installs Istio in ambient mode with the file tracing.yaml (the same install as the
# earlier mesh days plus one tracing provider named jaeger), and the Jaeger sample add-on of Istio (the smallest tracing
# backend: one pod, spans kept in its own disk). Last, it starts the Bookinfo application of app.yaml in the namespace
# m23-lab, puts that namespace in the ambient mesh, deploys a waypoint there, and waits until Jaeger answers.
# Tracing is NOT on yet: you turn it on in Part 1 with a Telemetry resource.
# Kubeconfig: labs/m23/kubeconfig (your ~/.kube/config is never changed). Default namespace of the context: m23-lab.
# Safe to run again: it deletes the earlier ckne-m23 cluster first.
# Measured on a 4-CPU Linux host with a slow disk (kubo01): 1241 to 1676 seconds from nothing (21 to 28 minutes; the longest run
# had one retry of the Istio install); peak 3.2 GiB in Docker.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m23
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium istioctl
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"

ckne_log "installing Istio $ISTIO_VERSION in ambient mode, with the tracing provider of tracing.yaml"
ckne_istio_install -f tracing.yaml
kubectl -n istio-system rollout status daemonset/ztunnel --timeout=300s >/dev/null
kubectl -n istio-system rollout status daemonset/istio-cni-node --timeout=300s >/dev/null
kubectl -n istio-system rollout status deployment/istiod --timeout=300s >/dev/null

ckne_log "installing Jaeger (the sample file of Istio $ISTIO_VERSION)"
# Keep the output quiet, but let a "note:" line through (an image that is not pinned by digest).
addon_out=$(bash "$CL/addons.sh" "$NAME" "$KC" jaeger)
echo "$addon_out" | grep "note:" || true

kubectl create namespace m23-lab >/dev/null
kubectl label namespace m23-lab istio.io/dataplane-mode=ambient >/dev/null
kubectl config set-context --current --namespace=m23-lab >/dev/null
ckne_log "starting Bookinfo and the client pod (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
for d in details-v1 ratings-v1 reviews-v2 productpage-v1 client; do
  kubectl -n m23-lab rollout status "deployment/$d" --timeout=300s >/dev/null
done

ckne_log "deploying the waypoint of m23-lab"
istioctl waypoint apply -n m23-lab --enroll-namespace >/dev/null 2>&1 || ckne_die "istioctl waypoint apply failed. Run it by hand to see the message."
# The waypoint Deployment is created a moment after the Gateway: wait until it exists, then until it is ready.
for i in $(seq 1 30); do kubectl -n m23-lab get deployment/waypoint >/dev/null 2>&1 && break; sleep 2; done
kubectl -n m23-lab rollout status deployment/waypoint --timeout=300s >/dev/null

ckne_log "waiting until Jaeger answers (up to 2 minutes)"
ok=""
for i in $(seq 1 24); do
  if kubectl get --raw "/api/v1/namespaces/istio-system/services/tracing:80/proxy/jaeger/api/services" 2>/dev/null | grep -q '"data"'; then ok=1; break; fi
  sleep 5
done
[ -n "$ok" ] || ckne_die "Jaeger did not answer after 2 minutes. Run: kubectl -n istio-system get pods"
ckne_log "done. Cluster $NAME is ready (2 nodes, Istio ambient, Jaeger in istio-system, Bookinfo and a waypoint in m23-lab). Kubeconfig: labs/m23/kubeconfig, context kind-$NAME, namespace m23-lab."

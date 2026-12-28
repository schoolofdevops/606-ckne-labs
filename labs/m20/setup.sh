#!/usr/bin/env bash
# labs/m20/setup.sh: build the practice cluster for Week 6, Day 1 (traffic for LLM inference).
# Run it from the top folder of your labs clone:  bash labs/m20/setup.sh
# It creates a 2-node kind cluster named ckne-m20 (one control plane node, one worker) with Cilium (kube-proxy
# replacement) and Hubble, installs the Gateway API Inference Extension CRDs, and installs Istio (profile minimal, with the
# inference switch on) because Cilium is not a listed implementation of the Inference Extension. It then starts, in the
# namespace m20-lab: two simulated model servers (no GPU, no real model), a client pod and an Istio Gateway (app.yaml). No route exists yet.
# Kubeconfig: labs/m20/kubeconfig (your ~/.kube/config is never changed). Default namespace of the context: m20-lab.
# Safe to run again: it deletes the earlier ckne-m20 cluster first.
# Measured: see the line below after the cold run.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m20
KC="$HERE/kubeconfig"
# The Inference Extension release that the spike proved (planning/spikes/2026-12-25-lab-clusters.md, item H).
INFERENCE_EXT_VERSION=v1.6.2
CKNE_TARGET="$NAME"
ckne_preflight helm cilium istioctl
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"

ckne_log "installing the Inference Extension CRDs $INFERENCE_EXT_VERSION"
kubectl apply --server-side -f "https://github.com/kubernetes-sigs/gateway-api-inference-extension/releases/download/$INFERENCE_EXT_VERSION/manifests.yaml" >/dev/null
kubectl wait --for=condition=Established crd/inferencepools.inference.networking.k8s.io --timeout=60s >/dev/null

ckne_log "installing Istio $ISTIO_VERSION (profile minimal, inference switch on)"
istioctl install --set profile=minimal \
  --set values.pilot.env.ENABLE_GATEWAY_API_INFERENCE_EXTENSION=true --skip-confirmation >/dev/null 2>&1 \
  || ckne_die "istioctl install failed. Run it by hand to see the message."
kubectl -n istio-system rollout status deployment/istiod --timeout=300s >/dev/null

kubectl create namespace m20-lab >/dev/null
kubectl config set-context --current --namespace=m20-lab >/dev/null
# A new namespace gets its default ServiceAccount a moment later: pods need it (wait for the fact, at most 60 seconds).
for i in $(seq 1 30); do kubectl -n m20-lab get serviceaccount default >/dev/null 2>&1 && break; sleep 2; done
# Files that you edit are copies of the committed *.orig.yaml files. Part 1 to 4 files you write yourself.
ckne_log "starting the simulated model servers, the client and the Gateway (the first start pulls images)"
kubectl apply -f app.yaml >/dev/null
for d in sim-idle sim-busy client; do
  kubectl -n m20-lab rollout status "deployment/$d" --timeout=300s >/dev/null
done
for i in $(seq 1 60); do
  [ "$(kubectl -n m20-lab get gateway inference-gateway -o jsonpath='{.status.conditions[?(@.type=="Programmed")].status}' 2>/dev/null)" = "True" ] && break
  sleep 3
done
kubectl -n m20-lab get gateway inference-gateway -o jsonpath='{.status.conditions[?(@.type=="Programmed")].status}' | grep -q True \
  || ckne_die "the Gateway did not become Programmed. Run: kubectl -n m20-lab describe gateway inference-gateway"
ckne_log "done. Cluster $NAME is ready (2 nodes, Cilium, Istio $ISTIO_VERSION, Inference Extension $INFERENCE_EXT_VERSION). Kubeconfig: labs/m20/kubeconfig, context kind-$NAME, namespace m20-lab."

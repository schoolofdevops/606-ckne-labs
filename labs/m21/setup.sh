#!/usr/bin/env bash
# labs/m21/setup.sh: build the practice cluster for Week 6, Day 2 (network health from metrics).
# Run it from the top folder of your labs clone:  bash labs/m21/setup.sh
# It creates a 2-node kind cluster named ckne-m21 (one control plane node, one worker) with Cilium (kube-proxy
# replacement) and Hubble. Then it turns on Cilium agent metrics (Helm value prometheus.enabled=true) and the Hubble
# metrics listed in hubble-metrics.yaml. Then it installs Prometheus: the sample file of Istio, applied alone. Istio itself is NOT
# installed; the file only needs a namespace called istio-system, so the setup creates it. Last, it starts the
# application of app.yaml in the namespace m21-lab (ledger, reports, batch) and waits until Prometheus has
# read the Hubble metrics.
# Kubeconfig: labs/m21/kubeconfig (your ~/.kube/config is never changed). Default namespace of the context: m21-lab.
# Safe to run again: it deletes the earlier ckne-m21 cluster first.
# Measured on a slow remote host (USB disk, cold images): 15 to 21 minutes (measured 900, 938, 1173 and 1237 seconds). See planning/lab-tests/m21.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m21
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"

ckne_log "turning on Cilium agent metrics and the Hubble metrics of hubble-metrics.yaml, and restarting Cilium"
# The retry below was added after a walk on a slow disk, where this step failed once with
# "etcdserver: request timed out". The retry has not itself been seen to fire.
helm_ok=""
for attempt in 1 2 3; do
  if helm upgrade cilium cilium --repo https://helm.cilium.io/ --version "$CILIUM_VERSION" \
    --namespace kube-system --reuse-values --set prometheus.enabled=true -f hubble-metrics.yaml >/dev/null; then
    helm_ok=1; break
  fi
  if [ "$attempt" -lt 3 ]; then
    ckne_log "the cluster API was slow (attempt $attempt of 3 failed); trying again in 20 seconds"
    sleep 20
  fi
done
[ -n "$helm_ok" ] || ckne_die "the cluster API was too slow three times; run the setup again"
kubectl -n kube-system rollout status daemonset/cilium --timeout=300s >/dev/null
kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s >/dev/null

ckne_log "installing Prometheus (the sample file of Istio $ISTIO_VERSION; Istio itself is not installed)"
kubectl create namespace istio-system >/dev/null
# Keep the output quiet, but let a "note:" line through (an image that is not pinned by digest).
addon_out=$(bash "$CL/addons.sh" "$NAME" "$KC" prometheus)
echo "$addon_out" | grep "note:" || true

kubectl create namespace m21-lab >/dev/null
kubectl config set-context --current --namespace=m21-lab >/dev/null
ckne_log "starting the application (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl -n m21-lab rollout status deployment/ledger --timeout=300s >/dev/null
kubectl -n m21-lab rollout status deployment/reports --timeout=300s >/dev/null
kubectl -n m21-lab rollout status deployment/batch --timeout=300s >/dev/null

ckne_log "waiting until Prometheus has read the Hubble metrics (up to 3 minutes)"
ok=""
for i in $(seq 1 36); do
  if bash "$HERE/q.sh" 'count(hubble_flows_processed_total)' 2>/dev/null | grep -q '^[1-9]' \
    && bash "$HERE/q.sh" 'sum(rate(coredns_dns_responses_total[1m]))' 2>/dev/null | grep -q '^[0-9.]*[1-9]'; then ok=1; break; fi
  sleep 5
done
[ -n "$ok" ] || ckne_die "Prometheus did not show the Hubble metrics after 3 minutes. Run: bash labs/m21/q.sh targets"
ckne_log "done. Cluster $NAME is ready (2 nodes, Cilium and Hubble metrics on, Prometheus in istio-system). Kubeconfig: labs/m21/kubeconfig, context kind-$NAME, namespace m21-lab."

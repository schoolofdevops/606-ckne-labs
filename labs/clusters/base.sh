#!/usr/bin/env bash
# base.sh: the base practice cluster. kind + Gateway API CRDs + Cilium (replaces kube-proxy) + Hubble relay and UI.
#
# Usage:  bash labs/clusters/base.sh <cluster-name> <kubeconfig-file> [nodes]     nodes defaults to 3
# Example: bash labs/clusters/base.sh ckne-m1 labs/m1/kubeconfig 2
#
# It deletes an earlier cluster of the same name, so it is safe to run again.
# Cold (nothing pulled yet) it takes about 5 minutes: nearly all of it is image pulls.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

NAME="${1:?usage: base.sh <cluster-name> <kubeconfig-file> [nodes]}"
KC="${2:?usage: base.sh <cluster-name> <kubeconfig-file> [nodes]}"
NODES="${3:-3}"
ckne_assert_name "$NAME"
case "$KC" in /*) ;; *) KC="$PWD/$KC" ;; esac
export KUBECONFIG="$KC"       # every command below talks to this cluster only
CKNE_TARGET="$NAME"

if [ -z "${CKNE_SKIP_PREFLIGHT:-}" ]; then ckne_preflight helm cilium; fi
ckne_create_cluster "$NAME" "$KC" "$NODES"

ckne_log "installing the Gateway API CRDs $GATEWAY_API_VERSION"
gwapi_apply() { kubectl apply --server-side -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/$GATEWAY_API_VERSION/standard-install.yaml" >/dev/null; }
ckne_retry "the install of the Gateway API CRDs" gwapi_apply

ckne_log "installing Cilium $CILIUM_VERSION with Hubble (the nodes stay NotReady until it is up)"
cilium_install() {
  helm upgrade --install cilium cilium --repo https://helm.cilium.io/ --version "$CILIUM_VERSION" \
    --namespace kube-system -f "$CKNE_CLUSTERS_DIR/cilium-values.yaml" \
    --set "cluster.name=$NAME" --set cluster.id=1 \
    --set "k8sServiceHost=$NAME-control-plane" >/dev/null
}
ckne_retry "the install of Cilium" cilium_install
# Helm returns before the pods are ready, so wait for Cilium itself.
# (cilium status --wait can keep polling for many minutes after every pod is Ready on a slow disk, so wait on the workloads; Available, not rollout status, because a Deployment that waited longer than its progress deadline for the image pulls would fail rollout status.)
kubectl -n kube-system rollout status daemonset/cilium --timeout="${CKNE_CILIUM_WAIT:-10m}" >/dev/null
kubectl -n kube-system rollout status daemonset/cilium-envoy --timeout=300s >/dev/null
kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s >/dev/null
kubectl -n kube-system wait --for=condition=Available deployment/hubble-relay --timeout=300s >/dev/null
kubectl -n kube-system wait --for=condition=Available deployment/hubble-ui --timeout=300s >/dev/null
kubectl wait --for=condition=Ready nodes --all --timeout=300s >/dev/null
ckne_log "base cluster $NAME is ready ($NODES nodes, Cilium $CILIUM_VERSION, Hubble, Gateway API CRDs)"

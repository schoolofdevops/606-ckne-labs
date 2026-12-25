#!/usr/bin/env bash
# kubeproxy.sh: a practice cluster that KEEPS kube-proxy. kind + Cilium used as the network plugin only
# (kubeProxyReplacement=false), so kube-proxy (iptables mode) implements the Services.
#
# Usage:  bash labs/clusters/kubeproxy.sh <cluster-name> <kubeconfig-file> [nodes]     nodes defaults to 2
# Example: bash labs/clusters/kubeproxy.sh ckne-m7 labs/m7/kubeconfig 2
#
# It deletes an earlier cluster of the same name, so it is safe to run again.
# Used by Week 2, Day 3. That day's lab later turns Cilium's kube-proxy replacement on, on this same cluster.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

NAME="${1:?usage: kubeproxy.sh <cluster-name> <kubeconfig-file> [nodes]}"
KC="${2:?usage: kubeproxy.sh <cluster-name> <kubeconfig-file> [nodes]}"
NODES="${3:-2}"
ckne_assert_name "$NAME"
case "$KC" in /*) ;; *) KC="$PWD/$KC" ;; esac
export KUBECONFIG="$KC"
CKNE_TARGET="$NAME"

if [ -z "${CKNE_SKIP_PREFLIGHT:-}" ]; then ckne_preflight helm cilium; fi
CKNE_KUBE_PROXY=iptables ckne_create_cluster "$NAME" "$KC" "$NODES"

ckne_log "installing Cilium $CILIUM_VERSION as the network plugin only (kube-proxy keeps the Services)"
helm upgrade --install cilium cilium --repo https://helm.cilium.io/ --version "$CILIUM_VERSION" \
  --namespace kube-system \
  --set kubeProxyReplacement=false --set ipam.mode=kubernetes --set operator.replicas=1 \
  --set "cluster.name=$NAME" --set cluster.id=1 >/dev/null
cilium status --wait --wait-duration 10m >/dev/null
kubectl -n kube-system rollout status daemonset/kube-proxy --timeout=300s >/dev/null
kubectl wait --for=condition=Ready nodes --all --timeout=300s >/dev/null
ckne_log "kube-proxy cluster $NAME is ready ($NODES nodes, kube-proxy in iptables mode, Cilium $CILIUM_VERSION without replacement)"

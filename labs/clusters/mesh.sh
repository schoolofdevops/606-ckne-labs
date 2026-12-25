#!/usr/bin/env bash
# mesh.sh: adds Istio ambient mode, and the add-ons you name, to a base cluster (see base.sh).
#
# Usage:  bash labs/clusters/mesh.sh <cluster-name> <kubeconfig-file> [addon ...]
#   addon: prometheus, jaeger, kiali (default: prometheus). Kiali needs prometheus.
# Use it on a 2-node base cluster. Safe to run again: Istio and the add-ons are applied, not recreated.
# Cold, Istio takes about 4 minutes (image pulls).
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

NAME="${1:?usage: mesh.sh <cluster-name> <kubeconfig-file> [addon ...]}"
KC="${2:?usage: mesh.sh <cluster-name> <kubeconfig-file> [addon ...]}"
shift 2
ADDONS="${*:-prometheus}"
ckne_assert_name "$NAME"
case "$KC" in /*) ;; *) KC="$PWD/$KC" ;; esac
export KUBECONFIG="$KC"

command -v istioctl >/dev/null 2>&1 || ckne_die "istioctl is not installed or not on PATH. See the Environment page."
v=$(istioctl version --remote=false 2>/dev/null | sed -n 's/^client version: \([0-9.]*\).*/\1/p')
[ "$v" = "$ISTIO_VERSION" ] || echo "setup: note: istioctl is $v; the labs were written for $ISTIO_VERSION."
kubectl get nodes >/dev/null 2>&1 || ckne_die "the cluster in $KC does not answer. Run base.sh first."

ckne_log "installing Istio $ISTIO_VERSION in ambient mode"
istioctl install --set profile=ambient --skip-confirmation >/dev/null 2>&1 || ckne_die "istioctl install failed. Run it by hand to see the message."
kubectl -n istio-system rollout status daemonset/ztunnel --timeout=300s >/dev/null
kubectl -n istio-system rollout status daemonset/istio-cni-node --timeout=300s >/dev/null
kubectl -n istio-system rollout status deployment/istiod --timeout=300s >/dev/null

# shellcheck disable=SC2086
bash "$CKNE_CLUSTERS_DIR/addons.sh" "$NAME" "$KC" $ADDONS
ckne_log "mesh added to $NAME (Istio $ISTIO_VERSION ambient; add-ons: $ADDONS)"

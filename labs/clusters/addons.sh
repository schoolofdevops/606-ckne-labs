#!/usr/bin/env bash
# addons.sh: installs Istio sample add-ons (prometheus, jaeger, kiali) into a cluster that already has Istio.
#
# Usage:  bash labs/clusters/addons.sh <cluster-name> <kubeconfig-file> <addon> [addon ...]
# Kiali needs prometheus. Safe to run again: the add-ons are applied, not recreated.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

NAME="${1:?usage: addons.sh <cluster-name> <kubeconfig-file> <addon> [addon ...]}"
KC="${2:?usage: addons.sh <cluster-name> <kubeconfig-file> <addon> [addon ...]}"
shift 2
[ "$#" -ge 1 ] || ckne_die "name at least one add-on: prometheus, jaeger or kiali"
ckne_assert_name "$NAME"
case "$KC" in /*) ;; *) KC="$PWD/$KC" ;; esac
export KUBECONFIG="$KC"
kubectl get namespace istio-system >/dev/null 2>&1 || ckne_die "Istio is not installed in this cluster. Run mesh.sh first."

for a in "$@"; do
  case "$a" in prometheus|jaeger|kiali) ;; *) ckne_die "unknown add-on '$a' (use prometheus, jaeger or kiali)" ;; esac
  ckne_log "installing add-on $a"
  kubectl apply -f "https://raw.githubusercontent.com/istio/istio/$ISTIO_VERSION/samples/addons/$a.yaml" >/dev/null
  kubectl -n istio-system rollout status "deployment/$a" --timeout=300s >/dev/null
done
ckne_log "add-ons ready: $*"

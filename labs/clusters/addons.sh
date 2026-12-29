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
  URL="https://raw.githubusercontent.com/istio/istio/$ISTIO_VERSION/samples/addons/$a.yaml"
  if [ "$a" = prometheus ]; then
    # The sample file names its two images by tag only. Replace each tag by the pinned tag and digest of versions.env.
    # A tag that is not in the file is left as it is; the check below then says so.
    curl -fsSL "$URL" \
      | sed -e "s#${PROMETHEUS_IMAGE%@*}#$PROMETHEUS_IMAGE#" -e "s#${PROMETHEUS_CONFIG_RELOADER_IMAGE%@*}#$PROMETHEUS_CONFIG_RELOADER_IMAGE#" \
      | kubectl apply -f - >/dev/null || ckne_die "could not apply the Prometheus sample file"
    kubectl -n istio-system get deployment prometheus -o jsonpath='{.spec.template.spec.containers[*].image}' \
      | tr ' ' '\n' | grep -v '@sha256:' >/dev/null && ckne_log "note: a Prometheus image is not pinned by digest (the sample file changed its tags)"
  elif [ "$a" = jaeger ]; then
    # Same for Jaeger: the sample file names the image by tag only (hub pin jaeger, 2026-12-29).
    curl -fsSL "$URL" \
      | sed -e "s#${JAEGER_IMAGE%@*}#$JAEGER_IMAGE#" \
      | kubectl apply -f - >/dev/null || ckne_die "could not apply the Jaeger sample file"
    kubectl -n istio-system get deployment jaeger -o jsonpath='{.spec.template.spec.containers[*].image}' \
      | tr ' ' '\n' | grep -v '@sha256:' >/dev/null && ckne_log "note: the Jaeger image is not pinned by digest (the sample file changed its tag)"
  else
    kubectl apply -f "$URL" >/dev/null
  fi
  kubectl -n istio-system rollout status "deployment/$a" --timeout=300s >/dev/null
done
ckne_log "add-ons ready: $*"

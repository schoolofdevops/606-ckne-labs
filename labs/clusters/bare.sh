#!/usr/bin/env bash
# bare.sh: a kind cluster with NO network plugin. The nodes stay NotReady until you install one.
#
# Usage:  bash labs/clusters/bare.sh <cluster-name> <kubeconfig-file> [nodes]     nodes defaults to 3
# By default it has no kube-proxy either (Cilium replaces it). For a cluster that keeps kube-proxy,
# run it as:  CKNE_KUBE_PROXY=iptables bash labs/clusters/bare.sh ...
# It deletes an earlier cluster of the same name, so it is safe to run again. It takes about a minute.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

NAME="${1:?usage: bare.sh <cluster-name> <kubeconfig-file> [nodes]}"
KC="${2:?usage: bare.sh <cluster-name> <kubeconfig-file> [nodes]}"
NODES="${3:-3}"
ckne_assert_name "$NAME"
case "$KC" in /*) ;; *) KC="$PWD/$KC" ;; esac
export KUBECONFIG="$KC"
CKNE_TARGET="$NAME"

if [ -z "${CKNE_SKIP_PREFLIGHT:-}" ]; then ckne_preflight helm cilium; fi
ckne_create_cluster "$NAME" "$KC" "$NODES"
ckne_log "bare cluster $NAME is created ($NODES nodes, no network plugin: nodes are NotReady on purpose)"

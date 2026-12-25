#!/usr/bin/env bash
# labs/m3/optional-cluster.sh: build the second cluster of the optional sections.
# Run from the top folder of the labs clone, after bash labs/m3/teardown.sh:
#   bash labs/m3/optional-cluster.sh multi-pool     (optional section A: a second pod IP pool)
#   bash labs/m3/optional-cluster.sh kubernetes     (optional section B: Kubernetes host-scope IPAM)
# It creates a 2-node kind cluster named ckne-m3-b with Cilium and the namespace m3-lab.
# The kubeconfig file is labs/m3/kubeconfig, the same file as the core lab, because only one lab cluster runs at a time.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"

MODE="${1:?usage: optional-cluster.sh multi-pool|kubernetes}"
case "$MODE" in
  multi-pool) VALUES="$HERE/cilium-opt-multipool.yaml" ;;
  kubernetes) VALUES="$HERE/cilium-opt-kubernetes.yaml" ;;
  *) ckne_die "the mode must be multi-pool or kubernetes" ;;
esac
NAME=ckne-m3-b
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"

ckne_preflight helm
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/bare.sh" "$NAME" "$KC" 2

export KUBECONFIG="$KC"
ckne_log "installing Cilium $CILIUM_VERSION with $MODE IPAM"
helm upgrade --install cilium cilium --repo https://helm.cilium.io/ --version "$CILIUM_VERSION" \
  --namespace kube-system -f "$VALUES" \
  --set "cluster.name=$NAME" --set "k8sServiceHost=$NAME-control-plane" >/dev/null
kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s >/dev/null
kubectl -n kube-system rollout status daemonset/cilium --timeout=300s >/dev/null
kubectl wait --for=condition=Ready nodes --all --timeout=300s >/dev/null
kubectl -n kube-system rollout status deployment/coredns --timeout=300s >/dev/null
kubectl create namespace m3-lab >/dev/null
kubectl config set-context --current --namespace=m3-lab >/dev/null
ckne_log "done. Cluster $NAME ($MODE IPAM) is ready. Kubeconfig: labs/m3/kubeconfig, context kind-$NAME, namespace m3-lab."

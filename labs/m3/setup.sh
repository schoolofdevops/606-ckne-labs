#!/usr/bin/env bash
# labs/m3/setup.sh: build the practice cluster for Day 3 (IPAM and pod CIDRs).
# Run it from the top folder of your labs clone:  bash labs/m3/setup.sh
#
# It creates a 3-node kind cluster named ckne-m3 with no network plugin, switches the third node off,
# and installs Cilium with the values in cilium-m3.yaml: cluster-pool IPAM with a small pool (two blocks of /28).
# The pool has one block for each of the two nodes that are on. The third node is switched on in Part 2 and finds the pool empty.
# Your kubeconfig file is labs/m3/kubeconfig. Your own ~/.kube/config is never changed.
# Safe to run again: it deletes the earlier ckne-m3 cluster first and resets cilium-m3.yaml.
# Cold it takes about 4 to 5 minutes (image pulls). Warm it takes about 2 minutes.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"

NAME=ckne-m3
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"

ckne_preflight helm
export CKNE_SKIP_PREFLIGHT=1     # the checks above already ran
bash "$CL/bare.sh" "$NAME" "$KC" 3

export KUBECONFIG="$KC"
# The third node is switched off until the end of Part 2 (a docker container whose name starts with ckne).
ckne_assert_name "$NAME-worker2"
ckne_log "switching the node $NAME-worker2 off until the lab switches it on"
docker stop "$NAME-worker2" >/dev/null

cp "$HERE/cilium-m3.orig.yaml" "$HERE/cilium-m3.yaml"
ckne_log "installing Cilium $CILIUM_VERSION with cluster-pool IPAM (values: labs/m3/cilium-m3.yaml)"
helm upgrade --install cilium cilium --repo https://helm.cilium.io/ --version "$CILIUM_VERSION" \
  --namespace kube-system -f "$HERE/cilium-m3.yaml" >/dev/null
# The third node is off, so the agent DaemonSet can never be complete: wait for the two nodes that are on.
kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s >/dev/null
kubectl wait --for=condition=Ready "node/$NAME-control-plane" "node/$NAME-worker" --timeout=300s >/dev/null
kubectl -n kube-system rollout status deployment/coredns --timeout=300s >/dev/null

kubectl create namespace m3-lab >/dev/null
# Make m3-lab the default namespace of this context, so commands need no -n.
kubectl config set-context --current --namespace=m3-lab >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes Ready, $NAME-worker2 is off). Kubeconfig: labs/m3/kubeconfig, context kind-$NAME, namespace m3-lab."

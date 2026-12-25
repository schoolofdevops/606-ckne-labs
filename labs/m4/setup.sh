#!/usr/bin/env bash
# labs/m4/setup.sh: build the practice cluster for Day 4 (pod connectivity and packet-level tools).
# Run it from the top folder of your labs clone:  bash labs/m4/setup.sh
#
# It creates a 3-node kind cluster named ckne-m4 with Cilium (tunnel mode, kube-proxy replacement), then starts
# the pods of the lab in the namespace m4-lab:
#   web-a (node ckne-m4-worker), web-b (node ckne-m4-worker2), client (node ckne-m4-worker)  and the Service web
#   tap-worker and tap-worker2: one capture pod per worker node, with tcpdump (see tap.yaml)
# Your kubeconfig file is labs/m4/kubeconfig. Your own ~/.kube/config is never changed.
# Safe to run again: it deletes the earlier ckne-m4 cluster first and resets dns-client.yaml and shop.yaml.
# Cold it takes about 6 to 7 minutes (image pulls). Warm it takes about 3 minutes.
# It also moves the two CoreDNS pods to the control plane node, so that a firewall rule on a worker never breaks names by accident.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"

NAME=ckne-m4
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"

ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1     # the checks above already ran
bash "$CL/base.sh" "$NAME" "$KC" 3

export KUBECONFIG="$KC"
cp "$HERE/dns-client.orig.yaml" "$HERE/dns-client.yaml"
cp "$HERE/shop.orig.yaml" "$HERE/shop.yaml"

# Both CoreDNS pods move to the control plane node. A firewall rule on a worker node then never breaks name lookups by accident.
ckne_log "moving the CoreDNS pods to the control plane node"
kubectl -n kube-system patch deployment coredns --type merge \
  -p '{"spec":{"template":{"spec":{"nodeSelector":{"node-role.kubernetes.io/control-plane":""}}}}}' >/dev/null
kubectl -n kube-system rollout status deployment/coredns --timeout=300s >/dev/null
kubectl create namespace m4-lab >/dev/null
# Make m4-lab the default namespace of this context, so commands need no -n.
kubectl config set-context --current --namespace=m4-lab >/dev/null
ckne_log "starting the pods of the lab (the first start pulls the images)"
kubectl apply -f "$HERE/pods.yaml" -f "$HERE/tap.yaml" >/dev/null
kubectl wait --for=condition=Ready pod --all -n m4-lab --timeout=600s >/dev/null
ckne_log "done. Cluster $NAME is ready (3 nodes, 5 pods in m4-lab). Kubeconfig: labs/m4/kubeconfig, context kind-$NAME, namespace m4-lab."

#!/usr/bin/env bash
# labs/m7/setup.sh: build the practice cluster for Week 2, Day 3 (kube-proxy and its replacements).
# Run it from the top folder of your labs clone:  bash labs/m7/setup.sh
#
# It creates a 2-node kind cluster named ckne-m7 (one control plane node, one worker) that KEEPS kube-proxy (iptables
# mode) and runs Cilium as the network plugin only, see labs/clusters/kubeproxy.sh. In Part 3 you turn kube-proxy off
# and let Cilium take over the Services, on this same cluster.
# It then adds the namespace m7-lab, the vote app (app.yaml: 3 pods, a NodePort Service on 30080, a client pod), and one
# container outside the cluster named ckne-m7-external (a busybox on the Docker network of the nodes, the "outside"
# caller). It makes m7-lab the default namespace of the context kind-ckne-m7. Your kubeconfig file is labs/m7/kubeconfig.
# Your own ~/.kube/config is never changed.
# Safe to run again: it deletes the earlier ckne-m7 cluster and container first.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"

NAME=ckne-m7
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
EXTERNAL=ckne-m7-external
EXTERNAL_IMAGE=busybox:1.37.0@sha256:5b0da975d434fb4475a57a353c505122dffbe8b066b7414a3a4391e20bc41028

ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1     # the checks above already ran
bash "$CL/kubeproxy.sh" "$NAME" "$KC" 2

export KUBECONFIG="$KC"
cd "$HERE"

# The caller outside the cluster: a busybox on the Docker network "kind", where the nodes live.
ckne_assert_name "$EXTERNAL"
docker rm -f "$EXTERNAL" >/dev/null 2>&1 || true
ckne_log "starting the container $EXTERNAL outside the cluster"
docker run -d --name "$EXTERNAL" --network kind --label ckne-lab=m7 "$EXTERNAL_IMAGE" sleep 86400 >/dev/null

kubectl create namespace m7-lab >/dev/null
# Make m7-lab the default namespace of this context, so commands need no -n.
kubectl config set-context --current --namespace=m7-lab >/dev/null
ckne_log "starting the vote pods and the client (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl rollout status deployment/vote --timeout=300s >/dev/null
kubectl wait --for=condition=Ready pod/client --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes, kube-proxy, Cilium $CILIUM_VERSION as network plugin, 3 vote pods and a client in m7-lab). Kubeconfig: labs/m7/kubeconfig, context kind-$NAME, namespace m7-lab."

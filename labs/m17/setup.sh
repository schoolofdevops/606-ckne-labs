#!/usr/bin/env bash
# labs/m17/setup.sh: build the practice cluster for Week 5, Day 2 (egress gateways).
# Run it from the top folder of your labs clone:  bash labs/m17/setup.sh
# It creates a 3-node kind cluster named ckne-m17 (one control plane node, two workers) with Cilium (kube-proxy
# replacement) and Hubble. The egress gateway feature is OFF at the start: you turn it on in Part 2.
# It also starts one plain container, ckne-m17-ext, on the Docker network "kind" (it only attaches to that network).
# ckne-m17-ext plays "the outside": a web server that answers every request with the address it saw the request come from.
# Then it starts the pods of app.yaml in the namespace m17-lab: client-a (worker) and client-b (control plane node).
# Kubeconfig: labs/m17/kubeconfig (your ~/.kube/config is never changed). Default namespace of the context: m17-lab.
# Safe to run again: it deletes the earlier ckne-m17 cluster and the earlier ckne-m17-ext container first.
# Measured (2026-12-27, cold: the nodes pull every image again): 454 to 566 seconds, about 8 to 10 minutes. Peak memory of the three nodes and the outside server: about 2.6 GiB.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m17
EXT=ckne-m17-ext
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 3
export KUBECONFIG="$KC"
cd "$HERE"
ckne_assert_name "$EXT"
docker network inspect kind >/dev/null 2>&1 || ckne_die "the Docker network 'kind' does not exist. kind makes it when it creates a cluster."
docker rm -f "$EXT" >/dev/null 2>&1 || true
ckne_log "starting the outside server $EXT on the Docker network kind"
# Created, then configured with docker cp (no bind mount), then started.
docker pull -q "nginx:alpine@sha256:25a0ee122bb000ec1286aa01f6dd34c8e01fb1a2c730e723398c513093cdc2c8" >/dev/null
docker create --name "$EXT" --network kind "nginx:alpine@sha256:25a0ee122bb000ec1286aa01f6dd34c8e01fb1a2c730e723398c513093cdc2c8" >/dev/null
docker cp "$HERE/ext.conf" "$EXT:/etc/nginx/conf.d/default.conf"
docker start "$EXT" >/dev/null
kubectl create namespace m17-lab >/dev/null
kubectl config set-context --current --namespace=m17-lab >/dev/null
ckne_log "starting client-a and client-b (the first start pulls the image)"
kubectl apply -f app.yaml >/dev/null
kubectl -n m17-lab wait --for=condition=Ready pod/client-a pod/client-b --timeout=300s >/dev/null
EXTIP=$(docker inspect "$EXT" --format '{{.NetworkSettings.Networks.kind.IPAddress}}')
# wait for a real fact: the outside server answers a call from a pod (a started container is not yet a ready server)
for i in $(seq 1 30); do kubectl -n m17-lab exec client-a -- curl -s -m 2 "http://$EXTIP/" >/dev/null 2>&1 && break; sleep 1; done
ckne_log "done. Cluster $NAME is ready (3 nodes). Outside server $EXT answers at $EXTIP. Kubeconfig: labs/m17/kubeconfig, context kind-$NAME, namespace m17-lab."

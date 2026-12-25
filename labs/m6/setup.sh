#!/usr/bin/env bash
# labs/m6/setup.sh: build the practice cluster for Week 2, Day 2 (L4 Services and endpoint availability).
# Run it from the top folder of your labs clone:  bash labs/m6/setup.sh
#
# It creates a 3-node kind cluster named ckne-m6 with Cilium (kube-proxy replacement), see labs/clusters/base.sh.
# It then adds the namespace m6-lab, the vote app (app.yaml), two client pods, and one container outside the cluster
# named ckne-m6-external (a vote page on the Docker network of the nodes, used in Part 3).
# It makes m6-lab the default namespace of the context kind-ckne-m6. Your kubeconfig file is labs/m6/kubeconfig.
# Your own ~/.kube/config is never changed.
# Safe to run again: it deletes the earlier ckne-m6 cluster and container first, and resets shop.yaml, result.yaml
# and the task files.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"

NAME=ckne-m6
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
EXTERNAL=ckne-m6-external
EXTERNAL_IMAGE=schoolofdevops/vote:v2@sha256:de1e0189ac92dfdbd6e8f6e34b96863d701ef42b20a497d8e717cd8241618142

ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1     # the checks above already ran
bash "$CL/base.sh" "$NAME" "$KC" 3

export KUBECONFIG="$KC"
cd "$HERE"
# Files you edit are copies of the committed *.orig.yaml files.
cp shop.orig.yaml shop.yaml
cp result.orig.yaml result.yaml
rm -f task-api.yaml task-ledger.yaml vote-svc.yaml vote-pods.yaml legacy.yaml

# The container outside the cluster: a vote page on the Docker network "kind", where the nodes live.
ckne_assert_name "$EXTERNAL"
docker rm -f "$EXTERNAL" >/dev/null 2>&1 || true
ckne_log "starting the container $EXTERNAL outside the cluster (the first start pulls its image)"
docker run -d --name "$EXTERNAL" --network kind --label ckne-lab=m6 "$EXTERNAL_IMAGE" >/dev/null
for _ in $(seq 1 30); do
  docker exec "$NAME-control-plane" curl -s -o /dev/null --max-time 2 "http://$(docker inspect -f '{{.NetworkSettings.Networks.kind.IPAddress}}' "$EXTERNAL")/" && break
  sleep 2
done

kubectl create namespace m6-lab >/dev/null
# Make m6-lab the default namespace of this context, so commands need no -n.
kubectl config set-context --current --namespace=m6-lab >/dev/null
ckne_log "starting the vote pods and the two clients (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl rollout status deployment/vote --timeout=300s >/dev/null
kubectl rollout status deployment/vote-other --timeout=300s >/dev/null
kubectl wait --for=condition=Ready pod/client pod/client-b --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (3 nodes, Cilium $CILIUM_VERSION, 3 vote pods, 2 clients in m6-lab). Kubeconfig: labs/m6/kubeconfig, context kind-$NAME, namespace m6-lab."

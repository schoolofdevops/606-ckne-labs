#!/usr/bin/env bash
# labs/m2/broken.sh: replace the Day 2 cluster with a second one whose Cilium installation is broken (Part 5).
# Run it from labs/m2 (cd labs/m2):  bash broken.sh
#
# Only one lab cluster runs at a time, so it deletes ckne-m2 first, then creates ckne-m2-b (2 nodes, no CNI) and
# installs Cilium with the values in broken-values.yaml. It writes the same kubeconfig file, labs/m2/kubeconfig,
# so the KUBECONFIG line you already ran still points at the right place. The context is now kind-ckne-m2-b.
# It waits until every agent pod shows the problem (up to 8 minutes; most of that is image pulls on a first run).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"

OLD=ckne-m2
NAME=ckne-m2-b
KC="$HERE/kubeconfig"
export KUBECONFIG="$KC"          # kind and kubectl write and read the lab file only
CKNE_TARGET="$NAME"

export CKNE_HELM_NOTE="(this lab was tested with Helm v4.x)"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running. Start Docker, wait until it is ready, then run this script again."
ckne_delete_cluster "$OLD"
ckne_preflight helm cilium
ckne_create_cluster "$NAME" "$KC" 2

kubectl create namespace m2-lab >/dev/null
kubectl config set-context --current --namespace=m2-lab >/dev/null

ckne_log "installing Cilium $CILIUM_VERSION from broken-values.yaml"
helm upgrade --install cilium cilium --repo https://helm.cilium.io/ --version "$CILIUM_VERSION" \
  --namespace kube-system -f "$HERE/broken-values.yaml" >/dev/null

# Wait for the symptom instead of sleeping: the init container of EVERY agent pod has restarted at least once.
ckne_log "waiting until the agents show the problem (up to 8 minutes, image pulls first)"
seen=""
for _ in $(seq 1 96); do
  counts=$(kubectl -n kube-system get pods -l k8s-app=cilium \
    -o jsonpath='{range .items[*]}{.status.initContainerStatuses[0].restartCount}{"\n"}{end}' 2>/dev/null || true)
  total=$(echo "$counts" | command grep -c . || true)
  restarted=$(echo "$counts" | command grep -c '^[1-9]' || true)
  if [ "${total:-0}" -ge 2 ] && [ "$total" = "$restarted" ]; then seen=yes; break; fi
  sleep 5
done
if [ -n "$seen" ]; then
  ckne_log "done. Cluster $NAME is ready for Part 5. Context kind-$NAME, namespace m2-lab."
else
  ckne_log "done. Cluster $NAME is created. The problem may need another minute to show: run the first command of Part 5 again if the table looks empty."
fi

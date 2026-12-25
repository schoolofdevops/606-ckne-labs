#!/usr/bin/env bash
# labs/m1/setup.sh: build the practice cluster for Day 1.
# Run it from the top folder of your labs clone:  bash labs/m1/setup.sh
#
# It creates a 2-node kind cluster named ckne-m1 with Cilium and Hubble, adds Istio ambient and Prometheus,
# and deploys the vote app, redis, a client pod and a second app (web) into the namespace m1-lab.
# Your kubeconfig file is labs/m1/kubeconfig. Your own ~/.kube/config is never changed.
# Safe to run again: it deletes the earlier ckne-m1 cluster first.
# Cold it takes about 10 to 12 minutes, nearly all of it image pulls. Warm it takes about 4 minutes.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"

NAME=ckne-m1
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"

# This lab was run with Helm v4.x only, so the pre-flight line names only that.
export CKNE_HELM_NOTE="(this lab was tested with Helm v4.x)"
ckne_preflight helm cilium istioctl
export CKNE_SKIP_PREFLIGHT=1     # the checks above already ran
bash "$CL/base.sh" "$NAME" "$KC" 2
bash "$CL/mesh.sh" "$NAME" "$KC" prometheus

export KUBECONFIG="$KC"
ckne_log "deploying the vote app, redis, a client pod and the web app into namespace m1-lab"
kubectl apply -f "$HERE/app.yaml" >/dev/null
for d in vote redis web; do
  kubectl -n m1-lab rollout status "deployment/$d" --timeout=300s >/dev/null
done
kubectl -n m1-lab wait --for=condition=Ready pod/client --timeout=300s >/dev/null
# Make m1-lab the default namespace of this context, so commands need no -n.
kubectl config set-context --current --namespace=m1-lab >/dev/null
ckne_log "done. Cluster $NAME is ready. Kubeconfig: labs/m1/kubeconfig, context kind-$NAME, namespace m1-lab."

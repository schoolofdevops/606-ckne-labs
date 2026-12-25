#!/usr/bin/env bash
# labs/m5/setup.sh: build the practice cluster for Week 2, Day 1 (pods with more than one network interface).
# Run it from the top folder of your labs clone:  bash labs/m5/setup.sh
#
# It creates a 3-node kind cluster named ckne-m5 with Cilium (the cluster network), then adds Multus and the
# CNI plugins that make a second interface (macvlan, bridge, ipvlan, static), see labs/clusters/multus.sh.
# It creates the namespace m5-lab and makes it the default namespace of the context kind-ckne-m5.
# Your kubeconfig file is labs/m5/kubeconfig. Your own ~/.kube/config is never changed.
# Safe to run again: it deletes the earlier ckne-m5 cluster first and resets pod-b.yaml and the task files.
# Cold it takes about 6 to 8 minutes (image pulls). Warm it takes about 3 to 4 minutes.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"

NAME=ckne-m5
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"

ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1     # the checks above already ran
bash "$CL/base.sh" "$NAME" "$KC" 3
bash "$CL/multus.sh" "$NAME" "$KC"

export KUBECONFIG="$KC"
# Files the task may change are copies of the committed *.orig.yaml files.
cp "$HERE/pod-b.orig.yaml" "$HERE/pod-b.yaml"
rm -f "$HERE/task-app.yaml" "$HERE/task-db.yaml" "$HERE/task-net.yaml"
kubectl create namespace m5-lab >/dev/null
# Make m5-lab the default namespace of this context, so commands need no -n.
kubectl config set-context --current --namespace=m5-lab >/dev/null
ckne_log "done. Cluster $NAME is ready (3 nodes, Cilium $CILIUM_VERSION, Multus $MULTUS_VERSION). Kubeconfig: labs/m5/kubeconfig, context kind-$NAME, namespace m5-lab."

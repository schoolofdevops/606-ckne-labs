#!/usr/bin/env bash
# labs/m22/setup.sh: build the practice cluster for Week 6, Day 3 (flows and traffic logs).
# Run it from the top folder of your labs clone:  bash labs/m22/setup.sh
# It creates a 2-node kind cluster named ckne-m22 (one control plane node, one worker) with Cilium (kube-proxy
# replacement) and Hubble with its relay, then starts the applications of app.yaml in the namespace m22-lab:
# vote, redis and five small callers (shop, reader, report, lookup, probe) that send traffic in a loop.
# The namespace m22-lab is the default of the context kind-ckne-m22. Kubeconfig: labs/m22/kubeconfig
# (your ~/.kube/config is never changed). No network policy exists yet: fault.sh adds them in Part 2.
# Safe to run again: it deletes the earlier ckne-m22 cluster first.
# Measured on a slow remote host (USB disk, cold images): about 15 minutes (853 to 882 seconds, three runs). See planning/lab-tests/m22.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m22
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium hubble
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"
kubectl create namespace m22-lab >/dev/null
kubectl config set-context --current --namespace=m22-lab >/dev/null
ckne_log "starting vote, redis and the callers (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
for d in vote redis shop reader report lookup probe; do
  kubectl -n m22-lab rollout status deployment/$d --timeout=300s >/dev/null
done
# Give the callers a moment, so Hubble already holds flows when the lab starts.
sleep 10
ckne_log "done. Cluster $NAME is ready (2 nodes; vote, redis and five callers in m22-lab). Kubeconfig: labs/m22/kubeconfig, context kind-$NAME, namespace m22-lab."

#!/usr/bin/env bash
# labs/m8/setup.sh: build the practice cluster for Week 2, Day 4 (customising CoreDNS).
# Run it from the top folder of your labs clone:  bash labs/m8/setup.sh
#
# It creates a 2-node kind cluster named ckne-m8 (one control plane node, one worker) with Cilium (kube-proxy
# replacement), then adds:
#   namespace m8-lab:   the vote app (Deployment and Service vote), a pod dnstool with nslookup and dig,
#                       and corp-dns, a small test DNS server (CoreDNS with two zone files) behind the Service
#                       corp-dns, which has the fixed cluster IP 10.11.0.53 (see corp-dns.yaml)
#   namespace m8-other: a second pod dnstool
# It makes m8-lab the default namespace of the context kind-ckne-m8. Your kubeconfig file is labs/m8/kubeconfig.
# Your own ~/.kube/config is never changed.
# It writes coredns.yaml, the file you edit, as a copy of coredns.orig.yaml (the ConfigMap of CoreDNS as the cluster
# had it at the start). It writes it again every time, so a second run starts clean.
# Safe to run again: it deletes the earlier ckne-m8 cluster first.
# Measured: see planning/lab-tests/m8.md (about 5 minutes with the images on the machine).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"

NAME=ckne-m8
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"

ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1     # the checks above already ran
bash "$CL/base.sh" "$NAME" "$KC" 2

export KUBECONFIG="$KC"
cd "$HERE"
cp coredns.orig.yaml coredns.yaml

kubectl create namespace m8-lab >/dev/null
kubectl create namespace m8-other >/dev/null
kubectl config set-context --current --namespace=m8-lab >/dev/null
ckne_log "starting the vote pods, the DNS tool pods and the test DNS server (the first start pulls the images)"
kubectl apply -f app.yaml -f other.yaml -f corp-dns.yaml >/dev/null
kubectl rollout status deployment/vote --timeout=300s >/dev/null
kubectl rollout status deployment/corp-dns --timeout=300s >/dev/null
kubectl wait --for=condition=Ready pod/dnstool --timeout=300s >/dev/null
kubectl wait --for=condition=Ready pod/dnstool -n m8-other --timeout=300s >/dev/null
# The start state: this cluster must have the CoreDNS configuration that coredns.orig.yaml holds.
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > "$HERE/.corefile.now"
if ! diff <(kubectl create --dry-run=client -f coredns.orig.yaml -o jsonpath='{.data.Corefile}') "$HERE/.corefile.now" >/dev/null; then
  rm -f "$HERE/.corefile.now"; ckne_die "the Corefile of this cluster differs from coredns.orig.yaml. Report this."
fi
rm -f "$HERE/.corefile.now"
ckne_log "done. Cluster $NAME is ready (2 nodes, vote and dnstool in m8-lab, dnstool in m8-other, test DNS server corp-dns). Kubeconfig: labs/m8/kubeconfig, context kind-$NAME, namespace m8-lab. The file to edit is labs/m8/coredns.yaml."

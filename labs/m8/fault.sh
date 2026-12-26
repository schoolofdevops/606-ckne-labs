#!/usr/bin/env bash
# labs/m8/fault.sh: Part 5 of the Day 4 lab. It plays a colleague who changes the CoreDNS ConfigMap and restarts the
# DNS pods. It writes coredns.yaml as a copy of coredns-fault.orig.yaml (your three changes from Parts 2 to 4 plus one
# mistake), applies it, and deletes the CoreDNS pods so that they start with the new file.
# Run from labs/m8 (cd labs/m8). Safe to run again.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m8"
$K get namespace m8-lab >/dev/null 2>&1 || { echo "fault: no ckne-m8 cluster. Go to the top folder (cd ../..), run bash labs/m8/setup.sh, then cd labs/m8" >&2; exit 1; }
cd "$HERE"
cp coredns-fault.orig.yaml coredns.yaml
$K apply -f coredns.yaml >/dev/null 2>&1
$K -n kube-system delete pod -l k8s-app=kube-dns --wait=true >/dev/null
echo "fault: done. The ConfigMap coredns is changed and the CoreDNS pods are restarted (file coredns.yaml)."

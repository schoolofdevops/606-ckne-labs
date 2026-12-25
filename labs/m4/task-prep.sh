#!/usr/bin/env bash
# labs/m4/task-prep.sh: prepare the closing timed task of the Day 4 lab.
# Run from labs/m4 (cd labs/m4), after Part 5. It plays a colleague: it starts the namespace m4-task with the pod shop
# (file shop.yaml), the pod catalog and the Service catalog, and it changes something on one node. It takes about 30 seconds.
# Safe to run again: it starts from a clean namespace and resets shop.yaml.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m4"
say() { echo "task-prep: $*"; }
$K -n m4-lab get pod client >/dev/null 2>&1 || { echo "task-prep: no ckne-m4 cluster. Go to the top folder (cd ../..), run bash labs/m4/setup.sh, then cd labs/m4" >&2; exit 1; }
cd "$HERE"
# undo an earlier try: the firewall rules of this script on every node, then the namespace
for n in ckne-m4-control-plane ckne-m4-worker ckne-m4-worker2; do
  case "$n" in ckne-m4-*) ;; *) exit 1 ;; esac
  while docker exec "$n" iptables -D OUTPUT -p udp --dport 8472 -j DROP 2>/dev/null; do :; done
  for ip in $($K get nodes -o jsonpath='{.items[*].status.addresses[?(@.type=="InternalIP")].address}'); do
    while docker exec "$n" iptables -D OUTPUT -d "$ip" -p udp --dport 8472 -j DROP 2>/dev/null; do :; done
    while docker exec "$n" iptables -D INPUT -s "$ip" -p udp --dport 8472 -j DROP 2>/dev/null; do :; done
  done
done
$K delete namespace m4-task --ignore-not-found --wait=true >/dev/null
cp shop.orig.yaml shop.yaml

$K create namespace m4-task >/dev/null
$K -n m4-task apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: catalog
  labels:
    app: catalog
spec:
  nodeSelector:
    kubernetes.io/hostname: ckne-m4-worker2
  containers:
  - name: catalog
    image: schoolofdevops/vote:v1
    ports:
    - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: catalog
spec:
  selector:
    app: catalog
  ports:
  - port: 80
YAML
$K apply -f shop.yaml >/dev/null
$K -n m4-task wait --for=condition=Ready pod/catalog pod/shop --timeout=180s >/dev/null

dst=$($K get node ckne-m4-worker2 -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')
docker exec ckne-m4-worker iptables -I OUTPUT 1 -d "$dst" -p udp --dport 8472 -j DROP
say "ready. Start your timer now."

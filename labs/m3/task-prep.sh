#!/usr/bin/env bash
# labs/m3/task-prep.sh: prepare the closing timed task of the Day 3 lab.
# Run from labs/m3 (cd labs/m3), after Part 4. It plays the part of a colleague: it rebuilds the node ckne-m3-worker2
# (the node leaves and joins again), cuts the pool list in cilium-m3.yaml back to the two blocks the other nodes hold, applies that, and starts
# the Deployment catalog in the namespace m3-task. It takes about a minute. It also removes the Deployments fill and fresh.
# Safe to run again: it starts from a clean namespace.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m3"
say() { echo "task-prep: $*"; }
$K get nodes >/dev/null 2>&1 || { echo "task-prep: no ckne-m3 cluster. Go to the top folder (cd ../..), run bash labs/m3/setup.sh, then cd labs/m3" >&2; exit 1; }
ready=$($K get nodes --no-headers 2>/dev/null | grep -c ' Ready' || true)
[ "$ready" = "3" ] || { echo "task-prep: all 3 nodes must be Ready. Finish Part 4 of the lab first." >&2; exit 1; }
cd "$HERE"
$K -n m3-lab delete deployment fill fresh --ignore-not-found >/dev/null
$K delete namespace m3-task --ignore-not-found --wait=true >/dev/null

say "the node ckne-m3-worker2 leaves the cluster"
docker stop ckne-m3-worker2 >/dev/null
$K delete ciliumnode ckne-m3-worker2 --ignore-not-found >/dev/null
# The pool list is cut back to the blocks the other two nodes hold now, so that no block is left for ckne-m3-worker2.
b1=$($K get ciliumnode ckne-m3-control-plane -o jsonpath='{.spec.ipam.podCIDRs[0]}')
b2=$($K get ciliumnode ckne-m3-worker -o jsonpath='{.spec.ipam.podCIDRs[0]}')
[ -n "$b1" ] && [ -n "$b2" ] || { echo "task-prep: the other two nodes must hold a block. Finish Part 4 of the lab first." >&2; exit 1; }
blocks=$(printf '%s\n%s\n' "$b1" "$b2" | LC_ALL=C sort | tr '\n' ' ')
awk -v blocks="$blocks" 'BEGIN{n=split(blocks,b," ")} $0=="      - 10.20.0.0/27"{for(i=1;i<=n;i++)print "      - " b[i]; found=1; next} {print} END{exit found?0:1}' \
  cilium-m3.orig.yaml > cilium-m3.yaml.new || { echo "task-prep: cilium-m3.orig.yaml has no line for 10.20.0.0/27" >&2; rm -f cilium-m3.yaml.new; exit 1; }
mv cilium-m3.yaml.new cilium-m3.yaml
helm --kube-context kind-ckne-m3 --kubeconfig "$HERE/kubeconfig" upgrade cilium cilium --repo https://helm.cilium.io/ --version 1.20.6 \
  --namespace kube-system -f cilium-m3.yaml >/dev/null
$K -n kube-system rollout restart deployment/cilium-operator >/dev/null
$K -n kube-system rollout status deployment/cilium-operator --timeout=180s >/dev/null

say "the node ckne-m3-worker2 joins again, and the application is deployed"
docker start ckne-m3-worker2 >/dev/null
$K create namespace m3-task >/dev/null
$K -n m3-task apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: catalog
spec:
  replicas: 10
  selector:
    matchLabels:
      app: catalog
  template:
    metadata:
      labels:
        app: catalog
    spec:
      nodeSelector:
        kubernetes.io/hostname: ckne-m3-worker2
      containers:
      - name: pause
        image: registry.k8s.io/pause:3.10
YAML
for _ in $(seq 1 30); do
  $K get node ckne-m3-worker2 --no-headers 2>/dev/null | grep -q ' Ready' && break
  sleep 5
done
sleep 20
say "ready. Start your timer now."

#!/usr/bin/env bash
# labs/m4/fault-3.sh: Day 4, Part 5. Plays a colleague who changes something in the kube-system namespace.
# It then waits until the pod client can no longer resolve the Service web.
# Run from labs/m4 (cd labs/m4). Safe to run again.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m4"
$K -n m4-lab get pod client >/dev/null 2>&1 || { echo "fault-3: no ckne-m4 cluster. Go to the top folder (cd ../..), run bash labs/m4/setup.sh, then cd labs/m4" >&2; exit 1; }
$K -n kube-system patch service kube-dns -p '{"spec":{"selector":{"k8s-app":"coredns"}}}' >/dev/null
for _ in $(seq 1 15); do
  $K -n m4-lab exec client -- nslookup web.m4-lab.svc.cluster.local >/dev/null 2>&1 || { echo "fault-3: done. The colleague has changed something. Test the names again."; exit 0; }
  sleep 2
done
echo "fault-3: names still resolve. Run this script again." >&2
exit 1

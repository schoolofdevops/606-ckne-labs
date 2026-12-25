#!/usr/bin/env bash
# labs/m4/fault-1.sh: Day 4, Part 1. Plays a colleague who changes something on one node.
# It appends one firewall rule on the node ckne-m4-worker2, then waits until the pod client can no longer reach web-b.
# Run from labs/m4 (cd labs/m4). Safe to run again: it removes an earlier copy of its rule first.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m4 -n m4-lab"
$K get pod client >/dev/null 2>&1 || { echo "fault-1: no ckne-m4 cluster. Go to the top folder (cd ../..), run bash labs/m4/setup.sh, then cd labs/m4" >&2; exit 1; }
node=ckne-m4-worker2
case "$node" in ckne-*) ;; *) exit 1 ;; esac
src=$($K get pod tap-worker -o jsonpath='{.status.hostIP}')
while docker exec "$node" iptables -D INPUT -s "$src" -p udp --dport 8472 -j DROP 2>/dev/null; do :; done
docker exec "$node" iptables -A INPUT -s "$src" -p udp --dport 8472 -j DROP
web_b=$($K get pod web-b -o jsonpath='{.status.podIP}')
for _ in $(seq 1 10); do
  $K exec client -- wget -q -T 2 -O /dev/null "http://$web_b" >/dev/null 2>&1 || { echo "fault-1: done. The colleague has changed something. Test the connection from client to web-b again."; exit 0; }
done
echo "fault-1: the connection still works. Run this script again." >&2
exit 1

#!/usr/bin/env bash
# labs/m4/fault-2.sh: Day 4, Part 4. Plays a colleague who hands you a pod, written in dns-client.yaml.
# It resets dns-client.yaml to the colleague's version and starts the pod dns-client in the namespace m4-lab.
# Run from labs/m4 (cd labs/m4). Safe to run again: it deletes the earlier pod first.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m4 -n m4-lab"
$K get pod client >/dev/null 2>&1 || { echo "fault-2: no ckne-m4 cluster. Go to the top folder (cd ../..), run bash labs/m4/setup.sh, then cd labs/m4" >&2; exit 1; }
cd "$HERE"
$K delete pod dns-client --ignore-not-found --wait=true >/dev/null
cp dns-client.orig.yaml dns-client.yaml
$K apply -f dns-client.yaml >/dev/null
$K wait --for=condition=Ready pod/dns-client --timeout=120s >/dev/null
echo "fault-2: done. The pod dns-client is running (file dns-client.yaml)."

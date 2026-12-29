#!/usr/bin/env bash
# labs/m23/fault.sh: adds a 2-second delay at one hop of the chain (Part 3). Run from labs/m23.
# It applies fault-delay.yaml (a VirtualService on the Service ratings), waits until the waypoint has the rule,
# and sends 10 requests so that traces exist. About 50 seconds.
# It does not say which hop is slow. The traces show it.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m23"
$K get namespace m23-lab >/dev/null 2>&1 || { echo "fault: no ckne-m23 cluster. Run bash labs/m23/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K apply -f fault-delay.yaml >/dev/null
sleep 15
bash "$HERE/t.sh" send 10 >/dev/null
echo "fault: a slow hop is in place and 10 requests were sent. Look at the newest trace."

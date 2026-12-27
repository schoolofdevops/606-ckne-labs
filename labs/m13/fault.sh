#!/usr/bin/env bash
# labs/m13/fault.sh: start the fault of Part 5. Run from labs/m13. Copies reporter-egress.orig.yaml over reporter-egress.yaml
# and applies it, so Part 5 always starts from the broken policy. Prints nothing when it works. About 5 seconds (not yet measured).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m13"
$K get namespace m13-lab >/dev/null 2>&1 || { echo "fault: no ckne-m13 cluster. Run bash labs/m13/setup.sh first." >&2; exit 1; }
cd "$HERE"
cp reporter-egress.orig.yaml reporter-egress.yaml
$K -n m13-lab apply -f reporter-egress.yaml >/dev/null
sleep 5

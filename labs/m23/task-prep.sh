#!/usr/bin/env bash
# labs/m23/task-prep.sh: prepare the closing timed task of Day 4 (namespace m23-lab). Run from labs/m23 after Part 4.
# Removes the delay of Part 3 and the relay of Part 4 (if they are still there), removes an earlier slow-hop.txt, writes
# the Telemetry resource of Part 1 again (100 percent sampling), applies the fault rule (kept inside this script), waits
# until the waypoint has the rule, and sends 10 requests so that traces exist.
# About 50 seconds.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m23"
$K get namespace m23-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m23 cluster. Run bash labs/m23/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K -n m23-lab delete virtualservice ratings-delay details-route --ignore-not-found >/dev/null
$K -n m23-lab delete -f relay.yaml --ignore-not-found >/dev/null
rm -f slow-hop.txt
# A step of the task may have scaled an application Deployment down: put details back to one pod.
$K -n m23-lab scale deployment/details-v1 --replicas=1 >/dev/null
$K -n m23-lab rollout status deployment/details-v1 --timeout=120s >/dev/null
# Always writes the Part 1 resource again (same name), so a lower sampling rate from an optional section cannot hide traces.
{
  $K apply -f - >/dev/null <<'YAML'
apiVersion: telemetry.istio.io/v1
kind: Telemetry
metadata:
  name: tracing
  namespace: m23-lab
spec:
  targetRefs:
  - group: gateway.networking.k8s.io
    kind: Gateway
    name: waypoint
  tracing:
  - providers:
    - name: jaeger
    randomSamplingPercentage: 100
YAML
}
$K apply -f - >/dev/null <<'YAML'
apiVersion: networking.istio.io/v1
kind: VirtualService
metadata:
  name: details-route
  namespace: m23-lab
spec:
  hosts:
  - details
  http:
  - fault:
      delay:
        percentage:
          value: 100
        fixedDelay: 1500ms
    route:
    - destination:
        host: details
YAML
sleep 15
bash "$HERE/t.sh" send 10 >/dev/null
echo "task-prep: ready. Start your timer now."

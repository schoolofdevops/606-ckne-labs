#!/usr/bin/env bash
# labs/m9/fault.sh <dns|service|endpoints|policy|datapath>: plays a colleague who breaks the request path in one layer.
# It first resets the path (app.yaml, no policy, no canary, CoreDNS at 2 pods), then applies one fault. Run from labs/m9.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m9"
$K get namespace m9-lab >/dev/null 2>&1 || { echo "fault: no ckne-m9 cluster. Go to the top folder, run bash labs/m9/setup.sh, then cd labs/m9" >&2; exit 1; }
cd "$HERE"
$K -n kube-system scale deployment/coredns --replicas=2 >/dev/null
$K -n m9-lab delete networkpolicy vote-allow-web --ignore-not-found >/dev/null
$K -n m9-lab delete deployment vote-canary --ignore-not-found >/dev/null
$K -n m9-lab label pod client role- >/dev/null 2>&1 || true
$K -n m9-lab apply -f app.yaml >/dev/null
$K -n m9-lab patch service vote --type=merge -p '{"spec":{"selector":{"app":"vote"},"ports":[{"name":"web","port":80,"targetPort":"web"}]}}' >/dev/null
$K -n m9-lab patch deployment vote -p '{"spec":{"template":{"spec":{"containers":[{"name":"vote","readinessProbe":null}]}}}}' >/dev/null
$K -n kube-system rollout status deployment/coredns --timeout=120s >/dev/null
$K -n m9-lab rollout status deployment/vote --timeout=120s >/dev/null
# settle: wait (up to about 40 seconds) until the client sees at least one failed request, so the fault is live on the nodes.
settle() {
  local i j c
  for i in $(seq 1 20); do
    for j in 1 2 3 4 5 6; do
      c=$($K -n m9-lab exec client -- curl -s -m 2 -o /dev/null -w '%{http_code}' http://vote 2>/dev/null || true)
      [ "$c" = 200 ] || return 0
    done
    sleep 1
  done
  echo "fault: warning: the path still answers 200" >&2
}
case "${1:-}" in
  dns) $K -n kube-system scale deployment/coredns --replicas=0 >/dev/null
       $K -n kube-system wait --for=delete pod -l k8s-app=kube-dns --timeout=60s >/dev/null 2>&1 || true
       settle ;;
  service) $K -n m9-lab patch service vote --type=merge -p '{"spec":{"ports":[{"name":"web","port":80,"targetPort":8080}]}}' >/dev/null; settle ;;
  endpoints)
    # scale to 0 first, so no old healthy pod keeps answering while the new pods wait for their readiness probe
    $K -n m9-lab scale deployment/vote --replicas=0 >/dev/null
    $K -n m9-lab wait --for=delete pod -l app=vote --timeout=60s >/dev/null 2>&1 || true
    $K -n m9-lab patch deployment vote -p '{"spec":{"template":{"spec":{"containers":[{"name":"vote","readinessProbe":{"httpGet":{"path":"/ready","port":"web"},"periodSeconds":3}}]}}}}' >/dev/null
    $K -n m9-lab scale deployment/vote --replicas=2 >/dev/null
    sleep 8; settle ;;
  policy) $K -n m9-lab apply -f policy.yaml >/dev/null; settle ;;
  datapath) $K -n m9-lab apply -f canary.yaml >/dev/null; $K -n m9-lab rollout status deployment/vote-canary --timeout=120s >/dev/null; settle ;;
  *) echo "usage: bash fault.sh dns|service|endpoints|policy|datapath" >&2; exit 2 ;;
esac
echo "fault: done ($1). The request path is broken in one place. Find it with the method."

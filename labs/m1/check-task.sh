#!/usr/bin/env bash
# labs/m1/check-task.sh: score the closing timed task of the m1 lab. Run it after you stop the timer.
# Prints PASS or FAIL for each requirement, and exits 1 if any one fails.
# Run from labs/m1 (cd labs/m1).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m1 -n m1-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }

# Give a rollout or an endpoint update that is still finishing a few seconds to settle.
for _ in 1 2 3 4 5 6; do
  ready=$($K get deployment api -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
  eps=$($K get endpoints api -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
  [ "$ready" = "2" ] && [ "$eps" = "2" ] && break
  sleep 5
done

# A Service change takes a second or two to reach the node, so try the request a few times.
for _ in 1 2 3 4 5 6; do
  code=$($K exec client -- curl -s -m 5 -o /dev/null -w '%{http_code}' http://api 2>/dev/null)
  [ "$code" = "200" ] && break
  sleep 2
done
[ "$code" = "200" ] && ok "a request from pod client to http://api answers 200" || no "a request from pod client to http://api answers 200 (got: ${code:-no answer})"
[ "$eps" = "2" ] && ok "Service api lists 2 endpoints" || no "Service api lists 2 endpoints (found: $eps)"
port=$($K get service api -o jsonpath='{.spec.ports[0].port}' 2>/dev/null)
[ "$port" = "80" ] && ok "Service api listens on port 80" || no "Service api listens on port 80 (found: ${port:-none})"
rep=$($K get deployment api -o jsonpath='{.spec.replicas}/{.status.readyReplicas}/{.spec.template.spec.containers[0].image}' 2>/dev/null)
[ "$rep" = "2/2/schoolofdevops/vote:v1" ] && ok "Deployment api runs 2 ready pods of schoolofdevops/vote:v1" || no "Deployment api runs 2 ready pods of schoolofdevops/vote:v1 (found: ${rep:-none}, written as replicas/ready/image)"
phase=$($K get pod client -o jsonpath='{.status.phase}' 2>/dev/null)
[ "$phase" = "Running" ] && ok "pod client is still running" || no "pod client is still running (found: ${phase:-none})"

[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"

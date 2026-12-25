#!/usr/bin/env bash
# labs/m2/check-task.sh: score the closing timed task of the m2 lab. Run it after you stop the timer.
# Prints PASS or FAIL for each requirement, and exits 1 if any one fails.
# Run from labs/m2 (cd labs/m2).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KC="$HERE/kubeconfig"
ctx=$(kubectl --kubeconfig "$KC" config current-context 2>/dev/null)
case "$ctx" in kind-ckne-*) ;; *) echo "check-task: no lab cluster in labs/m2/kubeconfig" >&2; exit 2 ;; esac
K="kubectl --kubeconfig $KC --context $ctx"
KT="$K -n m2-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }

# Give a node, agent or rollout that is still settling up to 40 seconds.
for _ in $(seq 1 8); do
  notready=$($K get nodes --no-headers 2>/dev/null | command grep -vc ' Ready ')
  want=$($K -n kube-system get daemonset cilium -o jsonpath='{.status.desiredNumberScheduled}' 2>/dev/null)
  have=$($K -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}' 2>/dev/null)
  ready=$($KT get deployment api -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
  [ "$notready" = "0" ] && [ -n "$want" ] && [ "$want" = "${have:-0}" ] && [ "$ready" = "2" ] && break
  sleep 5
done

[ "$notready" = "0" ] && ok "every node is Ready" || no "every node is Ready (not Ready: $notready)"
[ -n "$want" ] && [ "$want" = "${have:-0}" ] && ok "a Cilium agent is ready on every node" || no "a Cilium agent is ready on every node (ready: ${have:-0} of ${want:-?})"

missing=0
for n in $($K get nodes -o name 2>/dev/null | sed 's#^node/##'); do
  case "$n" in ckne-*) ;; *) continue ;; esac
  docker exec "$n" sh -c 'ls /etc/cni/net.d 2>/dev/null | grep -q cilium' 2>/dev/null || missing=$((missing + 1))
done
[ "$missing" = "0" ] && ok "every node has a Cilium CNI configuration file in /etc/cni/net.d" || no "every node has a Cilium CNI configuration file in /etc/cni/net.d (nodes without one: $missing)"

rep=$($KT get deployment api -o jsonpath='{.spec.replicas}/{.status.readyReplicas}/{.spec.template.spec.containers[0].image}' 2>/dev/null)
[ "$rep" = "2/2/schoolofdevops/vote:v1" ] && ok "Deployment api runs 2 ready pods of schoolofdevops/vote:v1" || no "Deployment api runs 2 ready pods of schoolofdevops/vote:v1 (found: ${rep:-none}, written as replicas/ready/image)"

# A new pod can take a few seconds to be reachable, so try the request a few times.
for _ in 1 2 3 4; do
  code=$($KT exec client -- curl -s -m 3 -o /dev/null -w '%{http_code}' http://api 2>/dev/null)
  [ "$code" = "200" ] && break
  sleep 2
done
[ "$code" = "200" ] && ok "a request from pod client to http://api answers 200" || no "a request from pod client to http://api answers 200 (got: ${code:-no answer})"

phase=$($KT get pod client -o jsonpath='{.status.phase}' 2>/dev/null)
[ "$phase" = "Running" ] && ok "pod client is still running" || no "pod client is still running (found: ${phase:-none})"

[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"

#!/usr/bin/env bash
# labs/m4/check-task.sh: score the closing timed task of the Day 4 lab. Run it after you stop the timer.
# Prints PASS or FAIL for each requirement, and exits 1 if any one fails.
# A failing check retries for a while, so a run with failures takes about 30 to 60 seconds.
# Run from labs/m4 (cd labs/m4).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m4 -n m4-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
dns_ip=$(kubectl --kubeconfig "$HERE/kubeconfig" --context kind-ckne-m4 -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}' 2>/dev/null)

resolv=""
for _ in 1 2 3 4; do
  resolv=$($K exec shop -- cat /etc/resolv.conf 2>/dev/null) && break
  sleep 3
done
echo "$resolv" | grep -q "^nameserver $dns_ip\$" && [ "$(echo "$resolv" | grep -c '^nameserver')" = "1" ] \
  && ok "shop sends its DNS queries to the cluster DNS Service ($dns_ip) and to nothing else" \
  || no "shop sends its DNS queries to the cluster DNS Service ($dns_ip) and to nothing else"
echo "$resolv" | grep '^search' | grep -q 'm4-task.svc.cluster.local' \
  && ok "the search list of shop starts from its own namespace (m4-task.svc.cluster.local)" \
  || no "the search list of shop starts from its own namespace (m4-task.svc.cluster.local)"

# busybox nslookup does not always exit 1 on a failed lookup, so read the answer itself: the address of the Service.
svc_ip=$($K get service catalog -o jsonpath='{.spec.clusterIP}' 2>/dev/null)
got=1
for _ in 1 2 3 4 5; do
  $K exec shop -- nslookup catalog.m4-task.svc.cluster.local 2>/dev/null | grep -q "^Address: *$svc_ip\$" && { got=0; break; }
  sleep 3
done
[ "$got" = 0 ] && ok "shop resolves catalog.m4-task.svc.cluster.local to the address of the Service" || no "shop resolves catalog.m4-task.svc.cluster.local to the address of the Service"

got=1
for _ in 1 2 3 4 5; do
  $K exec shop -- wget -q -T 3 -O /dev/null http://catalog >/dev/null 2>&1 && { got=0; break; }
  sleep 3
done
[ "$got" = 0 ] && ok "shop fetches http://catalog and gets an answer" || no "shop fetches http://catalog and gets an answer"

n1=$($K get pod shop -o jsonpath='{.spec.nodeName}' 2>/dev/null)
n2=$($K get pod catalog -o jsonpath='{.spec.nodeName}' 2>/dev/null)
[ -n "$n1" ] && [ -n "$n2" ] && [ "$n1" != "$n2" ] \
  && ok "shop and catalog run on two different nodes" \
  || no "shop and catalog run on two different nodes (shop: ${n1:-none}, catalog: ${n2:-none})"

bad=0
for n in ckne-m4-control-plane ckne-m4-worker ckne-m4-worker2; do
  c=$(docker exec "$n" iptables -S 2>/dev/null | grep -c -E 'dport 8472.*-j (DROP|REJECT)' || true)
  bad=$((bad + c))
done
[ "$bad" = "0" ] && ok "no node has a firewall rule that drops the tunnel traffic (UDP port 8472)" \
  || no "no node has a firewall rule that drops the tunnel traffic (UDP port 8472) (rules found: $bad)"

[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"

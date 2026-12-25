#!/usr/bin/env bash
# labs/m5/check-task.sh: score the closing timed task of the Day 1 lab. Run it after you stop the timer.
# Prints PASS or FAIL for each requirement, and exits 1 if any one fails.
# A failing check retries for a while, so a run with failures takes about 10 to 35 seconds.
# Run from labs/m5 (cd labs/m5).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m5 -n m5-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }

# phase NAME: print the phase of a pod, retrying for up to 12 seconds
phase() { local p="" i; for i in 1 2 3 4; do p=$($K get pod "$1" -o jsonpath='{.status.phase}' 2>/dev/null); [ "$p" = Running ] && break; sleep 3; done; echo "$p"; }
# net1addr NAME: the IPv4 address of the interface net1 inside the pod (empty if there is none)
net1addr() { $K exec "$1" -- ip -4 addr show net1 2>/dev/null | awk '/inet /{split($2,a,"/"); print a[1]; exit}'; }

[ "$(phase app)" = Running ] && ok "pod app is Running" || no "pod app is Running"
[ "$(phase db)" = Running ] && ok "pod db is Running" || no "pod db is Running"

app_ip=$(net1addr app); db_ip=$(net1addr db)
case "$app_ip" in 192.168.60.*) ok "app has an interface net1 with an address from 192.168.60.0/24" ;; *) no "app has an interface net1 with an address from 192.168.60.0/24" ;; esac
case "$db_ip" in 192.168.60.*) ok "db has an interface net1 with an address from 192.168.60.0/24" ;; *) no "db has an interface net1 with an address from 192.168.60.0/24" ;; esac

got=1
if [ -n "$app_ip" ] && [ -n "$db_ip" ] && [ "$app_ip" != "$db_ip" ]; then
  for _ in 1 2 3; do
    $K exec app -- ping -c 2 -W 2 -I net1 "$db_ip" >/dev/null 2>&1 && { got=0; break; }
    sleep 3
  done
fi
[ "$got" = 0 ] && ok "app reaches the net1 address of db with ping" || no "app reaches the net1 address of db with ping"

$K get network-attachment-definitions backend-net -o jsonpath='{.spec.config}' 2>/dev/null | grep -q '192.168.60.0/24' \
  && ok "the network backend-net still has the address range 192.168.60.0/24" \
  || no "the network backend-net still has the address range 192.168.60.0/24"

[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"

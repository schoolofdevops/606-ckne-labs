#!/usr/bin/env bash
# labs/m7/check-task.sh: score the closing timed task of the Day 3 lab. Run it after you stop the timer.
# Prints PASS or FAIL for each requirement, and exits 1 if any one fails.
# A failing check retries for a while, so a run with failures takes about 1 to 2 minutes.
# Run from labs/m7 (cd labs/m7).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m7"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }

# retry CMD: run a shell command up to 5 times, 3 seconds apart; succeed on the first success
retry() { local i; for i in 1 2 3 4 5; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }

node_ip() { $K get node "$1" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}' 2>/dev/null; }
outside() { docker exec ckne-m7-external wget -q -T 3 -O /dev/null "$1"; }
cilium_kpr() { $K -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status 2>/dev/null | grep -E '^KubeProxyReplacement: +True' ; }
agents() { $K -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}/{.status.desiredNumberScheduled}' 2>/dev/null; }

retry '[ "$(agents)" = "2/2" ]' && ok "both Cilium agents are Ready" || no "both Cilium agents are Ready"
retry 'cilium_kpr' && ok "Cilium reports KubeProxyReplacement True" || no "Cilium reports KubeProxyReplacement True"
if $K -n kube-system get daemonset kube-proxy >/dev/null 2>&1; then no "no kube-proxy DaemonSet exists"; else ok "no kube-proxy DaemonSet exists"; fi
retry '$K -n m7-task exec probe -- wget -q -T 3 -O /dev/null http://api' && ok "probe fetches http://api and gets an answer" || no "probe fetches http://api and gets an answer"
cp_ip=$(node_ip ckne-m7-control-plane); w_ip=$(node_ip ckne-m7-worker)
retry 'outside http://$cp_ip:30090' && ok "NodePort 30090 answers from outside on the control plane node" || no "NodePort 30090 answers from outside on the control plane node"
retry 'outside http://$w_ip:30090' && ok "NodePort 30090 answers from outside on the worker node" || no "NodePort 30090 answers from outside on the worker node"
[ "$($K -n m7-task get deployment api -o jsonpath='{.status.readyReplicas}/{.spec.replicas}' 2>/dev/null)" = "2/2" ] && ok "Deployment api has 2 of 2 pods Ready" || no "Deployment api has 2 of 2 pods Ready"
[ "$($K -n m7-task get service api -o jsonpath='{.spec.type}/{.spec.ports[0].nodePort}' 2>/dev/null)" = "NodePort/30090" ] && ok "Service api is still a NodePort Service on 30090" || no "Service api is still a NodePort Service on 30090"

[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"

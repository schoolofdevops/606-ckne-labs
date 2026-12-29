#!/usr/bin/env bash
# labs/project/faults.sh: Stage 5. It plays three colleagues who each change something in the cluster:
#   1. adds a policy in proj-tools (fault-egress.yaml)
#   2. adds a line to the CoreDNS ConfigMap and restarts the CoreDNS pods
#   3. starts a second version of the vote page (fault-next.yaml)
# Then it writes work/faults-applied and waits 75 seconds, so Prometheus has scraped the new numbers more than twice.
# Run it only after Stages 1 to 4 pass (bash labs/project/check.sh). Run from the top folder or from labs/project.
# Measured: 315 seconds on the cold replay (the second version of the vote page takes 1 to 4 minutes to become Ready on a slow
# disk, then 75 seconds of waiting). If that Deployment is not Ready after 5 minutes the script goes on instead of stopping.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-project"
$K get namespace proj-app >/dev/null 2>&1 || { echo "faults: no ckne-project cluster. Run bash labs/project/setup.sh first." >&2; exit 1; }
cd "$HERE"
mkdir -p work
if ! bash "$HERE/check.sh" 1-4 >/dev/null 2>&1; then
  echo "faults: Stages 1 to 4 do not all pass yet. Run bash labs/project/check.sh 1-4 and fix the FAIL lines first." >&2
  exit 1
fi
$K apply -f fault-egress.yaml -f fault-next.yaml >/dev/null
# the DNS change: one rewrite line before the kubernetes plugin of the Corefile
$K -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' > work/Corefile.before
awk '/^[ \t]*kubernetes[ \t]/ && !done { print "    rewrite name redis.proj-app.svc.cluster.local redis-old.proj-app.svc.cluster.local"; done=1 } { print }' work/Corefile.before > work/Corefile.after
$K -n kube-system create configmap coredns --from-file=Corefile=work/Corefile.after --dry-run=client -o yaml | $K replace -f - >/dev/null
$K -n kube-system delete pod -l k8s-app=kube-dns --wait=true >/dev/null
$K -n kube-system rollout status deployment/coredns --timeout=120s >/dev/null
$K -n proj-app rollout status deployment/vote-next --timeout=300s >/dev/null || echo "faults: the second version of the vote page is not Ready yet; going on."
touch work/faults-applied
echo "faults: three changes are in place. Waiting 75 seconds for Prometheus to scrape."
sleep 75
echo "faults: done. Run bash labs/project/check.sh 5 to see what is wrong."

#!/usr/bin/env bash
# labs/m5/task-prep.sh: prepare the closing timed task of the Day 1 lab (Week 2).
# Run from labs/m5 (cd labs/m5), after Part 4. It plays a colleague: it starts the namespace m5-task with a
# NetworkAttachmentDefinition and two pods, app and db, from the files task-net.yaml, task-app.yaml and task-db.yaml
# (copies of the *.orig.yaml files in this folder). It takes a few seconds.
# Safe to run again: it starts from a clean namespace and resets the three files.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m5"
say() { echo "task-prep: $*"; }
$K -n m5-lab get serviceaccount default >/dev/null 2>&1 || { echo "task-prep: no ckne-m5 cluster. Go to the top folder (cd ../..), run bash labs/m5/setup.sh, then cd labs/m5" >&2; exit 1; }
cd "$HERE"
$K delete namespace m5-task --ignore-not-found --wait=true >/dev/null
for f in net app db; do cp "task-$f.orig.yaml" "task-$f.yaml"; done
$K create namespace m5-task >/dev/null
$K apply -f task-net.yaml -f task-app.yaml -f task-db.yaml >/dev/null
$K -n m5-task wait --for=condition=Ready pod/db --timeout=180s >/dev/null
# Wait until the first failed attempt of app is on record, so that describe shows an event at once.
for _ in $(seq 1 30); do
  $K -n m5-task get events --field-selector involvedObject.name=app,reason=FailedCreatePodSandBox --no-headers 2>/dev/null | grep -q . && break
  sleep 2
done
say "ready. Start your timer now."

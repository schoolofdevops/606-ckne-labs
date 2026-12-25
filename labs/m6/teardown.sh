#!/usr/bin/env bash
# labs/m6/teardown.sh: delete the Day 2 cluster (ckne-m6), the container ckne-m6-external and the files the lab wrote.
# Run from the top folder of the labs clone. Only ckne-m6 and ckne-m6-external are removed.
# Your own clusters and ~/.kube/config are not touched.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"   # wording of the messages from lib.sh
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m6
ckne_assert_name ckne-m6-external
docker rm -f ckne-m6-external >/dev/null 2>&1 || true
rm -f "$HERE/kubeconfig" "$HERE/shop.yaml" "$HERE/result.yaml" "$HERE/vote-svc.yaml" "$HERE/vote-pods.yaml" \
  "$HERE/legacy.yaml" "$HERE/task-api.yaml" "$HERE/task-ledger.yaml"
echo "teardown: cluster ckne-m6 and container ckne-m6-external removed"

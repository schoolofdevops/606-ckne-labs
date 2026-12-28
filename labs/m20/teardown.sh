#!/usr/bin/env bash
# labs/m20/teardown.sh: delete the Day 1 cluster (ckne-m20) and the files the lab wrote.
# Run from the top folder of the labs clone. Only ckne-m20 is removed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m20
rm -f "$HERE/kubeconfig" "$HERE/route-plain.yaml" "$HERE/pool.yaml" "$HERE/route-pool.yaml" "$HERE/route-models.yaml" \
  "$HERE/task-pool.yaml" "$HERE/pool-failopen.yaml"
echo "teardown: cluster ckne-m20 removed"

#!/usr/bin/env bash
# labs/m21/teardown.sh: delete the Day 2 cluster (ckne-m21) and the files the lab wrote.
# Run from the top folder of the labs clone. Only ckne-m21 is removed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m21
rm -f "$HERE/kubeconfig" "$HERE/hubble-metrics-more.yaml" "$HERE/task-policy.yaml"
echo "teardown: cluster ckne-m21 removed"

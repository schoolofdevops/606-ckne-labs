#!/usr/bin/env bash
# labs/m23/teardown.sh: delete the Day 4 cluster (ckne-m23) and the files the lab wrote.
# Run from the top folder of the labs clone. Only ckne-m23 is removed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m23
rm -f "$HERE/kubeconfig" "$HERE/telemetry.yaml" "$HERE/telemetry-10.yaml" "$HERE/slow-hop.txt"
echo "teardown: cluster ckne-m23 removed"

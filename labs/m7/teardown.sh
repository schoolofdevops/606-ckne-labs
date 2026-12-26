#!/usr/bin/env bash
# labs/m7/teardown.sh: delete the Day 3 cluster (ckne-m7), the container ckne-m7-external and the files the lab wrote.
# Run from the top folder of the labs clone. Only ckne-m7 and ckne-m7-external are removed.
# Your own clusters and ~/.kube/config are not touched.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"   # wording of the messages from lib.sh
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m7
ckne_assert_name ckne-m7-external
docker rm -f ckne-m7-external >/dev/null 2>&1 || true
rm -f "$HERE/kubeconfig" "$HERE/task-api.yaml"
echo "teardown: cluster ckne-m7 and container ckne-m7-external removed"

#!/usr/bin/env bash
# labs/m5/teardown.sh: delete the Day 1 cluster (ckne-m5) and the files the lab wrote.
# Run from the top folder of the labs clone. Only the cluster ckne-m5 is deleted.
# Your own clusters and ~/.kube/config are not touched.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"   # wording of the messages from lib.sh
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m5
rm -f "$HERE/kubeconfig" "$HERE/pod-b.yaml" "$HERE/task-app.yaml" "$HERE/task-db.yaml" "$HERE/task-net.yaml"
echo "teardown: cluster ckne-m5 removed"

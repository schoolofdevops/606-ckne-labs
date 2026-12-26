#!/usr/bin/env bash
# labs/m8/teardown.sh: delete the Day 4 cluster (ckne-m8) and the files the lab wrote.
# Run from the top folder of the labs clone. Only ckne-m8 is removed. Your own clusters and ~/.kube/config are not touched.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m8
rm -f "$HERE/kubeconfig" "$HERE/coredns.yaml" "$HERE/coredns-task.yaml"
echo "teardown: cluster ckne-m8 removed"

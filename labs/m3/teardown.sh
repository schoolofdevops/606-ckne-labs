#!/usr/bin/env bash
# labs/m3/teardown.sh: delete the Day 3 cluster (ckne-m3 or the optional ckne-m3-b) and the files the lab wrote.
# Run from the top folder of the labs clone. Only clusters whose names start with ckne-m3 are deleted.
# Your own clusters and ~/.kube/config are not touched.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"   # wording of the messages from lib.sh
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m3
ckne_delete_cluster ckne-m3-b
rm -f "$HERE/kubeconfig" "$HERE/cilium-m3.yaml" "$HERE/green-pool.yaml"
echo "teardown: clusters ckne-m3 and ckne-m3-b removed"

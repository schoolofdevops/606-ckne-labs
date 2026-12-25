#!/usr/bin/env bash
# labs/m2/teardown.sh: delete the Day 2 clusters and their kubeconfig file. Run from the top folder of the labs clone.
# Only the clusters ckne-m2 and ckne-m2-b are deleted. Your own clusters and ~/.kube/config are not touched.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"   # wording of the messages from lib.sh
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m2
ckne_delete_cluster ckne-m2-b
rm -f "$HERE/kubeconfig"
echo "teardown: clusters ckne-m2 and ckne-m2-b removed"

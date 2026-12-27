#!/usr/bin/env bash
# labs/m14/teardown.sh: delete the Day 3 cluster (ckne-m14). Run from the top folder of the labs clone. Only ckne-m14 is removed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m14
rm -f "$HERE/kubeconfig"
echo "teardown: cluster ckne-m14 removed"

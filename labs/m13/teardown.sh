#!/usr/bin/env bash
# labs/m13/teardown.sh: delete the Day 2 cluster (ckne-m13). Run from the top folder of the labs clone. Only ckne-m13 and its two containers ckne-m13-partner and ckne-m13-other are removed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m13
for h in partner other; do docker rm -f "ckne-m13-$h" >/dev/null 2>&1 || true; done
rm -f "$HERE/kubeconfig"
echo "teardown: cluster ckne-m13 removed"

#!/usr/bin/env bash
# labs/m16/teardown.sh: delete the Day 1 cluster (ckne-m16). Run from the top folder of the labs clone. Only ckne-m16 is removed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m16
rm -f "$HERE/kubeconfig" "$HERE/encryption.yaml" "$HERE/node-encryption.yaml" "$HERE/ipsec.yaml" "$HERE/task-ledger.yaml"
echo "teardown: cluster ckne-m16 removed"

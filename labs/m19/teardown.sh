#!/usr/bin/env bash
# labs/m19/teardown.sh: delete the Day 4 clusters (ckne-m19-a and ckne-m19-b) and the files the lab wrote.
# Run from the top folder of the labs clone. Only these two clusters are removed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
CKNE_KUBECONFIG="$HERE/kubeconfig"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m19-a
ckne_delete_cluster ckne-m19-b
rm -f "$HERE/kubeconfig" "$HERE/vote-global.yaml" "$HERE/allow-a-only.yaml" "$HERE/task-ledger-a.yaml" "$HERE/task-ledger-b.yaml"
echo "teardown: clusters ckne-m19-a and ckne-m19-b removed"

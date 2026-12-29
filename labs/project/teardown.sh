#!/usr/bin/env bash
# labs/project/teardown.sh: delete the project cluster (ckne-project), the outside server container and the files the project wrote.
# Run from the top folder of the labs clone. Only ckne-project and ckne-project-ext are removed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
CKNE_KUBECONFIG="$HERE/kubeconfig"
ckne_delete_cluster ckne-project
docker rm -f ckne-project-ext >/dev/null 2>&1 || true
rm -rf "$HERE/kubeconfig" "$HERE/work"
echo "teardown: cluster ckne-project and container ckne-project-ext removed"

#!/usr/bin/env bash
# labs/m17/teardown.sh: delete the Day 2 cluster (ckne-m17) and the outside server container ckne-m17-ext.
# Run from the top folder of the labs clone. Only these two are removed. The Docker network "kind" is never touched.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m17
docker rm -f ckne-m17-ext >/dev/null 2>&1 || true
rm -f "$HERE/kubeconfig" "$HERE/egress.yaml" "$HERE/policy.yaml" "$HERE/exclude.yaml" "$HERE/fixed-ip.yaml" "$HERE/task-policy.yaml"
echo "teardown: cluster ckne-m17 and container ckne-m17-ext removed"

#!/usr/bin/env bash
# labs/m18/teardown.sh: delete the Day 3 cluster (ckne-m18), the router container ckne-m18-frr and the files the lab wrote.
# Run from the top folder of the labs clone. Only ckne-m18 and ckne-m18-frr are removed. The Docker network kind stays as it is.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../clusters/lib.sh"
CKNE_SAY=teardown; CKNE_DELETING="the cluster"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_cluster ckne-m18
ckne_assert_name ckne-m18-frr
docker rm -f ckne-m18-frr >/dev/null 2>&1 || true
rm -f "$HERE/kubeconfig" "$HERE/pool-l2.yaml" "$HERE/l2-policy.yaml" "$HERE/pool-bgp.yaml" "$HERE/bgp-cluster.yaml" \
  "$HERE/bgp-peer-adv.yaml" "$HERE/bgp-adv-pods.yaml" "$HERE/bgp-adv-label.yaml" "$HERE/bgp-cluster-broken.yaml" "$HERE/task-ledger.yaml"
echo "teardown: cluster ckne-m18 and container ckne-m18-frr removed"

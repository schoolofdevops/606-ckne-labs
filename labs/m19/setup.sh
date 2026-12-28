#!/usr/bin/env bash
# labs/m19/setup.sh: build the two practice clusters for Week 5, Day 4 (cross-cluster Services).
# Run it from the top folder of your labs clone:  bash labs/m19/setup.sh
# It creates two kind clusters with ONE node each: ckne-m19-a (cluster id 1, pods 10.10.0.0/16, Services 10.11.0.0/16) and
# ckne-m19-b (cluster id 2, pods 10.20.0.0/16, Services 10.21.0.0/16), installs Cilium (kube-proxy replacement, tunnel mode)
# with the cluster name and id in each, and starts the vote application in the namespace m19-lab of each cluster.
# Cluster a runs vote v1 ("Emacs"), cluster b runs vote v2 ("Tabs"). Cluster Mesh is NOT enabled: the lab does that.
# Kubeconfig: ONE file, labs/m19/kubeconfig, with two contexts, kind-ckne-m19-a and kind-ckne-m19-b.
# Your ~/.kube/config is never changed. Default namespace of both contexts: m19-lab.
# Safe to run again: it deletes the earlier ckne-m19-a and ckne-m19-b clusters first.
# Measured: NOT YET. The text draft was written without a cluster; planning/lab-tests/m19-notes.md lists what to measure.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
KC="$HERE/kubeconfig"
export KUBECONFIG="$KC"

# This day has two clusters. The pre-flight check accepts both names, and kind removes the contexts of an earlier run
# from our own kubeconfig file (never from ~/.kube/config).
CKNE_TARGET="ckne-m19-a ckne-m19-b"
CKNE_KUBECONFIG="$KC"
ckne_preflight helm cilium
CKNE_DELETING="the earlier cluster"
ckne_delete_cluster ckne-m19-a
ckne_delete_cluster ckne-m19-b
rm -f "$KC"
# Pull the images first, so a slow pull does not look like a stuck pod later.
for img in "$(grep -m1 'image: schoolofdevops/vote:v1' "$HERE/app-a.yaml" | sed 's/.*image: //')" \
           "$(grep -m1 'image: schoolofdevops/vote:v2' "$HERE/app-b.yaml" | sed 's/.*image: //')" \
           "$(grep -m1 'image: nicolaka' "$HERE/app-a.yaml" | sed 's/.*image: //')"; do
  docker pull -q "$img" >/dev/null || ckne_die "could not pull $img"
done

# make_cluster NAME POD_CIDR SERVICE_CIDR: one kind node, no CNI, no kube-proxy, its own address ranges.
make_cluster() {
  local name="$1" pods="$2" svcs="$3" cfg
  ckne_assert_name "$name"
  cfg="$(mktemp "${TMPDIR:-/tmp}/ckne-kind-XXXXXX")"
  cat > "$cfg" <<CFG
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: $name
networking:
  disableDefaultCNI: true
  kubeProxyMode: none
  podSubnet: $pods
  serviceSubnet: $svcs
nodes:
  - role: control-plane
    image: $KIND_NODE_IMAGE
CFG
  ckne_log "creating cluster $name (1 node), this takes a minute or two"
  # Both clusters write into the same kubeconfig file: kind adds the context of each one.
  kind create cluster --config "$cfg" --kubeconfig "$KC" >/dev/null 2>&1 || { rm -f "$cfg"; ckne_die "kind could not create $name. Run: kind create cluster --name $name --kubeconfig /tmp/x   to see the message, or see Troubleshooting."; }
  rm -f "$cfg"
  chmod 600 "$KC"
}

# install_cilium NAME ID: Cilium with the name and the id that Cluster Mesh needs. Both must be unique per cluster.
install_cilium() {
  local name="$1" id="$2"
  ckne_log "installing Cilium $CILIUM_VERSION in $name (cluster.name=$name, cluster.id=$id)"
  helm --kube-context "kind-$name" upgrade --install cilium cilium --repo https://helm.cilium.io/ --version "$CILIUM_VERSION" \
    --namespace kube-system -f "$HERE/cilium-mesh-values.yaml" \
    --set "cluster.name=$name" --set "cluster.id=$id" \
    --set "k8sServiceHost=$name-control-plane" >/dev/null
}

make_cluster ckne-m19-a 10.10.0.0/16 10.11.0.0/16
make_cluster ckne-m19-b 10.20.0.0/16 10.21.0.0/16
install_cilium ckne-m19-a 1
install_cilium ckne-m19-b 2
# Helm returns before the pods are ready, so wait for Cilium itself.
cilium status --wait --wait-duration 10m --context kind-ckne-m19-a >/dev/null
cilium status --wait --wait-duration 10m --context kind-ckne-m19-b >/dev/null
for c in a b; do
  kubectl --context "kind-ckne-m19-$c" wait --for=condition=Ready nodes --all --timeout=300s >/dev/null
done

cd "$HERE"
for c in a b; do
  ctx="kind-ckne-m19-$c"
  ckne_log "starting vote in $ctx (the first start pulls the images)"
  kubectl --context "$ctx" create namespace m19-lab >/dev/null
  kubectl config set-context "$ctx" --namespace=m19-lab >/dev/null
  kubectl --context "$ctx" apply -f "app-$c.yaml" >/dev/null
  kubectl --context "$ctx" -n m19-lab rollout status deployment/vote --timeout=300s >/dev/null
  kubectl --context "$ctx" -n m19-lab wait --for=condition=Ready pod/client --timeout=300s >/dev/null
done
ckne_log "done. Clusters ckne-m19-a and ckne-m19-b are ready (1 node each, Cilium $CILIUM_VERSION, Cluster Mesh off). Kubeconfig: labs/m19/kubeconfig, contexts kind-ckne-m19-a and kind-ckne-m19-b, namespace m19-lab."

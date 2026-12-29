#!/usr/bin/env bash
# multus.sh: adds Multus (thick plugin) to a base cluster, and the CNI plugins that the kind node image does not have.
#
# Usage:  bash labs/clusters/multus.sh <cluster-name> <kubeconfig-file>
# Example: bash labs/clusters/multus.sh ckne-m5 labs/m5/kubeconfig
#
# Why it exists: the kind node image carries only cilium-cni, host-local, loopback, portmap and ptp in /opt/cni/bin.
# A second network needs a plugin that makes the second interface (macvlan, bridge, ipvlan), so this script
# downloads the pinned CNI plugins release, checks its SHA-256, and copies four plugins into every node.
# Multus itself is the pinned release manifest with its image replaced by a tag-and-digest pin.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

NAME="${1:?usage: multus.sh <cluster-name> <kubeconfig-file>}"
KC="${2:?usage: multus.sh <cluster-name> <kubeconfig-file>}"
ckne_assert_name "$NAME"
case "$KC" in /*) ;; *) KC="$PWD/$KC" ;; esac
export KUBECONFIG="$KC"

# 1. The CNI plugins release for this machine's CPU, with its checksum checked.
case "$(docker info --format '{{.Architecture}}' 2>/dev/null)" in
  aarch64|arm64) ARCH=arm64; WANT="$CNI_PLUGINS_SHA256_ARM64" ;;
  x86_64|amd64)  ARCH=amd64; WANT="$CNI_PLUGINS_SHA256_AMD64" ;;
  *) ckne_die "unknown CPU architecture reported by Docker" ;;
esac
DL="$CKNE_STATE_DIR/cni-plugins"; mkdir -p "$DL"
TGZ="$DL/cni-plugins-linux-$ARCH-$CNI_PLUGINS_VERSION.tgz"
sum() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'; else shasum -a 256 "$1" | awk '{print $1}'; fi; }
if [ ! -f "$TGZ" ] || [ "$(sum "$TGZ")" != "$WANT" ]; then
  ckne_log "downloading the CNI plugins $CNI_PLUGINS_VERSION ($ARCH)"
  curl -fsSL -o "$TGZ" "https://github.com/containernetworking/plugins/releases/download/$CNI_PLUGINS_VERSION/cni-plugins-linux-$ARCH-$CNI_PLUGINS_VERSION.tgz" \
    || ckne_die "could not download the CNI plugins. Check your internet connection."
fi
[ "$(sum "$TGZ")" = "$WANT" ] || ckne_die "the CNI plugins download does not match the checksum in versions.env. Delete $TGZ and run again."
ckne_log "CNI plugins checksum matches"

# 2. Copy macvlan, bridge, ipvlan and static into /opt/cni/bin of every node of this cluster.
WORK="$(mktemp -d "${TMPDIR:-/tmp}/ckne-cni-XXXXXX")"
tar -xzf "$TGZ" -C "$WORK" ./macvlan ./bridge ./ipvlan ./static
for node in $(kind get nodes --name "$NAME"); do
  case "$node" in ckne-*) ;; *) ckne_die "refusing to touch node $node" ;; esac
  for p in macvlan bridge ipvlan static; do
    docker cp "$WORK/$p" "$node:/opt/cni/bin/$p" >/dev/null
  done
done
rm -rf "$WORK"
ckne_log "copied macvlan, bridge, ipvlan and static into /opt/cni/bin of every node"

# 3. Multus: the release manifest, with the image pinned by tag and digest.
ckne_log "installing Multus $MULTUS_VERSION (thick plugin)"
curl -fsSL "https://raw.githubusercontent.com/k8snetworkplumbingwg/multus-cni/$MULTUS_VERSION/deployments/multus-daemonset-thick.yml" \
  | sed "s#ghcr.io/k8snetworkplumbingwg/multus-cni:snapshot-thick#$MULTUS_THICK_IMAGE#" \
  | kubectl apply -f - >/dev/null
# On a slow disk the control plane restarts a few times while the image is pulled, so the first wait can run out: wait up to three times.
for _try in 1 2 3; do
  kubectl -n kube-system rollout status daemonset/kube-multus-ds --timeout=300s >/dev/null 2>&1 && break
  [ "$_try" = 3 ] && ckne_die "Multus did not become ready in 15 minutes. Check: kubectl -n kube-system get pods"
  ckne_log "Multus is not ready yet (try $_try of 3), waiting again"
done
kubectl wait --for=condition=Established crd/network-attachment-definitions.k8s.cni.cncf.io --timeout=60s >/dev/null
ckne_log "Multus $MULTUS_VERSION is ready on cluster $NAME"

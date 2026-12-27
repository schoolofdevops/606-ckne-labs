#!/usr/bin/env bash
# labs/m18/setup.sh: build the practice cluster for Week 5, Day 3 (routing to expose networks).
# Run it from the top folder of your labs clone:  bash labs/m18/setup.sh
# It creates a 2-node kind cluster named ckne-m18 (one control plane node, one worker) with Cilium (kube-proxy
# replacement, tunnel mode) and Hubble, then turns on the Cilium BGP control plane (Helm value bgpControlPlane.enabled=true)
# and restarts the agents and the operator. It then starts a router in a container, ckne-m18-frr (FRRouting), on the
# Docker network "kind" (the network is only joined, never created or changed), and the application of app.yaml in the
# namespace m18-lab: vote with two LoadBalancer Services that wait for an address.
# Kubeconfig: labs/m18/kubeconfig (your ~/.kube/config is never changed). Default namespace of the context: m18-lab.
# Safe to run again: it deletes the earlier ckne-m18 cluster and the container ckne-m18-frr first.
# Measured (2026-12-27, other clusters running): 323 to 536 s, 348 s in the cold replay; peak memory about 2.35 GiB (2 nodes and the router).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m18
KC="$HERE/kubeconfig"
ROUTER=ckne-m18-frr
# FRR 10.7.1 from quay.io (the Docker Hub frrouting/frr stops at 2022 and its latest is amd64 only). The digest is the multi-arch
# index (amd64 and arm64). The image is about 94 MB on disk.
FRR_IMAGE="quay.io/frrouting/frr:10.7.1@sha256:e995beaa50fdc9edb35eadcfefa29b7f062cc06f2b812613789b68fa541554d2"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1
ckne_assert_name "$ROUTER"
docker rm -f "$ROUTER" >/dev/null 2>&1 || true
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"

# The router config says "accept sessions from 172.18.0.0/16" and the address pool of Part 1 sits in 172.18.255.0/24.
# That is the usual range of the kind network. If yours differs, stop here and say why.
SUBNETS="$(docker network inspect kind -f '{{range .IPAM.Config}}{{.Subnet}} {{end}}')"
case " $SUBNETS" in
  *" 172.18.0.0/16 "*) ;;
  *) ckne_die "the Docker network kind does not use 172.18.0.0/16, and this lab needs it (see Troubleshooting on the lab page)." ;;
esac

ckne_log "turning on the Cilium BGP control plane (bgpControlPlane.enabled=true) and restarting Cilium"
helm upgrade cilium cilium --repo https://helm.cilium.io/ --version "$CILIUM_VERSION" \
  --namespace kube-system --reuse-values --set bgpControlPlane.enabled=true >/dev/null
kubectl -n kube-system rollout restart daemonset/cilium deployment/cilium-operator >/dev/null
kubectl -n kube-system rollout status daemonset/cilium --timeout=300s >/dev/null
kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s >/dev/null
for i in $(seq 1 60); do
  kubectl get crd ciliumbgpclusterconfigs.cilium.io >/dev/null 2>&1 && break
  sleep 2
done
kubectl get crd ciliumbgpclusterconfigs.cilium.io >/dev/null 2>&1 || ckne_die "the BGP resources did not appear after the restart."

ckne_log "starting the router $ROUTER (the first start pulls its image)"
docker pull -q "$FRR_IMAGE" >/dev/null
docker create --name "$ROUTER" --network kind --label ckne-lab=m18 \
  --cap-add NET_ADMIN --cap-add NET_RAW --cap-add SYS_ADMIN "$FRR_IMAGE" >/dev/null
docker cp "$HERE/frr/frr.conf" "$ROUTER:/etc/frr/frr.conf"
docker cp "$HERE/frr/daemons" "$ROUTER:/etc/frr/daemons"
docker cp "$HERE/frr/vtysh.conf" "$ROUTER:/etc/frr/vtysh.conf"
docker start "$ROUTER" >/dev/null
for i in $(seq 1 30); do
  docker exec "$ROUTER" vtysh -c 'show bgp summary' >/dev/null 2>&1 && break
  sleep 2
done
docker exec "$ROUTER" vtysh -c 'show bgp summary' >/dev/null 2>&1 || ckne_die "the router did not start. Run: docker logs $ROUTER"

kubectl create namespace m18-lab >/dev/null
kubectl config set-context --current --namespace=m18-lab >/dev/null
ckne_log "starting vote (the first start pulls the image)"
kubectl apply -f app.yaml >/dev/null
kubectl -n m18-lab rollout status deployment/vote --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes, BGP control plane on, router $ROUTER on the kind network). Kubeconfig: labs/m18/kubeconfig, context kind-$NAME, namespace m18-lab."

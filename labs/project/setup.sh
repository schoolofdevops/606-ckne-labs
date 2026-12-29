#!/usr/bin/env bash
# labs/project/setup.sh: build the practice cluster for the Week 8 project (expose, secure and observe the vote app).
# Run it from the top folder of your labs clone:  bash labs/project/setup.sh
# It creates a 2-node kind cluster named ckne-project (one control plane node, one worker) with Cilium (kube-proxy
# replacement), Hubble, Hubble and Cilium metrics (hubble-metrics.yaml, as on Week 6, Day 2), an address pool for Gateways,
# and cert-manager. It installs Istio with the ambient profile (the same install as Week 4, Days 3 and 4) but the project
# uses SIDECAR mode: Istio ambient does not work with Cilium bpf masquerading, which the egress gateway of Stage 4 needs
# (Istio platform prerequisites page, Cilium section). It installs Prometheus (the sample file of Istio).
# It makes a lab CA with OpenSSL and keeps its key pair as the Secret lab-ca in proj-app. It starts one plain container,
# ckne-project-ext, on the Docker network "kind": the outside server, which answers with the address it saw.
# Then it starts the application of app.yaml in proj-app (sidecars on) and proj-tools (no mesh).
# The egress gateway feature (Stage 4) is OFF at the start. Nothing of Stages 1 to 5 is built for you.
# Kubeconfig: labs/project/kubeconfig (your ~/.kube/config is never changed). Default namespace of the context: proj-app.
# Safe to run again: it deletes the earlier ckne-project cluster and the earlier ckne-project-ext container first.
# Measured on a host with 4 CPUs and a slow disk (cold, images pulled again): 1473 seconds (about 25 minutes). Peak memory of the
# two node containers and the outside container: 4.04 GiB (docker stats every 20 s). Docker needs about 6 GiB free for this lab.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-project
EXT=ckne-project-ext
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium hubble istioctl
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"
mkdir -p work
rm -f work/faults-applied

ckne_log "turning on Cilium agent metrics and the Hubble metrics of hubble-metrics.yaml, and restarting Cilium"
helm upgrade cilium cilium --repo https://helm.cilium.io/ --version "$CILIUM_VERSION" \
  --namespace kube-system --reuse-values --set prometheus.enabled=true -f hubble-metrics.yaml >/dev/null
kubectl -n kube-system rollout status daemonset/cilium --timeout=300s >/dev/null
kubectl -n kube-system rollout status deployment/cilium-operator --timeout=300s >/dev/null

ckne_log "installing Istio $ISTIO_VERSION (ambient profile install, used in sidecar mode)"
v=$(istioctl version --remote=false 2>/dev/null | sed -n 's/^client version: \([0-9.]*\).*/\1/p')
[ "$v" = "$ISTIO_VERSION" ] || echo "setup: note: istioctl is $v; the lab was written for $ISTIO_VERSION."
ckne_istio_install --set profile=ambient
kubectl -n istio-system rollout status daemonset/ztunnel --timeout=300s >/dev/null
kubectl -n istio-system rollout status daemonset/istio-cni-node --timeout=300s >/dev/null
kubectl -n istio-system rollout status deployment/istiod --timeout=300s >/dev/null

ckne_log "installing Prometheus (the sample file of Istio $ISTIO_VERSION)"
# Keep the output quiet, but let a "note:" line through (an image that is not pinned by digest).
addon_out=$(bash "$CL/addons.sh" "$NAME" "$KC" prometheus)
echo "$addon_out" | grep "note:" || true

ckne_log "adding the address pool for Gateways"
kubectl apply -f lb-pool.yaml >/dev/null

ckne_log "installing cert-manager $CERT_MANAGER_VERSION (the Gateway API support is switched on)"
helm upgrade --install cert-manager cert-manager --repo https://charts.jetstack.io --version "$CERT_MANAGER_VERSION" \
  --namespace cert-manager --create-namespace --set crds.enabled=true \
  --set config.apiVersion=controller.config.cert-manager.io/v1alpha1 --set config.kind=ControllerConfiguration \
  --set config.enableGatewayAPI=true --wait=legacy --timeout 5m >/dev/null
for d in cert-manager cert-manager-cainjector cert-manager-webhook; do
  kubectl -n cert-manager rollout status "deployment/$d" --timeout=300s >/dev/null
done

kubectl create namespace proj-app >/dev/null
kubectl label namespace proj-app istio-injection=enabled >/dev/null
kubectl create namespace proj-tools >/dev/null
kubectl config set-context --current --namespace=proj-app >/dev/null

ckne_log "making the lab CA with OpenSSL (in a throwaway pod)"
kubectl -n proj-tools apply -f maker.yaml >/dev/null
kubectl -n proj-tools wait --for=condition=Ready pod/maker --timeout=300s >/dev/null
WORK="$(mktemp -d "${TMPDIR:-/tmp}/ckne-project-XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
kubectl -n proj-tools exec maker -- sh -c '
  cd /tmp
  openssl req -x509 -newkey rsa:2048 -nodes -keyout ca.key -out ca.crt -days 3650 -subj "/CN=ckne lab CA" \
    -addext basicConstraints=critical,CA:TRUE -addext keyUsage=critical,keyCertSign,cRLSign 2>/dev/null
'
for f in ca.key ca.crt; do kubectl -n proj-tools exec maker -- cat "/tmp/$f" > "$WORK/$f"; done
kubectl -n proj-app create secret tls lab-ca --cert="$WORK/ca.crt" --key="$WORK/ca.key" >/dev/null
kubectl -n proj-tools create configmap lab-ca-cert --from-file=ca.crt="$WORK/ca.crt" >/dev/null
kubectl -n proj-tools delete pod maker --wait=false >/dev/null

ckne_assert_name "$EXT"
docker network inspect kind >/dev/null 2>&1 || ckne_die "the Docker network 'kind' does not exist. kind makes it when it creates a cluster."
docker rm -f "$EXT" >/dev/null 2>&1 || true
ckne_log "starting the outside server $EXT on the Docker network kind"
docker pull -q "nginx:alpine@sha256:25a0ee122bb000ec1286aa01f6dd34c8e01fb1a2c730e723398c513093cdc2c8" >/dev/null
docker create --name "$EXT" --network kind "nginx:alpine@sha256:25a0ee122bb000ec1286aa01f6dd34c8e01fb1a2c730e723398c513093cdc2c8" >/dev/null
docker cp "$HERE/ext.conf" "$EXT:/etc/nginx/conf.d/default.conf"
docker start "$EXT" >/dev/null
EXTIP=$(docker inspect "$EXT" --format '{{.NetworkSettings.Networks.kind.IPAddress}}')

ckne_log "starting the application (the first start pulls the images)"
sed "s/OUTSIDE-ADDRESS/$EXTIP/" app.yaml | kubectl apply -f - >/dev/null
kubectl -n proj-app rollout status deployment/vote --timeout=300s >/dev/null
kubectl -n proj-app rollout status deployment/redis --timeout=300s >/dev/null
kubectl -n proj-app wait --for=condition=Ready pod/probe-vote pod/other pod/plain --timeout=300s >/dev/null
kubectl -n proj-tools rollout status deployment/report --timeout=300s >/dev/null
kubectl -n proj-tools rollout status deployment/sync --timeout=300s >/dev/null
kubectl -n proj-tools wait --for=condition=Ready pod/client --timeout=300s >/dev/null

ckne_log "waiting until Prometheus has read the Hubble metrics (up to 3 minutes)"
ok=""
for i in $(seq 1 36); do
  if bash "$HERE/q.sh" 'count(hubble_flows_processed_total)' 2>/dev/null | grep -q '^[1-9]'; then ok=1; break; fi
  sleep 5
done
[ -n "$ok" ] || ckne_die "Prometheus did not show the Hubble metrics after 3 minutes. Run: bash labs/project/q.sh targets"
ckne_log "done. Cluster $NAME is ready (2 nodes; Cilium, Hubble, Istio sidecar mode, Prometheus, cert-manager; vote app in proj-app; test pods in proj-tools; outside server $EXT at $EXTIP). Kubeconfig: labs/project/kubeconfig, context kind-$NAME, namespace proj-app."

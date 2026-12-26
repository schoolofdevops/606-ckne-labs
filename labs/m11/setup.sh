#!/usr/bin/env bash
# labs/m11/setup.sh: build the practice cluster for Week 3, Day 3 (TLS for Gateway API).
# Run it from the top folder of your labs clone:  bash labs/m11/setup.sh
# It creates a 2-node kind cluster named ckne-m11 (one control plane node, one worker) with Cilium (kube-proxy
# replacement, Gateway API enabled), an address pool for Gateways, and cert-manager (Helm chart pinned in versions.env).
# It makes a lab CA with OpenSSL, keeps its key pair as the Secret lab-ca (namespaces m11-lab and m11-certs), and
# makes one expired certificate as the Secret shop-tls. In m11-lab it starts vote and a pod client that trusts the lab CA.
# It also writes pay-cert.yaml, a copy of pay-cert.orig.yaml, for Part 5.
# The namespace m11-lab is the default of the context kind-ckne-m11. Kubeconfig: labs/m11/kubeconfig (your ~/.kube/config is never changed).
# Safe to run again: it deletes the earlier ckne-m11 cluster first.
# Measured: see planning/lab-tests/m11.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m11
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"
ckne_log "adding the address pool for Gateways"
kubectl apply -f lb-pool.yaml >/dev/null
kubectl create namespace m11-lab >/dev/null
kubectl create namespace m11-certs >/dev/null
kubectl config set-context --current --namespace=m11-lab >/dev/null

ckne_log "installing cert-manager $CERT_MANAGER_VERSION (the Gateway API support is switched on)"
helm upgrade --install cert-manager cert-manager --repo https://charts.jetstack.io --version "$CERT_MANAGER_VERSION" \
  --namespace cert-manager --create-namespace --set crds.enabled=true \
  --set config.apiVersion=controller.config.cert-manager.io/v1alpha1 --set config.kind=ControllerConfiguration \
  --set config.enableGatewayAPI=true --wait=legacy --timeout 5m >/dev/null
# Helm 4 does not wait the way Helm 3 does, so wait for the three deployments yourself.
for d in cert-manager cert-manager-cainjector cert-manager-webhook; do
  kubectl -n cert-manager rollout status "deployment/$d" --timeout=300s >/dev/null
done

ckne_log "making the lab CA and one expired certificate with OpenSSL (in a throwaway pod)"
kubectl apply -f maker.yaml >/dev/null
kubectl wait --for=condition=Ready pod/maker --timeout=300s >/dev/null
WORK="$(mktemp -d "${TMPDIR:-/tmp}/ckne-m11-XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
kubectl exec maker -- sh -c '
  cd /tmp
  openssl req -x509 -newkey rsa:2048 -nodes -keyout ca.key -out ca.crt -days 3650 -subj "/CN=ckne lab CA" \
    -addext basicConstraints=critical,CA:TRUE -addext keyUsage=critical,keyCertSign,cRLSign 2>/dev/null
  printf "[ca]\ndefault_ca=x\n[x]\ndatabase=index.txt\nnew_certs_dir=.\nserial=serial\ndefault_md=sha256\npolicy=p\nunique_subject=no\n[p]\ncommonName=supplied\n[ext]\nsubjectAltName=DNS:shop.example.com\n" > ca.cnf
  : > index.txt; echo 01 > serial
  openssl req -new -newkey rsa:2048 -nodes -keyout old.key -out old.csr -subj "/CN=shop.example.com" 2>/dev/null
  openssl ca -batch -config ca.cnf -selfsign -keyfile old.key -in old.csr -out old.crt \
    -startdate 20250101000000Z -enddate 20250201000000Z -extensions ext -notext 2>/dev/null
'
for f in ca.key ca.crt old.key old.crt; do kubectl exec maker -- cat "/tmp/$f" > "$WORK/$f"; done
for ns in m11-lab m11-certs; do
  kubectl -n "$ns" create secret tls lab-ca --cert="$WORK/ca.crt" --key="$WORK/ca.key" >/dev/null
done
kubectl -n m11-lab create configmap lab-ca-cert --from-file=ca.crt="$WORK/ca.crt" >/dev/null
kubectl -n m11-lab create secret tls shop-tls --cert="$WORK/old.crt" --key="$WORK/old.key" >/dev/null
kubectl delete pod maker --wait=false >/dev/null

cp pay-cert.orig.yaml pay-cert.yaml
ckne_log "starting vote and the client pod (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl rollout status deployment/vote --timeout=300s >/dev/null
kubectl wait --for=condition=Ready pod/client --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes, cert-manager, vote and client in m11-lab, the lab CA and an expired certificate as Secrets). Kubeconfig: labs/m11/kubeconfig, context kind-$NAME, namespace m11-lab."

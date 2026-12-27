#!/usr/bin/env bash
# labs/m13/setup.sh: build the practice cluster for Week 4, Day 2 (L7 and DNS-name policies).
# Run it from the top folder of your labs clone:  bash labs/m13/setup.sh
# It creates a 2-node kind cluster named ckne-m13 (one control plane node, one worker) with Cilium (kube-proxy
# replacement) and Hubble, then starts the applications of app.yaml in two namespaces:
# m13-lab (vote, and the sender pods client, intruder and reporter) and m13-outside (the pod probe and the Service
# internal). It also starts two small web servers as Docker containers (ckne-m13-partner and ckne-m13-other, on the
# Docker network "kind", the same network as the nodes) and gives each a headless Service in m13-outside, so
# partner.m13-outside.svc.cluster.local answers with an address that is outside the cluster. A third name, reports,
# points at the partner container too; Part 5 uses it. The lab needs no internet.
# It also writes reporter-egress.yaml, a copy of reporter-egress.orig.yaml: the copy is the file you edit in Part 5.
# The namespace m13-lab is the default of the context kind-ckne-m13. Kubeconfig: labs/m13/kubeconfig (your ~/.kube/config is never changed).
# Safe to run again: it deletes the earlier ckne-m13 cluster first.
# Measured: DRAFT, not yet run. The live run records the setup time and peak memory in planning/lab-tests/m13.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"
NAME=ckne-m13
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1
bash "$CL/base.sh" "$NAME" "$KC" 2
export KUBECONFIG="$KC"
cd "$HERE"
for ns in m13-lab m13-outside; do kubectl create namespace "$ns" >/dev/null; done
kubectl config set-context --current --namespace=m13-lab >/dev/null
cp reporter-egress.orig.yaml reporter-egress.yaml
ckne_log "starting the two outside hosts (Docker containers on the kind network)"
IMG='nicolaka/netshoot:v0.15@sha256:47b907d662d139d1e2f22bfe14f4efca1e3f1feed283572f47c970c780c03b61'
for c in partner other; do
  docker rm -f "ckne-m13-$c" >/dev/null 2>&1 || true
  docker run -d --name "ckne-m13-$c" --network kind --entrypoint python3 "$IMG" -m http.server 80 >/dev/null
done
# three names: partner and other (one container each) and reports (a second name for the partner container, used in Part 5)
for pair in partner:partner other:other reports:partner; do
  h="${pair%%:*}"; c="${pair##*:}"
  ip="$(docker inspect -f '{{(index .NetworkSettings.Networks "kind").IPAddress}}' "ckne-m13-$c")"
  kubectl apply -f - >/dev/null <<YAML
apiVersion: v1
kind: Service
metadata:
  name: $h
  namespace: m13-outside
spec:
  clusterIP: None
  ports:
  - name: web
    port: 80
---
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: $h
  namespace: m13-outside
  labels:
    kubernetes.io/service-name: $h
addressType: IPv4
ports:
- name: web
  port: 80
  protocol: TCP
endpoints:
- addresses: ["$ip"]
YAML
done
ckne_log "starting vote and the sender pods (the first start pulls the images)"
kubectl apply -f app.yaml >/dev/null
kubectl -n m13-lab rollout status deployment/vote --timeout=300s >/dev/null
kubectl -n m13-outside rollout status deployment/internal --timeout=300s >/dev/null
kubectl -n m13-lab wait --for=condition=Ready pod --all --timeout=300s >/dev/null
kubectl -n m13-outside wait --for=condition=Ready pod --all --timeout=300s >/dev/null
ckne_log "done. Cluster $NAME is ready (2 nodes; vote, client, intruder and reporter in m13-lab; probe and internal in m13-outside; partner and other as Docker containers). Kubeconfig: labs/m13/kubeconfig, context kind-$NAME, namespace m13-lab."

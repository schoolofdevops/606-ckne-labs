#!/usr/bin/env bash
# labs/m13/task-prep.sh: prepare the closing timed task of Day 2 (namespace m13-task). Run from labs/m13 after the core parts.
# Removes the earlier task namespace, starts shop and web, adds the Services ext-ok and ext-other (they point at the Docker containers of setup.sh), writes task-policy.yaml (a copy of
# task-policy.orig.yaml) and applies it, so the task starts with the policy broken. About 20 seconds (not yet measured: planning/lab-tests/m13.md will hold it).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m13"
$K get namespace m13-lab >/dev/null 2>&1 || { echo "task-prep: no ckne-m13 cluster. Run bash labs/m13/setup.sh first." >&2; exit 1; }
cd "$HERE"
$K delete namespace m13-task --ignore-not-found --wait=true >/dev/null
$K create namespace m13-task >/dev/null
$K apply -f task-app.yaml >/dev/null
for pair in ext-ok:partner ext-other:other; do
  n="${pair%%:*}"; c="ckne-m13-${pair##*:}"
  ip="$(docker inspect -f '{{(index .NetworkSettings.Networks "kind").IPAddress}}' "$c" 2>/dev/null)" || ip=""
  [ -n "$ip" ] || { echo "task-prep: container $c is not running. Run bash labs/m13/setup.sh first." >&2; exit 1; }
  $K apply -f - >/dev/null <<YAML
apiVersion: v1
kind: Service
metadata:
  name: $n
  namespace: m13-task
spec:
  clusterIP: None
  ports:
  - name: web
    port: 80
---
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: $n
  namespace: m13-task
  labels:
    kubernetes.io/service-name: $n
addressType: IPv4
ports:
- name: web
  port: 80
  protocol: TCP
endpoints:
- addresses: ["$ip"]
YAML
done
cp task-policy.orig.yaml task-policy.yaml
$K apply -f task-policy.yaml >/dev/null
for d in shop; do $K -n m13-task rollout status deployment/$d --timeout=300s >/dev/null; done
$K -n m13-task wait --for=condition=Ready pod --all --timeout=300s >/dev/null
sleep 5
echo "task-prep: ready. Start your timer now."

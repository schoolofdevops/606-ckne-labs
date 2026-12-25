#!/usr/bin/env bash
# labs/m1/task-prep.sh: prepare the closing timed task of the m1 lab.
# Creates namespace m1-task with a client pod, Deployment api (2 replicas) and Service api.
# One request from the client to http://api does not work yet. Safe to run again: it starts from a clean namespace.
# Run from labs/m1 (cd labs/m1), after the setup script.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m1"
$K get nodes >/dev/null 2>&1 || { echo "task-prep: no ckne-m1 cluster. Go to the top folder (cd ../..), run bash labs/m1/setup.sh, then cd labs/m1" >&2; exit 1; }
$K delete namespace m1-task --ignore-not-found --wait=true >/dev/null
$K create namespace m1-task >/dev/null
$K -n m1-task apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: api
        image: schoolofdevops/vote:v1
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: api
spec:
  selector:
    app: api-v1
  ports:
  - port: 80
    targetPort: 80
---
apiVersion: v1
kind: Pod
metadata:
  name: client
  labels:
    app: client
spec:
  containers:
  - name: client
    image: curlimages/curl:8.11.1
    command: ["sleep", "infinity"]
YAML
$K -n m1-task rollout status deployment/api --timeout=180s >/dev/null
$K -n m1-task wait --for=condition=Ready pod/client --timeout=180s >/dev/null
echo "task-prep: ready. Start your timer now."

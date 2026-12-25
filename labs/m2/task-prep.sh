#!/usr/bin/env bash
# labs/m2/task-prep.sh: prepare the closing timed task of the m2 lab.
# Run from labs/m2 (cd labs/m2), after Part 5: the cluster must have a working Cilium on every node.
# It creates the namespace m2-task with a pod client, removes the Cilium CNI plugin program from one worker node, and then
# creates Deployment api (2 replicas) and Service api. Safe to run again: it starts from a clean namespace.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KC="$HERE/kubeconfig"
die() { echo "task-prep: $*" >&2; exit 1; }

ctx=$(kubectl --kubeconfig "$KC" config current-context 2>/dev/null || true)
case "$ctx" in kind-ckne-*) ;; *) die "no lab cluster found in labs/m2/kubeconfig. Go to the top folder (cd ../..), run bash labs/m2/setup.sh, then cd labs/m2" ;; esac
K="kubectl --kubeconfig $KC --context $ctx"
$K get nodes >/dev/null 2>&1 || die "the cluster $ctx does not answer. Is Docker running?"

# The agents must be healthy first: this task starts from a working Cilium.
want=$($K -n kube-system get daemonset cilium -o jsonpath='{.status.desiredNumberScheduled}' 2>/dev/null || true)
have=$($K -n kube-system get daemonset cilium -o jsonpath='{.status.numberReady}' 2>/dev/null || true)
{ [ -n "$want" ] && [ "$want" != "0" ] && [ "$want" = "${have:-0}" ]; } || die "Cilium is not ready on every node yet. Finish Part 5 first, then run this script again."

worker=$($K get nodes -l '!node-role.kubernetes.io/control-plane' -o name | head -n 1)
worker="${worker#node/}"
case "$worker" in ckne-*) ;; *) die "could not find a worker node named ckne-*" ;; esac

$K delete namespace m2-task --ignore-not-found --wait=true >/dev/null
$K create namespace m2-task >/dev/null
$K -n m2-task apply -f - >/dev/null <<'YAML'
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
$K -n m2-task wait --for=condition=Ready pod/client --timeout=240s >/dev/null

# The fault: the CNI plugin program is gone from one worker. The container name is the node name (kind).
# The agent writes the configuration file again by itself, so the program is the thing to remove. The node stays Ready.
docker exec "$worker" sh -c 'mkdir -p /root/saved; [ ! -e /opt/cni/bin/cilium-cni ] || mv /opt/cni/bin/cilium-cni /root/saved/cilium-cni'

$K -n m2-task apply -f - >/dev/null <<'YAML'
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
    app: api
  ports:
  - port: 80
    targetPort: 80
YAML
# Wait until the symptom shows, so the timer starts on a cluster that is already broken.
for _ in $(seq 1 36); do
  n=$($K -n m2-task get events --field-selector reason=FailedCreatePodSandBox --no-headers 2>/dev/null | wc -l | tr -d ' ')
  [ "${n:-0}" -gt 0 ] && break
  sleep 5
done
echo "task-prep: ready. Start your timer now."

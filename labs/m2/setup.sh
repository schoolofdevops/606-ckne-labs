#!/usr/bin/env bash
# labs/m2/setup.sh: build the practice cluster for Day 2.
# Run it from the top folder of your labs clone:  bash labs/m2/setup.sh
#
# It creates a 3-node kind cluster named ckne-m2 with NO network plugin (no CNI). The nodes are NotReady on purpose:
# you install Cilium yourself in the lab. It also creates the namespace m2-lab and makes it the default namespace of
# the context. Your kubeconfig file is labs/m2/kubeconfig. Your own ~/.kube/config is never changed.
# It also starts a background download of the Cilium images onto the nodes (log: labs/m2/work/prepull.log), so the
# install in Part 2 does not wait for them. It installs nothing. Set CKNE_PREPULL=no to skip it.
# Safe to run again: it deletes the earlier ckne-m2 cluster first. It takes about a minute.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CL="$HERE/../clusters"
. "$CL/lib.sh"

NAME=ckne-m2
KC="$HERE/kubeconfig"
CKNE_TARGET="$NAME"

# This lab was run with Helm v4.x only, so the pre-flight line names only that.
export CKNE_HELM_NOTE="(this lab was tested with Helm v4.x)"

# helm and cilium are needed later in the lab, so the pre-flight check looks for them now.
ckne_preflight helm cilium
export CKNE_SKIP_PREFLIGHT=1     # the checks above already ran
bash "$CL/bare.sh" "$NAME" "$KC" 3

export KUBECONFIG="$KC"
kubectl create namespace m2-lab >/dev/null
# Make m2-lab the default namespace of this context, so commands need no -n.
kubectl config set-context --current --namespace=m2-lab >/dev/null

# ---- Warm the Cilium images in the background (no tool beyond Docker is needed).
# The list is what `helm template` renders for chart 1.20.6 with the values of Part 2 and Part 4 (agent, Envoy,
# operator, Hubble Relay). It is only valid for that version, so any other version skips this step.
# crictl is inside every kind node; "crictl pull" fills the node's own image store, the same one the kubelet uses.
# If you reach Part 2 before it ends, the install simply uses what is there and pulls the rest itself.
PREPULL_IMAGES=(
  "quay.io/cilium/cilium:v1.20.6@sha256:1c74d06a0214bb81b427a4b1f975834664348aad8519b0a1b070b90a0db6fee7"
  "quay.io/cilium/cilium-envoy:v1.39.6-1797429936-be3ad306cce229ce1db92133f22896ce20ebaae8@sha256:1e8c95f83ea8b4837790e8277d0cacf585e8dfca29bcb0807967bc1a2c6e8411"
  "quay.io/cilium/operator-generic:v1.20.6@sha256:f921e4fa5085f5b9f4d58778e41abe523c67ddc06903968c28554506fb37ad6c"
  "quay.io/cilium/hubble-relay:v1.20.6@sha256:7fbe96cdbc3662a598a8dfb3e547f877822402a108b617d757041d0f1a0166b6"
)
if [ "${CKNE_PREPULL:-yes}" = "no" ] || [ "$CILIUM_VERSION" != "1.20.6" ]; then
  ckne_log "image warm-up skipped."
else
  WORK="$HERE/work"
  mkdir -p "$WORK"
  # Stop a warm-up from an earlier run of this script (only a pid this script recorded, and only if it still is this script).
  if [ -f "$WORK/prepull.pids" ]; then
    while read -r oldpid; do
      case "$(ps -p "$oldpid" -o command= 2>/dev/null)" in *"m2/setup.sh"*) kill "$oldpid" 2>/dev/null || true ;; esac
    done < "$WORK/prepull.pids"
  fi
  : > "$WORK/prepull.pids"; : > "$WORK/prepull.log"
  for node in $(kind get nodes --name "$NAME"); do
    case "$node" in ckne-m2-*) ;; *) continue ;; esac
    (
      for img in "${PREPULL_IMAGES[@]}"; do
        echo "$(date +%H:%M:%S) $node pull ${img%%@*}"
        docker exec "$node" crictl pull "$img" >/dev/null 2>&1 && echo "$(date +%H:%M:%S) $node done ${img%%@*}" \
          || echo "$(date +%H:%M:%S) $node FAILED ${img%%@*} (the install will pull it itself)"
      done
      echo "$(date +%H:%M:%S) $node finished"
    ) >> "$WORK/prepull.log" 2>&1 &
    echo "$!" >> "$WORK/prepull.pids"
  done
  ckne_log "downloading the Cilium images onto the nodes in the background (log: labs/m2/work/prepull.log). Nothing is installed."
fi

ckne_log "done. Cluster $NAME is ready, with no network plugin. Kubeconfig: labs/m2/kubeconfig, context kind-$NAME, namespace m2-lab."

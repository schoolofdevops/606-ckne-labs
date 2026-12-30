#!/usr/bin/env bash
# lib.sh: shared helpers for the practice-cluster scripts of this course.
# Other scripts load it with:  . "$(dirname "${BASH_SOURCE[0]}")/lib.sh"   (do not run it by hand)
#
# What it gives you:
#   ckne_preflight   check Docker, memory, inotify, disk, tool versions and other ckne clusters
#   ckne_create_cluster NAME KUBECONFIG NODES [cni|nocni]   create a kind cluster with its own kubeconfig file
#   ckne_delete_cluster NAME   delete one cluster, only if its name starts with "ckne"
#   ckne_delete_all            delete every cluster whose name starts with "ckne"
# Rules every script here follows:
#   - It only creates or deletes clusters and containers whose names start with "ckne".
#   - It writes a kubeconfig file of its own and never changes ~/.kube/config.
#   - It can be run again: it deletes its own earlier cluster of the same name first.

CKNE_CLUSTERS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$CKNE_CLUSTERS_DIR/versions.env"

# A folder for tool state that belongs to the labs only (Helm repositories and cache),
# so the labs never touch your own Helm settings.
CKNE_STATE_DIR="${CKNE_STATE_DIR:-$HOME/.cache/ckne-labs}"
mkdir -p "$CKNE_STATE_DIR/helm/config" "$CKNE_STATE_DIR/helm/cache" "$CKNE_STATE_DIR/helm/data"
export HELM_CONFIG_HOME="$CKNE_STATE_DIR/helm/config"
export HELM_CACHE_HOME="$CKNE_STATE_DIR/helm/cache"
export HELM_DATA_HOME="$CKNE_STATE_DIR/helm/data"

# Optional: a folder that holds your cilium, hubble and istioctl binaries, put first on PATH.
if [ -n "${CKNE_TOOLS_DIR:-}" ] && [ -d "$CKNE_TOOLS_DIR" ]; then
  PATH="$CKNE_TOOLS_DIR:$PATH"
fi

ckne_log() { echo "${CKNE_SAY:-setup}: $*"; }   # teardown scripts set CKNE_SAY=teardown
ckne_die() { echo "${CKNE_SAY:-setup}: STOP. $*" >&2; exit 1; }

# ckne_retry "<what, in plain words>" <command...>: runs the command up to 3 times, 20 seconds apart.
# For the first writes to a new cluster: on a slow disk the API server can answer "etcdserver: request timed out"
# once or twice right after the cluster is built. Use it only for a command that is safe to repeat.
# Added after runs on a slow disk (2026-12-29), where one such answer stopped the setup.
ckne_retry() {
  local what="$1" try; shift
  for try in 1 2 3; do
    "$@" && return 0
    [ "$try" = 3 ] && break
    ckne_log "$what did not go through (attempt $try of 3); trying again in ${CKNE_RETRY_SLEEP:-20} seconds"
    sleep "${CKNE_RETRY_SLEEP:-20}"
  done
  ckne_die "$what failed 3 times. The cluster API is too slow or Docker is short of memory. Run the setup again."
}

# ckne_istio_install <istioctl install arguments>: runs "istioctl install ... --skip-confirmation", up to 3 times.
# On a slow disk the API server can time out once right after the cluster is built; the install is safe to repeat.
# Added after learner walks on a slow disk (2026-12-29), where the single attempt stopped the setup twice.
ckne_istio_install() {
  local try
  for try in 1 2 3; do
    istioctl install "$@" --skip-confirmation >/dev/null 2>&1 && return 0
    [ "$try" = 3 ] && break
    ckne_log "the Istio install did not finish (attempt $try of 3); trying again in ${CKNE_ISTIO_RETRY_SLEEP:-20} seconds"
    sleep "${CKNE_ISTIO_RETRY_SLEEP:-20}"
  done
  ckne_die "the Istio install failed 3 times. The cluster API is too slow or Docker is short of memory. Run the setup again."
}

# A cluster or container name must start with "ckne". Anything else is never touched.
ckne_assert_name() {
  case "$1" in
    ckne|ckne-*) ;;
    *) ckne_die "refusing to work on '$1': lab clusters are named ckne-<something>" ;;
  esac
}

# Print the first number of a version string, for example "v4.2.1+gabc" -> 4
ckne_major() { echo "$1" | sed -E 's/^[^0-9]*([0-9]+).*/\1/'; }

# ckne_preflight [tools]   tools = a list of the CLI tools this lab needs besides docker, kind and kubectl
ckne_preflight() {
  local need_tools="${*:-helm cilium}" t v
  ckne_log "checking your machine (nothing is changed)"

  # Docker must be running.
  docker info >/dev/null 2>&1 || ckne_die "Docker is not running. Start Docker, wait until it is ready, then run this script again."

  # Docker memory. The labs are sized for 8 GB for Docker; 7.5 GiB or more passes.
  local mem_bytes mem_gib
  mem_bytes=$(docker info --format '{{.MemTotal}}' 2>/dev/null || echo 0)
  mem_gib=$(awk -v b="$mem_bytes" 'BEGIN{printf "%.1f", b/1073741824}')
  if [ "$mem_bytes" -lt 8053063680 ]; then
    ckne_die "Docker has only $mem_gib GiB of memory. Give Docker 8 GB (Docker settings, Resources), then run this script again."
  fi
  ckne_log "Docker memory: $mem_gib GiB"

  # Free disk. Cold image pulls need about 18 GiB.
  local free_gib
  free_gib=$(df -k / | awk 'NR==2{printf "%d", $4/1048576}')
  if [ "$free_gib" -lt 15 ]; then
    ckne_die "only $free_gib GiB of disk is free. Free at least 15 GiB (40 GiB is comfortable), then run this script again."
  fi
  [ "$free_gib" -lt 40 ] && echo "setup: note: $free_gib GiB of disk is free; 40 GiB is comfortable for the first run."

  # inotify: every kind node uses file watchers from one pool that Docker shares (read only check).
  local inotify
  inotify=$(docker run --rm --entrypoint cat "$KIND_NODE_IMAGE" /proc/sys/fs/inotify/max_user_instances 2>/dev/null || echo unknown)
  if [ "$inotify" = "unknown" ]; then
    echo "setup: note: could not read the inotify limit; if nodes fail to start with 'too many open files', see Troubleshooting."
  elif [ "$inotify" -lt 128 ]; then
    ckne_die "the inotify limit in Docker is $inotify (need 128 or more). Raise fs.inotify.max_user_instances in the Docker VM, then run this script again."
  else
    ckne_log "inotify limit: $inotify"
  fi

  # Other kind clusters share the same memory and the same inotify pool.
  local other
  other=$(kind get clusters 2>/dev/null | grep -v '^ckne' || true)
  if [ -n "$other" ]; then
    echo "setup: note: other kind clusters exist on this machine. If any of them is running it uses memory and inotify watchers; stop it if node start-up fails."
  fi

  # Tool versions against the pins in versions.env.
  v=$(kind version 2>/dev/null | sed -E 's/^kind v([0-9.]+).*/\1/')
  [ "$v" = "$KIND_VERSION" ] || echo "setup: note: kind is $v; the labs were written for $KIND_VERSION."
  v=$(kubectl version --client 2>/dev/null | sed -n 's/^Client Version: v\([0-9]*\.[0-9]*\).*/\1/p')
  [ "$v" = "$KUBERNETES_MINOR" ] || echo "setup: note: kubectl is $v; the labs were written for $KUBERNETES_MINOR."
  for t in $need_tools; do
    command -v "$t" >/dev/null 2>&1 || ckne_die "$t is not installed or not on PATH. See the Environment page, then run this script again."
    case "$t" in
      helm)
        v=$(helm version --short 2>/dev/null)
        ckne_log "helm: $v ${CKNE_HELM_NOTE:-(this lab was tested with Helm v4.x)}" ;;
      cilium)
        v=$(cilium version --client 2>/dev/null | sed -n 's/^cilium-cli: v\([0-9.]*\).*/\1/p')
        [ "$v" = "$CILIUM_CLI_VERSION" ] || echo "setup: note: cilium CLI is $v; the labs were written for $CILIUM_CLI_VERSION." ;;
      hubble)
        v=$(hubble version 2>/dev/null | sed -n 's/^hubble v\([0-9.]*\).*/\1/p')
        [ "$v" = "$HUBBLE_CLI_VERSION" ] || echo "setup: note: hubble CLI is $v; the labs were written for $HUBBLE_CLI_VERSION." ;;
      istioctl)
        v=$(istioctl version --remote=false 2>/dev/null | sed -n 's/^client version: \([0-9.]*\).*/\1/p')
        [ "$v" = "$ISTIO_VERSION" ] || echo "setup: note: istioctl is $v; the labs were written for $ISTIO_VERSION." ;;
    esac
  done

  # Only one lab cluster at a time: a second ckne cluster would use the same memory and watchers.
  local running
  # CKNE_TARGET may hold several names separated by spaces (a day with two clusters, such as m19).
  local keep
  keep="$(printf '%s\n' none ${CKNE_TARGET:-})"
  running=$(kind get clusters 2>/dev/null | grep '^ckne' | grep -v -x -F "$keep" || true)
  if [ -n "$running" ]; then
    ckne_die "another lab cluster exists: $(echo $running). Delete it first with: kind delete cluster --name <name>   (then run this script again)."
  fi
  ckne_log "checks passed"
}

# ckne_delete_cluster NAME: delete one lab cluster (name must start with ckne). No error if it does not exist.
ckne_delete_cluster() {
  ckne_assert_name "$1"
  if kind get clusters 2>/dev/null | grep -q -x "$1"; then
    ckne_log "deleting ${CKNE_DELETING:-the earlier cluster} $1"
    # --kubeconfig: kind removes the context from a file of ours, never from ~/.kube/config. A day with its own
    # kubeconfig file sets CKNE_KUBECONFIG to it; otherwise a throwaway file is used.
    local dkc="${CKNE_KUBECONFIG:-}" tmpkc=""
    if [ -z "$dkc" ]; then tmpkc="$(mktemp "${TMPDIR:-/tmp}/ckne-kc-XXXXXX")"; dkc="$tmpkc"; fi
    kind delete cluster --name "$1" --kubeconfig "$dkc" >/dev/null 2>&1 || { [ -n "$tmpkc" ] && rm -f "$tmpkc"; ckne_die "could not delete cluster $1"; }
    [ -n "$tmpkc" ] && rm -f "$tmpkc"
    return 0
  fi
}

# ckne_delete_all: delete every lab cluster (names starting with ckne). Other clusters are never touched.
ckne_delete_all() {
  local c
  for c in $(kind get clusters 2>/dev/null | grep '^ckne' || true); do
    ckne_delete_cluster "$c"
  done
}

# ckne_create_cluster NAME KUBECONFIG NODES [cni|nocni]
#   NODES: total nodes, 1 control plane plus workers. KUBECONFIG: the file kind writes (never ~/.kube/config).
#   The cluster has no CNI yet (Cilium is installed next) and no kube-proxy (Cilium replaces it),
#   unless CKNE_KUBE_PROXY=iptables is set. Pod range 10.10.0.0/16, Service range 10.11.0.0/16,
#   unless CKNE_POD_CIDR and CKNE_SERVICE_CIDR name others (the second cluster of a Cluster Mesh pair needs its own ranges).
ckne_create_cluster() {
  local name="$1" kc="$2" nodes="${3:-3}" i cfg proxy="${CKNE_KUBE_PROXY:-none}"
  ckne_assert_name "$name"
  case "$nodes" in ''|*[!0-9]*) ckne_die "NODES must be a number" ;; esac
  [ "$nodes" -ge 1 ] || ckne_die "NODES must be 1 or more"
  ckne_delete_cluster "$name"
  cfg="$(mktemp "${TMPDIR:-/tmp}/ckne-kind-XXXXXX")"
  {
    echo "kind: Cluster"
    echo "apiVersion: kind.x-k8s.io/v1alpha4"
    echo "name: $name"
    echo "networking:"
    echo "  disableDefaultCNI: true"
    echo "  kubeProxyMode: $proxy"
    echo "  podSubnet: ${CKNE_POD_CIDR:-10.10.0.0/16}"
    echo "  serviceSubnet: ${CKNE_SERVICE_CIDR:-10.11.0.0/16}"
    echo "nodes:"
    echo "  - role: control-plane"
    echo "    image: $KIND_NODE_IMAGE"
    i=1
    while [ "$i" -lt "$nodes" ]; do
      echo "  - role: worker"
      echo "    image: $KIND_NODE_IMAGE"
      i=$((i + 1))
    done
  } > "$cfg"
  ckne_log "creating cluster $name ($nodes nodes), this takes a minute or two"
  rm -f "$kc"
  kind create cluster --config "$cfg" --kubeconfig "$kc" >/dev/null 2>&1 || { rm -f "$cfg"; ckne_die "kind could not create $name. Run: kind create cluster --name $name --kubeconfig /tmp/x   to see the message, or see Troubleshooting."; }
  rm -f "$cfg"
  chmod 600 "$kc"
}

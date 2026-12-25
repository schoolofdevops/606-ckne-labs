# Practice clusters

Every lab builds its own kind cluster from a script in this folder. The scripts are plain Bash with comments. Read them
if you want to know what runs on your machine. They create only clusters whose names start with `ckne`, write their own
kubeconfig file, and never change your `~/.kube/config`.

Run all scripts from the top folder of your labs clone. Only one `ckne` cluster runs at a time: a script stops and tells
you if another one exists. Versions are written once, in `versions.env`.

| Script | What it builds | Memory (docker stats) | Days |
|---|---|---|---|
| `base.sh <name> <kubeconfig> [nodes]` | kind cluster (3 nodes by default), Gateway API CRDs, Cilium with kube-proxy replacement, Hubble relay and UI | 3 nodes: about 2.3 GiB idle, 2.8 GiB with the vote app. 2 nodes: part of the m1 figure below | m3 and later days that need a plain Cilium cluster |
| `mesh.sh <name> <kubeconfig> [addons]` | Adds Istio ambient mode and the add-ons you name (`prometheus`, `jaeger`, `kiali`) to a base cluster. Use a 2-node base | m1 cluster (2 nodes, Cilium, Hubble, Istio, Prometheus, vote app): 3.3 GiB after setup; 4.0 GiB with Jaeger and Kiali running | m1 (Prometheus), the mesh and observability days |
| `addons.sh <name> <kubeconfig> <addon>...` | Adds Istio sample add-ons to a cluster that has Istio | Prometheus about 0.3 GiB, Kiali about 0.1 GiB, Jaeger about 0.03 GiB | m1 optional section, the observability days |
| `bare.sh <name> <kubeconfig> [nodes]` | kind cluster (3 nodes by default) with no network plugin. Nodes stay `NotReady` until you install one | 3 nodes: 0.65 GiB (484 MiB control plane, 77 and 86 MiB workers) | m2 |
| `multus.sh <name> <kubeconfig>` | Adds Multus v4.3.2 (thick plugin) to a base cluster, and copies the CNI plugins `macvlan`, `bridge`, `ipvlan` and `static` (release v1.10.0, checksum checked) into every node, because the kind node image does not have them | 3 nodes with Cilium, Hubble and Multus: about 2.4 GiB after the Week 2, Day 1 lab (docker stats) | Week 2, Day 1 |
| `teardown.sh` | Deletes every cluster whose name starts with `ckne` | | any day |

`lib.sh` holds the shared parts: the pre-flight check (Docker running, Docker memory of 7.5 GiB or more, free disk, the
inotify limit read from inside Docker, tool versions, no other `ckne` cluster), the kind cluster helper, and the
name guard that refuses any cluster name that does not start with `ckne`.

Timing, on the lab machine with the kind node image already downloaded: `bare.sh` about 20 seconds. The m1 setup
(`base.sh` then `mesh.sh`) about 6 minutes, nearly all of it image pulls on the nodes. A first run on a new machine
also downloads the kind node image.

Tools: `kind`, `kubectl`, `helm` (tested with v4), `cilium`, and `istioctl` for the mesh scripts. The Environment page lists the
versions. If your `cilium` or `istioctl` is not on `PATH`, set `CKNE_TOOLS_DIR` to the folder that holds them.

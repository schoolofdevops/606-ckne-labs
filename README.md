# CKNE in 10 Weeks: lab files

Lab files for the course **Certified Kubernetes Network Engineer (CKNE) in 10 Weeks** by School of DevOps.

The lessons and the lab pages are on the course site: https://kubestronaut.schoolofdevops.com/ckne/

## How to use

1. Set up your machine as the Environment page of the course site says (Docker, kind, kubectl, helm, cilium, hubble, istioctl).
2. Clone this repository and stay in its top folder:

   ```bash
   git clone https://github.com/schoolofdevops/606-ckne-labs.git
   cd 606-ckne-labs
   ```

3. Open the lab page of the day and follow it. Each lab starts with its own setup script, for example
   `bash labs/m1/setup.sh`, and builds its own practice cluster with kind.

## What is here

| Folder | Day |
|---|---|
| `labs/clusters/` | Shared scripts that build the practice clusters. See its README |
| `labs/m1/` | Week 1, Day 1: The CKNE exam and the network lab |
| `labs/m2/` | Week 1, Day 2: Installing and repairing a CNI |
| `labs/m3/` | Week 1, Day 3: IPAM and pod CIDRs |
| `labs/m4/` | Week 1, Day 4: Pod connectivity and packet-level tools |
| `labs/m5/` | Week 2, Day 1: Multi-interface pods |
| `labs/m6/` | Week 2, Day 2: L4 Services and endpoint availability |
| `labs/m7/` | Week 2, Day 3: kube-proxy and its replacements |
| `labs/m8/` | Week 2, Day 4: Customising CoreDNS |
| `labs/m9/` | Week 3, Day 1: Troubleshooting Service traffic across layers |
| `labs/m10/` | Week 3, Day 2: Gateway API traffic management |
| `labs/m11/` | Week 3, Day 3: TLS for Gateway API |
| `labs/m12/` | Week 4, Day 1: Network policies |
| `labs/m13/` | Week 4, Day 2: L7 and DNS-name policies |
| `labs/m14/` | Week 4, Day 3: Mutual TLS between pods |
| `labs/m15/` | Week 4, Day 4: Authorization and workload identity |
| `labs/m16/` | Week 5, Day 1: Encryption in transit |
| `labs/m17/` | Week 5, Day 2: Egress gateways |
| `labs/m18/` | Week 5, Day 3: Routing to expose networks (L2 announcements and BGP) |
| `labs/m19/` | Week 5, Day 4: Cross-cluster Services (Cilium Cluster Mesh) |
| `labs/m20/` | Week 6, Day 1: Traffic for LLM inference (the Gateway API Inference Extension) |
| `labs/m21/` | Week 6, Day 2: Network health from metrics |
| `labs/m22/` | Week 6, Day 3: Flows and traffic logs |
| `labs/m23/` | Week 6, Day 4: Tracing network performance |
| `labs/project/` | Week 8: the project (expose, secure and observe an application end to end) |

More folders are added as the days of the course are published.

## Safe to run

The scripts create only kind clusters whose names start with `ckne`. They write their own kubeconfig file inside the
lab folder and never change your `~/.kube/config`. Only one `ckne` cluster runs at a time.

## Licence

See `LICENSE`. In short: share and adapt with credit, not for commercial use, under the same licence.

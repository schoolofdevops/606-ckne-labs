#!/usr/bin/env bash
# labs/m20/wait-route.sh: wait until the gateway has reported the status of the CURRENT version of a route.
# Run from labs/m20.   bash wait-route.sh [route-name] [namespace]   (defaults: llm, m20-lab)
# It waits for a fact, not for a fixed time: the status was written for the current generation of the route, and the
# route parent status says Accepted=True and ResolvedRefs=True (the status can lag a moment behind the apply).
# At most 60 seconds. Exit 0 when all of it holds, 1 when it does not after 60 seconds.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
R="${1:-llm}"; NS="${2:-m20-lab}"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m20 -n $NS"
for i in $(seq 1 30); do
  g=$($K get httproute "$R" -o jsonpath='{.metadata.generation}' 2>/dev/null)
  o=$($K get httproute "$R" -o jsonpath='{.status.parents[0].conditions[?(@.type=="ResolvedRefs")].observedGeneration}' 2>/dev/null)
  a=$($K get httproute "$R" -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)
  r=$($K get httproute "$R" -o jsonpath='{.status.parents[0].conditions[?(@.type=="ResolvedRefs")].status}' 2>/dev/null)
  [ -n "$o" ] && [ "$g" = "$o" ] && [ "$a" = "True" ] && [ "$r" = "True" ] && exit 0
  sleep 2
done
echo "wait-route: httproute $R is not Accepted=True and ResolvedRefs=True for its current version after 60 seconds" >&2
exit 1

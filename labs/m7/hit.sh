#!/usr/bin/env bash
# hit.sh: send requests to the vote Service and count which pod answered.
# Usage (from labs/m7, after export KUBECONFIG=$PWD/kubeconfig):  bash hit.sh <clusterip|nodeport> [count]
#   clusterip  the pod "client" calls http://vote (the ClusterIP of the Service)
#   nodeport   the container ckne-m7-external, which is outside the cluster, calls port 30080 on each node address
# The vote page prints "Processed by container ID <pod name>". This script prints one line that names the caller and the
# target, then how many answers each pod gave. A request with no answer within 3 seconds counts as "no answer".
mode="${1:?usage: bash hit.sh <clusterip|nodeport> [count]}"
count="${2:-6}"
loop='for i in $(seq 1 '"$count"'); do
  wget -q -T 3 -O - "URL" 2>/dev/null | grep -o "container ID [^ <]*" || echo "no answer"
done'
case "$mode" in
  clusterip)
    echo "from client to http://vote"
    kubectl exec client -- sh -c "${loop//URL/http://vote}" | sed 's/^container ID //' | sort | uniq -c ;;
  nodeport)
    for node in $(kubectl get nodes -o name | sed 's#^node/##'); do
      ip=$(kubectl get node "$node" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')
      echo "from outside to $node ($ip) port 30080"
      docker exec ckne-m7-external sh -c "${loop//URL/http://$ip:30080}" | sed 's/^container ID //' | sort | uniq -c
    done ;;
  *) echo "usage: bash hit.sh <clusterip|nodeport> [count]" >&2; exit 1 ;;
esac

#!/usr/bin/env bash
# hit.sh: send requests to a URL and count which pod answered.
# Usage (from labs/m6, after export KUBECONFIG=$PWD/kubeconfig):  bash hit.sh <from> <url> [count] [pause]
#   <from>   a pod name in m6-lab (client or client-b), or the word "outside": the container ckne-m6-external,
#            which is not part of the cluster and sits on the Docker network of the nodes
#   count    how many requests to send (default 6)
#   pause    seconds to wait between requests (default 0)
# Example:   bash hit.sh client http://vote 9
# The vote page prints "Processed by container ID <pod name>". This script prints one line that names the caller and the
# URL, then how many answers each pod gave.
# A request that gets no answer within 3 seconds is counted as "no answer".
from="${1:?usage: bash hit.sh <from> <url> [count] [pause]}"
url="${2:?usage: bash hit.sh <from> <url> [count] [pause]}"
count="${3:-6}"
pause="${4:-0}"
loop='for i in $(seq 1 '"$count"'); do
  wget -q -T 3 -O - "'"$url"'" 2>/dev/null | grep -o "container ID [^ <]*" || echo "no answer"
  sleep '"$pause"'
done'
echo "from $from to $url"
if [ "$from" = outside ]; then
  docker exec ckne-m6-external sh -c "$loop"
else
  kubectl exec "$from" -- sh -c "$loop"
fi | sed 's/^container ID //' | sort | uniq -c

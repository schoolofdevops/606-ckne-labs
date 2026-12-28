#!/usr/bin/env bash
# labs/m20/ask.sh: send chat requests from the client pod through a gateway and print one line per request.
# Run from labs/m20.   bash ask.sh <count> [model] [gateway-service] [namespace] [extra curl arguments...]
# Defaults: 6 requests, model fake-model, gateway service inference-gateway-istio, namespace m20-lab.
# Each line: HTTP status, seconds, the pod that served the request (if the picker reports it) and the model in the answer.
# The pod comes from the response header x-conformance-test-served-endpoint, which the light picker writes (value IP:port).
# Needs only bash and kubectl on your side; curl runs inside the client pod. Run on a cluster: the header is present and holds IP:port.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
N="${1:-6}"; M="${2:-fake-model}"; G="${3:-inference-gateway-istio}"; NS="${4:-m20-lab}"
shift $(( $# < 4 ? $# : 4 ))
for i in $(seq 1 "$N"); do
  kubectl --kubeconfig "$HERE/kubeconfig" --context kind-ckne-m20 -n m20-lab exec deploy/client -- env M="$M" H="$G.$NS" sh -c '
    out=$(curl -s -m 20 -D /tmp/h -o /tmp/b -w "%{http_code} %{time_total}s" -H "Content-Type: application/json" "$@" \
      -d "{\"model\":\"$M\",\"messages\":[{\"role\":\"user\",\"content\":\"hello\"}]}" "http://$H/v1/chat/completions")
    served=$(tr -d "\r" </tmp/h | sed -n "s/^x-conformance-test-served-endpoint: //p")
    model=$(sed -n "s/.*\"model\":\"\([^\"]*\)\".*/\1/p" /tmp/b | head -n 1)
    echo "$out served=${served:--} model=${model:--}"' sh "$@"
done

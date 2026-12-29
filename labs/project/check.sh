#!/usr/bin/env bash
# labs/project/check.sh: score the project. It prints one PASS or FAIL line per requirement. A FAIL line never names the cause.
#   bash labs/project/check.sh        Stages 1 to 5 (Stage 5 needs faults.sh first)
#   bash labs/project/check.sh 3      one stage
#   bash labs/project/check.sh 1-4    Stages 1 to 4 (faults.sh uses this)
# Run it from the top folder of the labs clone or from labs/project. A failing check tries 3 times, 3 seconds apart.
# Time: about 16 seconds when everything passes; about 2 minutes on the untouched cluster and 40 to 70 seconds per failing
# stage (each failing line tries 3 times). Stage 5 alone: about 1 second when it passes, about 1 minute with FAIL lines.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-project"
WANT="${1:-all}"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
want() { case "$WANT" in all) return 0 ;; 1-4) case "$1" in 1|2|3|4) return 0 ;; esac; return 1 ;; "$1") return 0 ;; *) return 1 ;; esac; }
# code NAMESPACE POD [-c container] -- curl arguments: prints the HTTP status ("000" when nothing answered)
code() { local ns="$1" pod="$2"; shift 2; $K -n "$ns" exec "$pod" -- curl -s -m 4 -o /dev/null -w '%{http_code}' "$@" 2>/dev/null; true; }
# ping NAMESPACE POD CONTAINER: sends PING to redis and succeeds only when +PONG comes back
ping_redis() { $K -n "$1" exec "$2" ${3:+-c "$3"} -- sh -c 'echo PING | nc -w 3 redis.proj-app.svc.cluster.local 6379' 2>/dev/null | grep -q PONG; }
gw_code() { code proj-tools client --cacert /etc/lab-ca/ca.crt --connect-to vote.example.com:443:cilium-gateway-vote-gw.proj-app.svc.cluster.local:443 "$@"; }
check() { # check "text" "command"
  if retry "$2"; then ok "$1"; else no "$1"; fi
}

if want 1; then
  check "Gateway vote-gw is Programmed" '[ "$($K -n proj-app get gateway vote-gw -o jsonpath="{.status.conditions[?(@.type==\"Programmed\")].status}")" = True ]'
  check "https://vote.example.com/ through the Gateway answers 200 and the client trusts the certificate" '[ "$(gw_code https://vote.example.com/)" = 200 ]'
  check "a cert-manager Certificate in proj-app is Ready" '$K -n proj-app get certificate -o jsonpath="{.items[*].status.conditions[?(@.type==\"Ready\")].status}" | grep -q True'
  check "http://vote.example.com/ (port 80) does not return the vote page" '[ "$($K -n proj-app get gateway vote-gw -o jsonpath="{.status.conditions[?(@.type==\"Programmed\")].status}")" = True ] && [ "$(code proj-tools client --connect-to vote.example.com:80:cilium-gateway-vote-gw.proj-app.svc.cluster.local:80 http://vote.example.com/)" != 200 ]'
fi

if want 2; then
  check "client cannot reach vote directly" '[ "$(code proj-tools client http://vote.proj-app.svc.cluster.local/)" != 200 ]'
  check "report reads the vote page (GET /) and gets 200" '[ "$(code proj-tools deploy/report http://vote.proj-app.svc.cluster.local/)" = 200 ]'
  check "report is refused when it sends DELETE (403)" '[ "$(code proj-tools deploy/report -X DELETE http://vote.proj-app.svc.cluster.local/)" = 403 ]'
  check "client cannot reach redis" '! ping_redis proj-tools client ""'
  check "Prometheus still reads the sidecar metrics of vote and redis" 'bash "$HERE/q.sh" "count(up{namespace=\"proj-app\",app=~\"vote|redis\"} == 1)" | awk "{ exit !(\$1 >= 2) }"'
fi

if want 3; then
  check "probe-vote (service account vote) reaches redis" 'ping_redis proj-app probe-vote probe'
  check "other (another service account, in the mesh) is refused by redis" '! ping_redis proj-app other probe'
  check "plain (no sidecar) is refused by redis" '! ping_redis proj-app plain ""'
  check "vote and redis pods are Running with their sidecars (2/2)" '[ "$($K -n proj-app get pods -l "app in (vote,redis)" --no-headers | grep -c " 2/2 ")" -ge 2 ]'
fi

if want 4; then
  EXTIP="$(docker inspect ckne-project-ext --format '{{.NetworkSettings.Networks.kind.IPAddress}}' 2>/dev/null)"
  WIP="$($K get node ckne-project-worker -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}' 2>/dev/null)"
  check "the outside server sees the address of node ckne-project-worker for calls from sync" '[ -n "$WIP" ] && [ "$($K -n proj-tools exec deploy/sync -- curl -s -m 3 http://$EXTIP/ | tr -d "[:space:]")" = "$WIP" ]'
  check "every egress gateway policy sends only /32 destinations (nothing like 0.0.0.0/0)" 'd="$($K get ciliumegressgatewaypolicy -o jsonpath="{.items[*].spec.destinationCIDRs[*]}")"; [ -n "$d" ] && ! echo "$d" | tr " " "\n" | grep -v "/32$" | grep -q .'
fi

if want 5; then
  if [ ! -f "$HERE/work/faults-applied" ]; then
    no "Stage 5 has not started: run bash labs/project/faults.sh after Stages 1 to 4 pass"
  else
    EXTIP="$(docker inspect ckne-project-ext --format '{{.NetworkSettings.Networks.kind.IPAddress}}' 2>/dev/null)"
    check "sync reaches the outside server" '[ -n "$($K -n proj-tools exec deploy/sync -- curl -s -m 3 http://$EXTIP/ | tr -d "[:space:]")" ]'
    check "the name redis.proj-app.svc.cluster.local resolves to a Service address" '$K -n proj-app exec probe-vote -c probe -- dig +short redis.proj-app.svc.cluster.local | grep -q "^10\.11\."'
    check "eight requests through the Gateway all answer 200, each in under 1 second" 'n=0; for i in 1 2 3 4 5 6 7 8; do r="$($K -n proj-tools exec client -- curl -s -m 5 -o /dev/null -w "%{http_code} %{time_total}" --cacert /etc/lab-ca/ca.crt --connect-to vote.example.com:443:cilium-gateway-vote-gw.proj-app.svc.cluster.local:443 https://vote.example.com/)"; echo "$r" | awk "{ exit !(\$1 == 200 && \$2 < 1.0) }" && n=$((n+1)); done; [ "$n" = 8 ]'
  fi
fi

if [ "$WANT" = all ] && [ ! -f "$HERE/work/faults-applied" ]; then
  echo "Stage 5 has not been run. After Stages 1 to 4 pass, run bash labs/project/faults.sh."
  exit 1
fi
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"

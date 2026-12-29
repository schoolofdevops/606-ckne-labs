#!/usr/bin/env bash
# labs/m23/t.sh: send requests, and read traces from Jaeger as plain lines. Run from labs/m23.
#   bash t.sh send 20 [productpage|relay]     send 20 requests from the client pod (default target: productpage)
#   bash t.sh services                        the service names Jaeger knows
#   bash t.sh traces [service]                one line per recent trace: id, number of spans, longest span in ms, first operation
#   bash t.sh last [service]                  the spans of the newest trace, in start order, as a table
#   bash t.sh trace <trace-id>                the spans of one trace
#   bash t.sh count [service]                 how many traces Jaeger holds for the service (last hour, at most 1000)
# send waits 5 seconds at the end, so that the waypoint has time to hand its spans to Jaeger.
# How it works: kubectl sends the question to the Jaeger Service "tracing" through the API server of the cluster (the
# path /api/v1/namespaces/istio-system/services/tracing:80/proxy/jaeger/...). Jaeger answers in JSON; sed and awk
# turn the JSON into lines. No jq, no python, no port-forward. Needs only the lab kubeconfig file (labs/m23/kubeconfig).
# The Jaeger HTTP API is the one the Jaeger web page uses. Its maintainers call it internal and subject to change.
# The command "render" reads Jaeger JSON on standard input and prints the table: the author tests the parser with it.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m23"
BASE="/api/v1/namespaces/istio-system/services/tracing:80/proxy/jaeger/api"
usage() { echo "usage: bash t.sh send N [productpage|relay] | services | traces [service] | last [service] | trace <id> | count [service]" >&2; exit 2; }
[ "$#" -ge 1 ] || usage

get() { $K get --raw "$BASE/$1" 2>&1 || { echo "t: Jaeger did not answer. Is the cluster up? Run: kubectl -n istio-system get pods" >&2; return 1; }; }

names() { get services | tr -d '\n' | sed -e 's/.*"data":\[\([^]]*\)\].*/\1/' -e 's/"//g' | tr ',' '\n' | awk 1; }

# The default service: productpage if Jaeger knows it, else the first name that is not Jaeger itself.
pick() {
  local n; n="$(names)"
  if [ -n "${1:-}" ]; then echo "$n" | grep -m1 "^$1\(\.\|\$\)" || echo "$1"; return; fi
  echo "$n" | grep -m1 '^productpage' || echo "$n" | grep -v -m1 '^jaeger'
}

# Turn Jaeger JSON (stdin) into lines. mode "table": the spans of the first trace. mode "list": one line per trace.
render() {
  tr -d '\n' | sed -e 's/{"traceID":"\([0-9a-f]*\)","spans":\[/\
#TRACE \1 /g' -e 's/{"traceID":"[0-9a-f]*","spanID":"/@@S@@/g' | awk -v mode="$1" '
  function ms(us) { return sprintf("%.1f", us / 1000) }
  function field(s, re, skip, dflt,   t) { if (match(s, re)) return substr(s, RSTART + skip, RLENGTH - skip); return dflt }
  /^#TRACE/ {
    nt++
    tid[nt] = $2
    np = split($0, part, "@@S@@")
    ns[nt] = np - 1
    # service names: "pN":{"serviceName":"X"
    rest = part[np]
    delete svc
    while (match(rest, /"p[0-9]+":\{"serviceName":"[^"]*"/)) {
      e = substr(rest, RSTART, RLENGTH)
      pid = substr(e, 2, index(e, "\":") - 2)
      nm = e; sub(/.*"serviceName":"/, "", nm); sub(/"$/, "", nm)
      svc[pid] = nm
      rest = substr(rest, RSTART + RLENGTH)
    }
    for (i = 2; i <= np; i++) {
      p = part[i]
      k = nt SUBSEP (i - 1)
      sid[k] = substr(p, 1, index(p, "\"") - 1)
      op[k] = field(p, "\"operationName\":\"[^\"]*\"", 17, "?"); sub(/"$/, "", op[k])
      refs = field(p, "\"references\":\\[[^]]*\\]", 0, "")
      par[k] = field(refs, "\"spanID\":\"[0-9a-f]+\"", 10, ""); sub(/"$/, "", par[k])
      st[k] = field(p, "\"startTime\":[0-9]+", 12, 0) + 0
      du[k] = field(p, "\"duration\":[0-9]+", 11, 0) + 0
      pr = field(p, "\"processID\":\"p[0-9]+\"", 13, ""); sub(/"$/, "", pr)
      sv[k] = (pr in svc) ? svc[pr] : pr
    }
  }
  END {
    if (nt == 0) { print "(no traces)"; exit }
    if (mode == "list") {
      printf "%-10s %5s %12s  %s\n", "TRACE", "SPANS", "LONGEST_MS", "FIRST_OPERATION"
      for (t = 1; t <= nt; t++) {
        best = 0; first = ""; fst = 0
        for (i = 1; i <= ns[t]; i++) { k = t SUBSEP i; if (du[k] > best) best = du[k]; if (first == "" || st[k] < fst) { first = op[k]; fst = st[k] } }
        printf "%-10s %5d %12s  %s\n", substr(tid[t], 1, 8), ns[t], ms(best), first
      }
      exit
    }
    t = 1; n = ns[t]
    for (i = 1; i <= n; i++) idx[i] = i
    for (i = 2; i <= n; i++) { v = idx[i]; j = i - 1; while (j >= 1 && st[t SUBSEP idx[j]] > st[t SUBSEP v]) { idx[j + 1] = idx[j]; j-- } idx[j + 1] = v }
    t0 = st[t SUBSEP idx[1]]
    for (r = 1; r <= n; r++) pos[sid[t SUBSEP idx[r]]] = r
    for (r = 1; r <= n; r++) { k = t SUBSEP idx[r]; if (par[k] in pos) kids[pos[par[k]]] += du[k] }
    printf "trace %s, %d spans\n", tid[t], n
    printf "%2s %6s %9s %8s %8s  %-28s %s\n", "#", "PARENT", "START_MS", "DUR_MS", "SELF_MS", "SERVICE", "OPERATION"
    for (r = 1; r <= n; r++) {
      k = t SUBSEP idx[r]
      self = du[k] - kids[r]; if (self < 0) self = 0
      pp = (par[k] in pos) ? pos[par[k]] : "-"
      printf "%2d %6s %9s %8s %8s  %-28s %s\n", r, pp, ms(st[k] - t0), ms(du[k]), ms(self), substr(sv[k], 1, 28), op[k]
    }
  }'
}

case "$1" in
  render) render "${2:-table}" ;;
  send)
    n="${2:-1}"; target="${3:-productpage}"
    case "$target" in
      productpage) url="http://productpage:9080/productpage" ;;
      relay) url="http://relay:8080/" ;;
      *) usage ;;
    esac
    $K -n m23-lab exec deploy/client -- sh -c "i=0; while [ \$i -lt $n ]; do curl -s -o /dev/null --max-time 20 $url; i=\$((i+1)); done" \
      && { sleep 5; echo "send: $n requests to $target done"; } ;;
  services) names ;;
  traces) s="$(pick "${2:-}")"; [ -n "$s" ] || { echo "t: Jaeger knows no service yet. Send requests first." >&2; exit 1; }
    get "traces?service=$s&limit=10&lookback=1h" | render list ;;
  last) s="$(pick "${2:-}")"; [ -n "$s" ] || { echo "t: Jaeger knows no service yet. Send requests first." >&2; exit 1; }
    get "traces?service=$s&limit=1&lookback=1h" | render table ;;
  trace) [ -n "${2:-}" ] || usage; get "traces/$2" | render table ;;
  count) s="$(pick "${2:-}")"; [ -n "$s" ] || { echo "t: Jaeger knows no service yet. Send requests first." >&2; exit 1; }
    get "traces?service=$s&limit=1000&lookback=1h" | tr -d '\n' | sed 's/{"traceID":"[0-9a-f]*","spans":\[/\
#T/g' | grep -c '^#T' ;;
  *) usage ;;
esac

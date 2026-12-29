#!/usr/bin/env bash
# labs/project/q.sh: run one Prometheus query and print the answer as plain lines. Run from labs/project.
#   bash q.sh 'sum by (rcode) (rate(coredns_dns_responses_total[2m]))'     one line per series: value, then its labels
#   bash q.sh targets                                                       how many scrape targets are up, by job
# How it works: kubectl sends the question to the Prometheus Service through the API server of the cluster (the path
# /api/v1/namespaces/istio-system/services/prometheus:9090/proxy/...). Prometheus answers in JSON; sed and awk turn
# the JSON into lines. No jq, no python, no port-forward. Needs only the lab kubeconfig file (labs/project/kubeconfig).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-project"
BASE="/api/v1/namespaces/istio-system/services/prometheus:9090/proxy"
[ "$#" -eq 1 ] || { echo "usage: bash q.sh '<query>'   or   bash q.sh targets" >&2; exit 2; }

# Make a query safe to put in a URL: replace the characters that a URL does not allow by their %XX codes.
enc() {
  printf '%s' "$1" | sed -e 's/%/%25/g' -e 's/ /%20/g' -e 's/"/%22/g' -e 's/{/%7B/g' -e 's/}/%7D/g' \
    -e 's/\[/%5B/g' -e 's/\]/%5D/g' -e 's/|/%7C/g' -e 's/+/%2B/g' -e 's/=/%3D/g' -e 's/!/%21/g' \
    -e 's/</%3C/g' -e 's/>/%3E/g' -e 's/,/%2C/g' -e 's/\^/%5E/g' -e 's/\\/%5C/g' -e 's#/#%2F#g' \
    -e 's/&/%26/g' -e 's/#/%23/g'
}

if [ "$1" = "targets" ]; then
  out="$($K get --raw "$BASE/api/v1/targets?state=active" 2>&1)" || { echo "q: Prometheus did not answer. Is the cluster up? ($out)" >&2; exit 1; }
  echo "$out" | sed 's/{"discoveredLabels":/\
/g' | awk '
    NR > 1 {
      job = "?"; h = "?"
      t = substr($0, index($0, "\"labels\":{"))
      if (match(t, /"job":"[^"]*"/)) job = substr(t, RSTART + 7, RLENGTH - 8)
      if (match($0, /"health":"[a-z]*"/)) h = substr($0, RSTART + 10, RLENGTH - 11)
      c[job " " h]++
    }
    END { if (NR <= 1) print "(no targets)"; else for (k in c) printf "%-34s %s\n", k, c[k] }' | sort
  exit 0
fi

out="$($K get --raw "$BASE/api/v1/query?query=$(enc "$1")" 2>&1)" || { echo "q: Prometheus did not answer. Is the cluster up? ($out)" >&2; exit 1; }
case "$out" in
  *'"status":"success"'*) ;;
  *) echo "q: Prometheus did not accept the query:" >&2; echo "$out" | sed -n 's/.*"error":"\([^"]*\)".*/\1/p' >&2; exit 1 ;;
esac
echo "$out" | sed 's/{"metric":/\
/g' | awk '
  NR > 1 {
    i = index($0, "},\"value\":[")
    lab = substr($0, 2, i - 2)
    rest = substr($0, i + 11)
    n = split(rest, p, "\"")
    gsub(/","/, " ", lab); gsub(/":"/, "=", lab); gsub(/"/, "", lab)
    printf "%-10.4g %s\n", p[2] + 0, lab
    found = 1
  }
  END { if (!found) print "(no series)" }'

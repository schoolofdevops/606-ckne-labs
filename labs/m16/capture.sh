#!/usr/bin/env bash
# labs/m16/capture.sh [INTERFACE] [FILTER]: send 3 requests that carry a marker, capture on the worker node, count.
# Supplied: you do not edit it. Run from labs/m16. Defaults: interface eth0, filter 'udp port 8472 or udp port 51871'.
# It never reads a key: it only counts lines of a packet capture. About 9 seconds (measured 8.4 s).
# Environment overrides (used by the closing task): CAP_NS, CAP_POD, CAP_URL, CAP_MARKER.
IFACE="${1:-eth0}"
FILTER="${2:-udp port 8472 or udp port 51871}"
NS="${CAP_NS:-m16-lab}"; POD="${CAP_POD:-client}"; URL="${CAP_URL:-http://vote/}"; MARKER="${CAP_MARKER:-ckne-secret-4242}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m16"
$K -n m16-lab exec tap -- rm -f /tmp/cap.txt /tmp/cap.err
# The capture runs on the worker node, in the pod tap, and stops by itself after 8 seconds.
$K -n m16-lab exec tap -- sh -c "timeout 8 tcpdump -n -l -A -i $IFACE $FILTER > /tmp/cap.txt 2>/tmp/cap.err; true" &
# Wait for a real fact: tcpdump says "listening" on its error output when it is ready.
for i in $(seq 1 20); do
  $K -n m16-lab exec tap -- grep -q listening /tmp/cap.err 2>/dev/null && break
  sleep 0.5
done
for i in 1 2 3; do
  $K -n "$NS" exec "$POD" -- curl -s -m 3 -o /dev/null -H "X-Card: $MARKER" "$URL" >/dev/null 2>&1 || true
done
wait
echo "interface: $IFACE"
echo "filter: $FILTER"
echo "packets captured: $($K -n m16-lab exec tap -- sh -c "grep -a -c ' IP ' /tmp/cap.txt" 2>/dev/null || true)"
echo "marker lines: $($K -n m16-lab exec tap -- sh -c "grep -a -c '$MARKER' /tmp/cap.txt" 2>/dev/null || true)"
echo "sample: $($K -n m16-lab exec tap -- sh -c "grep -a -m 1 '$MARKER' /tmp/cap.txt || echo '(no marker line)'" 2>/dev/null)"

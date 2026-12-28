#!/usr/bin/env bash
# labs/m19/check-task.sh: score the closing timed task of Day 4. Run it after you stop the timer. Run from labs/m19.
# About 10 seconds when it passes, about 25 seconds with FAIL lines (measured).
# Cluster a answers with the word Emacs (vote v1), cluster b with the word Tabs (vote v2).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
K() { kubectl --kubeconfig "$HERE/kubeconfig" --context "kind-ckne-m19-$1" "${@:2}"; }
# answers FROM_CLUSTER WORD: 20 requests from the client of that cluster; succeeds when the word appears at least once.
answers() { K "$1" -n m19-task exec client -- sh -c 'for i in $(seq 20); do curl -s -m 3 http://ledger/ | grep -o -e Emacs -e Tabs | head -1; done' 2>/dev/null | grep -q "$2"; }
retry "K a -n m19-task get svc ledger" && retry "K b -n m19-task get svc ledger" && ok "the Service ledger exists in both clusters" || no "the Service ledger exists in both clusters"
retry "answers a Emacs" && ok "requests from cluster a are answered by pods of cluster a" || no "requests from cluster a are answered by pods of cluster a"
retry "answers a Tabs" && ok "requests from cluster a are answered by pods of cluster b" || no "requests from cluster a are answered by pods of cluster b"
retry "answers b Emacs" && ok "requests from cluster b are answered by pods of cluster a" || no "requests from cluster b are answered by pods of cluster a"
retry "answers b Tabs" && ok "requests from cluster b are answered by pods of cluster b" || no "requests from cluster b are answered by pods of cluster b"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"

#!/usr/bin/env bash
# labs/m11/check-task.sh: score the closing timed task of Day 3. Run it after you stop the timer. Run from labs/m11.
# A failing check retries (3 tries, 3 seconds apart), so a run with failures takes about 1 minute.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="kubectl --kubeconfig $HERE/kubeconfig --context kind-ckne-m11 -n m11-task"
fail=0
ok() { echo "PASS  $1"; }
no() { echo "FAIL  $1"; fail=1; }
retry() { local i; for i in 1 2 3; do eval "$1" >/dev/null 2>&1 && return 0; sleep 3; done; return 1; }
served() { $K exec probe -- sh -c 'echo | openssl s_client -connect cilium-gateway-checkout:443 -servername checkout.example.com -CAfile /etc/lab-ca/ca.crt -verify_return_error 2>&1'; }
retry '[ "$($K get gateway checkout -o jsonpath="{.status.conditions[?(@.type==\"Programmed\")].status}")" = True ]' && ok "Gateway checkout is Programmed" || no "Gateway checkout is Programmed"
retry '[ "$($K get gateway checkout -o jsonpath="{.status.listeners[0].conditions[?(@.type==\"ResolvedRefs\")].status}")" = True ]' && ok "the https listener has ResolvedRefs True" || no "the https listener has ResolvedRefs True"
retry '[ "$($K get certificate checkout-cert -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = True ]' && ok "Certificate checkout-cert is Ready" || no "Certificate checkout-cert is Ready"
retry 'served | grep -q "Verify return code: 0"' && ok "the served certificate is trusted (issued by the lab CA)" || no "the served certificate is trusted (issued by the lab CA)"
retry 'served | grep -q "Verify return code: 0" && $K exec probe -- sh -c "echo | openssl s_client -connect cilium-gateway-checkout:443 -servername checkout.example.com 2>/dev/null | openssl x509 -noout -ext subjectAltName" | grep -q checkout.example.com' && ok "the served certificate names checkout.example.com" || no "the served certificate names checkout.example.com"
retry '[ "$($K exec probe -- curl -s -m 5 -o /dev/null -w "%{http_code}" --cacert /etc/lab-ca/ca.crt --connect-to checkout.example.com:443:cilium-gateway-checkout:443 https://checkout.example.com/)" = 200 ]' && ok "https://checkout.example.com/ answers 200 with the lab CA as the only trust" || no "https://checkout.example.com/ answers 200 with the lab CA as the only trust"
[ "$fail" = 0 ] && echo "All requirements met." || echo "Some requirements are not met. Read the FAIL lines, fix, run this script again."
exit "$fail"

#!/usr/bin/env bash
# Short test of a running application. Usage: bash scripts/ci/smoke-test.sh https://example.com
set -uo pipefail

url="${1%/}"
failures=0

check() {
  local name="$1"; shift
  if "$@"; then echo "PASS  $name"; else echo "FAIL  $name"; failures=$((failures + 1)); fi
}
status() { curl --silent --max-time 15 --output /dev/null --write-out '%{http_code}' "$@"; }
is() { local want="$1"; shift; [ "$(status "$@")" = "$want" ]; }
header() { curl --silent --max-time 15 --head "$url/" | tr -d '\r' | grep -qi "^$1:.*$2"; }

# A new CloudFront address can take a few minutes to work everywhere.
for _ in $(seq 1 30); do
  [ "$(status "$url/api/openapi.json")" = 200 ] && break
  sleep 10
done

check 'the website opens' is 200 "$url/"
check 'a page address opens directly' is 200 "$url/projects"
check 'the API answers' is 200 "$url/api/openapi.json"
check 'private data needs a sign-in' is 401 "$url/api/projects"
check 'an unknown API address gives 404' is 404 "$url/api/does-not-exist"
check 'the content security policy is sent' header content-security-policy "default-src 'self'"
if [[ "$url" == https://* ]]; then
  check 'browsers must use HTTPS' header strict-transport-security max-age
  check 'HTTP changes to HTTPS' is 301 "http://${url#https://}/"
fi

if [ "$failures" -eq 0 ]; then echo 'RESULT: PASSED'; else echo "RESULT: FAILED ($failures)"; exit 1; fi

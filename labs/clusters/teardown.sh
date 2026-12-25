#!/usr/bin/env bash
# teardown.sh: delete every lab cluster (names starting with ckne). Other clusters are never touched.
# Usage: bash labs/clusters/teardown.sh
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
docker info >/dev/null 2>&1 || ckne_die "Docker is not running."
ckne_delete_all
echo "setup: no lab clusters left: $(kind get clusters 2>/dev/null | grep -c '^ckne' || true) found"

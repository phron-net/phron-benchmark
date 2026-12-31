#!/usr/bin/env bash
# run-phron.sh <suite>: run ComputeSDK's sandbox benchmarks against Phron, one after another, locally (--no-ingest).
#
#   PHRON_API_KEY=<your Phron API key> scripts/run-phron.sh sandbox   # the list in this file
#
# Needs: Node 22+ and pnpm (see PHRON.md, "Setup"). The key is read from the environment only; this script never
# writes it anywhere. Results land in results/<benchmark>/<date>.json (the same layout ComputeSDK writes),
# and one log per benchmark lands in logs/ (gitignored: logs can name sandbox ids).
set -uo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
cd "$here" || exit 1

: "${PHRON_API_KEY:?set PHRON_API_KEY to a Phron API key (see PHRON.md)}"
export E2B_DOMAIN=phronsandbox.com   # the E2B driver reads this; the patch passes it explicitly too

mkdir -p logs
stamp() { date -u +%Y%m%dT%H%M%SZ; }

# One benchmark: its file under benchmarks/, its arguments, and a template override when the suite needs one.
run_one() {
  local file=$1; shift
  local name; name=$(basename "$file" .bench.ts)
  local log="logs/${name}-$(stamp).log"
  echo "== ${name} start $(date -u +%FT%TZ) template=${PHRON_TEMPLATE:-default}"
  timeout "${T:-3600}" nice -n 19 pnpm exec tsx packages/benchsdk-runner/dist/bin.js \
    run "benchmarks/${file}" --provider phron --no-ingest "$@" > "$log" 2>&1
  echo "== ${name} exit=$? $(date -u +%FT%TZ) log=${log}"
}

suite_sandbox() {
  run_one sandbox/tti.bench.ts --iterations 10 --concurrency 1
  run_one sandbox/dax.bench.ts
  PHRON_TEMPLATE=code run_one stealth/sandbox/sandbox-pause-resume.bench.ts --iterations 3
  PHRON_TEMPLATE=code run_one stealth/sandbox/sandbox-fs-api.bench.ts --rounds 2
  run_one stealth/sandbox/os-capabilities.bench.ts --iterations 1
  PHRON_TEMPLATE=code run_one stealth/sandbox/sandbox-ci-capabilities.bench.ts --iterations 1
  PHRON_TEMPLATE=bench-csdk-node22-2x4 run_one stealth/sandbox/rootfs.bench.ts --iterations 2
  PHRON_TEMPLATE=bench-csdk-node22-2x4 run_one stealth/sandbox/sandbox-cpu-burst.bench.ts --iterations 2
  run_one stealth/sandbox/cpu.bench.ts
  run_one stealth/sandbox/sandbox-fs-io.bench.ts
  PHRON_TEMPLATE=bench-csdk-ubuntu2404 run_one stealth/sandbox/oci-tti.bench.ts --iterations 5
  run_one stealth/sandbox/sandbox-snapshot.bench.ts
  run_one stealth/sandbox/sandbox-snapshot-fanout.bench.ts
  run_one stealth/sandbox/filesystem-snapshot.bench.ts
  run_one stealth/sandbox/sandbox-heavy-snapshot.bench.ts --iterations 1
  run_one stealth/sandbox/sandbox-fidelity.bench.ts
  run_one stealth/sandbox/sandbox-criu.bench.ts
  run_one stealth/sandbox/sandbox-reliability.bench.ts
  SOAK_SHIFT_MS=180000 SOAK_CHECK_INTERVAL_MS=30000 run_one stealth/sandbox/sandbox-soak.bench.ts --iterations 1
  run_one stealth/sandbox/sandbox-burst-survival.bench.ts
}

case ${1:-} in
  sandbox) suite_sandbox ;;
  *) echo "usage: $0 sandbox" >&2; exit 2 ;;
esac
echo "== suite ${1} end $(date -u +%FT%TZ)"

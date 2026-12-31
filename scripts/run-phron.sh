#!/usr/bin/env bash
# run-phron.sh sandbox|matrix: run ComputeSDK's sandbox benchmarks against Phron, one after another, locally (--no-ingest).
#
#   PHRON_API_KEY=<your Phron API key> scripts/run-phron.sh matrix   # the rankings in README.md (about 15 minutes)
#   PHRON_API_KEY=<your Phron API key> scripts/run-phron.sh sandbox  # the first, wider run (about 40 minutes)
#
# Needs: Node 22+ and pnpm (see REPRODUCE.md). The key is read from the environment only; this script never writes it
# anywhere. Results land in results/<benchmark>/ (sandbox) or results/matrix/<type>/ (matrix), in the layout ComputeSDK
# writes. Logs land in logs/ (gitignored: they can name sandbox ids) and, for the matrix, a copy goes beside its results.
set -uo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
cd "$here" || exit 1

: "${PHRON_API_KEY:?set PHRON_API_KEY to a Phron API key (see REPRODUCE.md)}"
export E2B_DOMAIN=phronsandbox.com   # the E2B driver reads this; the patch passes it explicitly too

mkdir -p logs
stamp() { date -u +%Y%m%dT%H%M%SZ; }

LAST_LOG=""
# run_one <bench file under benchmarks/> [args]: one benchmark, its log in logs/ (LAST_LOG names it).
run_one() {
  local file=$1; shift
  local name; name=$(basename "$file" .bench.ts)
  LAST_LOG="logs/${name}-$(stamp).log"
  echo "== ${name} start $(date -u +%FT%TZ) template=${PHRON_TEMPLATE:-default}"
  timeout "${T:-3600}" nice -n 19 pnpm exec tsx packages/benchsdk-runner/dist/bin.js \
    run "benchmarks/${file}" --provider phron --no-ingest "$@" > "$LAST_LOG" 2>&1
  echo "== ${name} exit=$? $(date -u +%FT%TZ) log=${LAST_LOG}"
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

# matrix_one <type folder> <template> <short log name> <bench file> <result slug> [args]
# Runs one benchmark for one Sandbox type and files its result folder and log under results/matrix/<type>/.
matrix_one() {
  local dir=$1 tpl=$2 short=$3 bench=$4 slug=$5; shift 5
  local dest="results/matrix/${dir}"
  rm -rf "results/${slug}"
  PHRON_TEMPLATE="$tpl" run_one "$bench" "$@"
  mkdir -p "${dest}/logs"
  [ -d "results/${slug}" ] && cp -r "results/${slug}" "${dest}/"
  cp "$LAST_LOG" "${dest}/logs/${short}.log"
}

# The matrix: the five benchmarks behind the rankings, for each Sandbox type at 2 vCPU / 4 GiB.
# Templates are the platform's own (base, computer, computer@cpu=performance), so none has to be created.
# Iteration counts are the same for every type: TTI 10, pause/resume 3, CPU burst 2; OS and file I/O take their defaults.
suite_matrix() {
  local pair dir tpl
  for pair in "standard-2x4-base|base" "standard-devbox-2x4|computer" "performance-devbox-2x4|computer@cpu=performance"; do
    dir=${pair%%|*}; tpl=${pair#*|}
    echo "== type ${dir} (template ${tpl}) start $(date -u +%FT%TZ)"
    matrix_one "$dir" "$tpl" tti sandbox/tti.bench.ts burst_tti --iterations 10
    matrix_one "$dir" "$tpl" pause-resume stealth/sandbox/sandbox-pause-resume.bench.ts sandbox_pause_resume --iterations 3
    matrix_one "$dir" "$tpl" cpu-burst stealth/sandbox/sandbox-cpu-burst.bench.ts sandbox_cpu_burst --iterations 2
    matrix_one "$dir" "$tpl" os stealth/sandbox/os-capabilities.bench.ts os_capabilities --iterations 1
    matrix_one "$dir" "$tpl" fs-io stealth/sandbox/sandbox-fs-io.bench.ts sandbox_fs_io
    echo "== type ${dir} end $(date -u +%FT%TZ)"
  done
}

# DAX (the developer workload behind the cost per workload) for each type at 8 vCPU / 16 GiB. The size is set on the
# create call, so the Standard type uses its 8 vCPU template and both Devbox types their own template at the same size.
suite_dax() {
  local pair dir tpl
  for pair in "standard|bench-csdk-node22-8x16" "standard-devbox|computer" "performance-devbox|computer@cpu=performance"; do
    dir=${pair%%|*}; tpl=${pair#*|}
    echo "== dax ${dir} (template ${tpl}) start $(date -u +%FT%TZ)"
    rm -rf "results/sandbox-dax"
    PHRON_DAX_TEMPLATE="$tpl" PHRON_DAX_CPUS=8 PHRON_DAX_MEMORY_MB=16384 run_one sandbox/dax.bench.ts
    mkdir -p "results/dax/${dir}/logs"
    [ -d results/sandbox-dax ] && cp -r results/sandbox-dax "results/dax/${dir}/"
    cp "$LAST_LOG" "results/dax/${dir}/logs/dax.log"
    echo "== dax ${dir} end $(date -u +%FT%TZ)"
  done
}

case ${1:-} in
  sandbox) suite_sandbox ;;
  matrix) suite_matrix ;;
  dax) suite_dax ;;
  *) echo "usage: $0 sandbox|matrix|dax" >&2; exit 2 ;;
esac
echo "== suite ${1} end $(date -u +%FT%TZ)"

# ComputeSDK's sandbox benchmarks, run against Phron

This repository is a copy of [computesdk/benchmarks](https://github.com/computesdk/benchmarks) (MIT, pinned at commit `f011b92`, unmodified; the README is theirs), with one commit that adds a `phron` provider, and the results of one run against Phron Sandboxes. The results are in ComputeSDK's own JSON layout (`results/<benchmark>/<date>.json` and `latest.json`), so the same files can be read by their tooling. Every figure can be checked against the files here, and the run can be repeated with your own Phron API key.

- **Provider:** Phron Sandboxes, through the E2B driver that ComputeSDK ships (`@computesdk/e2b`), pointed at `phronsandbox.com`. The patch is in the second commit; nothing else in the upstream code is changed.
- **Run:** 2026-12-31, from 04:00Z to 04:47Z. Phron Location `fsn1` (the default), a dedicated Workspace used for nothing else. Client: one laptop outside Phron's network, so every figure includes that round trip.
- **Versions:** Node 22.24 in the Sandboxes (`node:22` image), Bun 1.3.14 for the DAX build, the commit of the DAX build's own repository is in its results file.
- **Not published:** the API key, the Workspace and Organization ids, the run logs (they name sandbox ids). `results/` holds the JSON files as ComputeSDK writes them, with the sandbox ids replaced by `redacted-id`.

## Headline figures (2026-12-31, Phron Sandboxes, fsn1)

| ComputeSDK benchmark | Phron result | Samples | Source file |
|---|---|---|---|
| Time to interactive, burst (create to first command, one Sandbox at a time) | median **1,008 ms**, p95 1,340 ms, 10 of 10 succeeded | 10 | `results/burst_tti/2026-12-31.json` |
| OCI boot time, Ubuntu 24.04 image | median **1,257 ms** to first command (create 760 ms) | 5 | `results/oci_tti/2026-12-31.json` |
| DAX (developer workload: clone, install, typecheck of a real repo) on 8 vCPU / 16 GiB | median **90.4 s**, slowest 98.1 s, 3 of 3 succeeded (install 30.7 s, typecheck 43.1 s) | 3 | `results/sandbox-dax/2026-12-31.json` |
| Pause and resume (`code` template) | pause median **875 ms**, resume **930 ms**, create 725 ms | 3 | `results/sandbox_pause_resume/2026-12-31.json` |
| Burst survival (many Sandboxes at once, then idle) | first-command median **1,115 ms**, burst create 1,221 ms | 1 run | `results/sandbox_burst_survival/2026-12-31.json` |
| OS capabilities (checks of the image's tools and settings) | score **63.6**: 21 checks pass, 33 with a warning | 1 | `results/os_capabilities/2026-12-31.json` |
| CI capabilities | 11 checks pass, 6 fail (sizing and the Docker checks; Phron Sandboxes do not run Docker) | 1 | `results/sandbox_ci_capabilities/2026-12-31.json` |
| Burst CPU headroom (2 vCPU / 4 GiB) | median **2.18** | 2 | `results/sandbox_cpu_burst/2026-12-31.json` |
| File I/O: sequential inserts / batch inserts (default, fsync, large) | 46 ms / 247 ms (default); 25 ms / 86 ms (fsync); 236 ms / 940 ms (large) | 3 each | `results/sandbox_fs_io/*/2026-12-31.json` |
| File API, 40 KB write / read | 409 ms / 399 ms (1 MB: 1,064 ms / 886 ms); 128 MB refused (HTTP 413) | 3 | `results/sandbox_fs_api/*/2026-12-31.json` |
| Soak (run for minutes, check the data each tick) | uptime 100 %, integrity 100 %, 6 of 6 ticks passed | 1 | `results/sandbox_soak/2026-12-31.json` |
| CPU suite (ComputeSDK's `dd` into `openssl` pipe, 4 sizes) | single-core median 401 / 509 / 623 / 633 MB/s; all-core 570 / 806 / 1,206 / 1,493 MB/s (sizes 2, 2, 4, 8 vCPU) | 3 per size | `results/cpu/2026-12-31-run.log` (no JSON: the suite writes none) |

**Not supported by Phron Sandboxes today, so they score 0 and fail honestly:** snapshot, snapshot fan-out, filesystem snapshot, heavy snapshot, fidelity, CRIU (the Sandbox kernel is gVisor, which has no CRIU). These are in the results with their failures, not removed.

**Reading the figures.** The TTI and pause figures are one client's round trips over the public API. The CPU suite times a pipe into `openssl`, which measures the pipe; do not quote it as raw CPU speed. The soak reports `successRate` 0 although every tick passed: we have not yet found why, and it is in the results as the tool wrote it.

## Shared-environment note

The Sandbox hosts in `fsn1` also served other test work during the run: another session's short gate was scheduled for about 04:45 to 05:15Z. Our CPU rerun ran 04:42 to 04:46Z, so it overlapped that window. Timings from that period may read slower than an idle host; the other benchmarks ran earlier, between 04:00 and 04:36Z.

## Repeat it

You need a Phron API key (create one under API Keys in the console, in the Workspace you want to run in) and Node 22 with pnpm.

```sh
git clone https://github.com/phron-net/phron-computesdk-benchmarks
cd phron-computesdk-benchmarks
# The upstream tree is pinned; the Phron provider is the second commit.
pnpm install --frozen-lockfile --ignore-scripts
pnpm -r --filter './packages/**' run build
PHRON_API_KEY=<your key> scripts/run-phron.sh sandbox   # logs/ and results/ fill in
python3 scripts/check-results.py                        # checksums and shape of results/
```

The benchmarks need these templates in your Workspace (create them from the images below in the console; names must match, they are read by name):

| Name | Image | vCPU / memory | Used by |
|---|---|---|---|
| `bench-csdk-node22-2x4` | `docker.io/library/node:22` | 2 / 4 GiB | rootfs, CPU burst |
| `bench-csdk-node22-4x8` | `docker.io/library/node:22` | 4 / 8 GiB | CPU suite (medium and large sizes) |
| `bench-csdk-node22-8x16` | `docker.io/library/node:22` | 8 / 16 GiB | DAX (`PHRON_DAX_TEMPLATE` overrides it) |
| `bench-csdk-ubuntu2404` | `docker.io/library/ubuntu:24.04` | 2 / 4 GiB | OCI boot |

The other benchmarks use the `code` template that Phron provides.

**Not run here:** the storage benchmarks (they need an Object Storage bucket and its keys), and `burst-tti-1k` (a 1,000-create burst, not run in this pass).

## Files

- `results/` — the JSON files ComputeSDK writes (dated `2026-12-31.json` and `latest.json`), the CPU log, and `SHA256SUMS`.
- `scripts/run-phron.sh` — the suite list used for this run (reads `PHRON_API_KEY` from the environment).
- `scripts/check-results.py` — checks the checksums, the JSON shape, and that no Workspace id, sandbox id or key value is in the files.
- The upstream `README.md`, the `benchmarks/` directory and the rest are ComputeSDK's; see their repository for the methodology and scoring.

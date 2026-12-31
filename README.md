# Phron benchmark

A benchmark for Sandboxes on Phron, built from [ComputeSDK's benchmark suite](https://github.com/computesdk/benchmarks) (MIT, copied at commit `f011b92`; their README is kept as [UPSTREAM-README.md](UPSTREAM-README.md)). We add a `phron` provider to it: their benchmark code is unchanged apart from the added lines for that provider. More benchmarks will be added here over time; each one reports in ComputeSDK's JSON layout, so the results can be read by the same tools.

Run: 2026-12-31, Phron Location `fsn1`, a dedicated Workspace, a laptop client outside Phron's network. Each figure below can be checked against the files in `results/`, and the whole run can be repeated with [REPRODUCE.md](REPRODUCE.md).

## Cost per workload (DAX)

ComputeSDK's DAX board has a column "Cost / Workload". Its footnote says the cost is "median workload time and ComputeSDK Pricing Book rates (8 vCPU · 16 GB)". So the formula is:

> cost per workload = median DAX time (seconds) / 3600 × the provider's hourly rate at 8 vCPU / 16 GB

We ran DAX (ComputeSDK's developer workload: clone, install, typecheck of a real repository) on each Sandbox type at 8 vCPU / 16 GiB, three iterations each, and applied the same formula with Phron's list prices:

| Rank by cost per workload | Sandbox type (8 vCPU / 16 GiB) | Cost per workload, USD | DAX median | List rate, USD/h | Disk price, USD per GB-month | Free disk included |
|---|---|---|---|---|---|---|
| **1st** | Standard Sandbox | **0.00060** | 93.3 s | 0.0232 | 0.070 | none: the 4 GiB default disk is billed |
| **2nd** | Standard Devbox | **0.00092** | 75.2 s | 0.0440 | 0.070 | 80 GiB (10 GiB per vCPU) |
| **3rd** | Performance Devbox | **0.00107** | 63.4 s | 0.0608 | 0.070 | 80 GiB (10 GiB per vCPU) |

The ranking is our own comparison: ComputeSDK's DAX board does not list Phron. The board (snapshot 2026-12-25) has 18 providers with a cost per workload; the cheapest of them is Uno at $0.0011, and all three of our types cost less. Phron's disk price is $0.000096 per GiB-hour, shown at 730 hours a month.

Every run had 8 usable vCPUs. Memory differs slightly: the Standard Sandbox's guest reports 16.0 GiB, and both Devbox types report 15.7 GiB (16,463,468 kB) for the same 16 GiB size.

**Disk is not in these figures.** ComputeSDK's formula leaves it out, and so do the figures above. For the Standard Sandbox, the disk is billed apart: its 4 GiB default disk at $0.000096 per GiB-hour adds about $0.00001 per workload. For the Devbox types, the disk is free up to 10 GiB per vCPU, so 80 GiB at 8 vCPU, and nothing is added.

**About Uno.** Uno's public pricing (uno.place/pricing, read 2026-12-31) sells monthly plans with a pool of cloud hours. Instant VMs, the sandboxes, draw from that pool at one cloud hour per GB of RAM or vCPU per hour, and the overage is $0.012 per cloud hour. It publishes no per-GB disk rate for Instant VMs and no disk allowance for them; its NVMe disk quotas belong to always-on computers. Its $0.0011 on the board comes from ComputeSDK's live price book, which is not in the public `pricing.json`, so we could not reproduce it from Uno's published terms. At the $0.012 overage, 8 vCPU and 16 GB would cost about $0.29 per hour, about 3.6 times what the board's figure implies.

Other rivals' disk prices and free allowances are in the top-5 table below.

- These are ComputeSDK's formula applied to our list prices. Their rates come from their price book (`pricing.json`, dated 2026-06-29), and ours from the public pricing page as read on 2026-12-31.
- The board's values are a snapshot of 2026-12-25 and its own DAX run is dated 18 December. Re-read the board before quoting a rank.

**Why ComputeSDK's board leaves disk out.** Its cost formula names only workload time and the 8 vCPU / 16 GB rates, so its board has no disk term. The reason is not written down in the benchmark or its footnote. What we can see in their price book: only 9 providers have a storage block, and the blocks do not share one shape. Some state an included amount and no overage rate (E2B: 10 GiB included, "no published overage rate"; CodeSandbox: 20 GB per VM, no overage rate), some a rate per GB-month (Blaxel, Modal, Vercel), some a rate per GiB-second (Daytona, Agent37), and some say the rate is not published. There is no single disk rate that could be applied to every provider, so the formula cannot include disk uniformly.

We did not measure how much disk DAX uses on each type (the runner's disk fields read 0 in these runs), so the table does not say whether a workload stays inside any free allowance.

## Top-5 disk prices

Disk price per GB-month, from ComputeSDK's price book (dated 2026-06-29) and Phron's public pricing page (read 2026-12-31). Per-second and per-hour rates are converted at 730 hours a month. Providers that publish no disk overage rate (E2B, CodeSandbox) are not in the table.

**Phron's Devbox types include free disk: 10 GiB per vCPU**, so 80 GiB at 8 vCPU. Only disk above that is billed, at the rate in the table. The Standard Sandbox includes no free disk: its 4 GiB default disk is billed.

| Rank | Provider | Disk price, USD per GB-month | Free disk included | Note |
|---|---|---|---|---|
| **1st** | Modal | 0.00 | none stated | Volumes currently free; the price book says "may change" |
| **2nd** | **Phron** | **0.070** | none on Standard (its 4 GiB default disk is billed); 10 GiB per vCPU on Devbox (80 GiB at 8 vCPU) | $0.000096 per GiB-hour, running or paused |
| 3rd | Daytona | 0.078 | 5 GiB | 3e-8 per GiB-second |
| 4th | Vercel | 0.080 | 15 GB | Above the free amount |
| 5th | Agent37 | 0.089 | none | 3.425e-8 per GiB-second |

Further down: Blaxel volumes at 0.120, Cloudflare at 0.181 (ephemeral only, 200 GB-hours free a month), Runloop active storage at 0.250 (100 GB free on Basic).

Caveats for this table: it compares the rate, not the free amount, so a provider with a small rate and a large free allowance can cost less in practice than its rank suggests. The rates also measure different things: some are for disk while a sandbox runs, some for volumes or snapshots, and Cloudflare's disk is lost when the sandbox sleeps. Read the note column before comparing.

## How to read a score

Each ComputeSDK benchmark score is 0 to 100, higher is better, taken from the code in `packages/benchsdk-runner/src/scoring.ts` and each benchmark's `scoring` block:

- For each metric, a statistic (median, p95, p99) becomes a score. For a metric where lower is better, the score is `100 * (1 - value / ceiling)`, with the ceiling set by the benchmark. Pause/resume uses a reciprocal form, `100 / (1 + value / ceiling)`.
- The benchmark score is the weighted sum of those scores, multiplied by the success rate. A score of 100 means every statistic sat at zero on the ceiling's scale, so it measures the distance from the ceiling, not the distance from other providers.
- **A score compares nothing by itself.** Two providers with the same score can differ by a rank, because ranks depend on everyone else's scores. Read the rank for position and the score for how close the provider is to the ceiling.
- **Price is not in any ComputeSDK benchmark score.** Their benchmark scores rank speed and reliability only. Their DAX board does publish a cost column (see above), computed by a separate formula.

## Caveats

- **The board is a snapshot.** ComputeSDK's DAX board is from 2026-12-25. Providers change their hardware and prices, and the board moves. Re-read it before quoting a rank.
- **One client, one location.** All figures come from one laptop outside Phron's network, using Phron `fsn1`. Latency to the Sandbox includes that client's round trip.
- **Iteration counts are small.** TTI 10, pause/resume 3, CPU burst 2, OS and file I/O one run each, DAX 3. Run-to-run variation is large: Standard Sandbox TTI medians were 1,008 ms in the first run (1 vCPU / 2 GiB `code` template), 967 ms on the node 2x4 template and 1,256 ms on `base` (2x4). Treat a difference under about 20 % as noise.
- **Unsupported features score zero.** Snapshot, fan-out, fidelity and CRIU benchmarks are in `results/` with their failures. Phron Sandboxes do not offer those features yet.
- **The CPU suite times a pipe into `openssl`.** ComputeSDK's CPU suite measures a `dd` into `openssl`, so it is not raw CPU speed. Do not quote it as such.
- **Soak reports `successRate` 0** although all six ticks passed. The suite first checks the Sandbox that an earlier run left (137 hours before); it no longer existed, so the tool failed the day. Six ticks are not a 24-hour soak. The result is in `results/` as the tool wrote it.
- **Not run:** the storage benchmarks (they need a bucket and its keys) and the 1,000-create burst.

## Files

- `results/` — the first run (all Standard Sandbox benchmarks, mixed sizes as the suite chose them), in ComputeSDK's JSON layout, with `SHA256SUMS`.
- `results/matrix/` — the matrix: five benchmarks for each of the three types at 2 vCPU / 4 GiB, with the runner's printed logs in each type's `logs/` folder.
- `results/dax/` — DAX for each type at 8 vCPU / 16 GiB, with its logs. Source of the cost per workload.
- `results/cpu/` — the CPU suite's run log (that suite writes no JSON).
- `scripts/run-phron.sh sandbox|matrix|dax` — the suites. `matrix` gives the files in `results/matrix/`, `dax` the cost per workload.
- `scripts/compute-scores.py` — recomputes the matrix composites and the cost per workload from the files, without network access.
- `scripts/check-results.py` — checks the checksums and the JSON shape, and that no workspace id, sandbox id or key value is in the files.

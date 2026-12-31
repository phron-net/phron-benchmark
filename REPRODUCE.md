# Reproduce the Phron benchmark

You need a Phron API key and about one hour. The benchmark runs on Phron's own Sandbox types, so no template has to be created.

## What you get

The figures in [README.md](README.md) and below come from two suites:

- `scripts/run-phron.sh matrix` (about 15 minutes): five benchmarks for each of three Sandbox types at 2 vCPU / 4 GiB.
- `scripts/run-phron.sh dax` (about 20 minutes): ComputeSDK's DAX developer workload for each type at 8 vCPU / 16 GiB, which gives the cost per workload.

| Type | Template you use | List price, USD per hour (2 vCPU / 4 GiB) | List price, USD per hour (8 vCPU / 16 GiB) |
|---|---|---|---|
| Standard Sandbox | `base` (DAX: `bench-csdk-node22-8x16`) | 0.0058 | 0.0232 |
| Standard Devbox | `computer` | 0.011 | 0.044 |
| Performance Devbox | `computer@cpu=performance` | 0.0152 | 0.0608 |

The DAX suite sets the 8 vCPU / 16 GiB size on the create call, so the Devbox types use their own templates at that size.

Expected figures (the 2026-12-31 run; yours will differ by the run-to-run noise described in the README):

| | TTI (median ms) | TTI score | Pause score | CPU burst | File I/O | OS | DAX median (8 vCPU) | Cost per workload |
|---|---|---|---|---|---|---|---|---|
| Standard Sandbox | about 1,250 | about 87 | about 84 | about 66 | about 81 | about 68 | about 93 s | about $0.00060 |
| Standard Devbox | about 1,760 | about 81 | about 85 | about 70 | about 85 | about 82 | about 75 s | about $0.00092 |
| Performance Devbox | about 1,640 | about 82 | about 85 | about 70 | about 89 | about 82 | about 63 s | about $0.00107 |

A result within about 20 % of these is the same finding. A large change in the order of the three types is not.

## Copy this into your agent

~~~text
Reproduce the Phron benchmark from https://github.com/phron-net/phron-benchmark.

1. Set up. I have a Phron API key in the environment variable PHRON_API_KEY. Do not print it, write it to a file
   under the repository, or put it in a commit. Check that Node 22 or newer and pnpm are installed.

2. Get the code:
     git clone https://github.com/phron-net/phron-benchmark
     cd phron-benchmark

3. Install the ComputeSDK harness:
     pnpm install --frozen-lockfile --ignore-scripts
     pnpm -r --filter './packages/**' run build

4. Run the matrix (about 15 minutes; it creates and deletes its own Sandboxes):
     scripts/run-phron.sh matrix

5. Run DAX for each type at 8 vCPU / 16 GiB (about 20 minutes):
     scripts/run-phron.sh dax

   Every benchmark must exit with status 0. Check logs/ and results/dax/*/logs/ for "Done: N/N succeeded"
   lines and for 7/7 phases in every DAX iteration. A "FAILED" or "404: Template ... not found" line is a failure:
   report it.

6. Compute the scores and the cost per workload:
     python3 scripts/compute-scores.py

7. Check checksums:
     python3 scripts/check-results.py

8. Report a table: for each Sandbox type, the figures from step 6 (TTI, pause, CPU burst, file I/O, OS, DAX median and
   cost per workload), and whether each is within about 20 % of the expected figures in REPRODUCE.md. Say which
   benchmark failed and quote its log line. Do not say a figure matches unless the log shows it.

9. Check the console for Sandboxes left over from the run, and tell me if the key should be revoked.
~~~

## Notes for whoever runs it

- **Where the numbers come from.** Each benchmark score is ComputeSDK's own formula (`packages/benchsdk-runner/src/scoring.ts`
  and each benchmark's `scoring` block), applied to the run's summaries. The CPU burst and file I/O scores are the
  ones the runner prints in its logs; `compute-scores.py` reads them from there.
- **The cost per workload** is ComputeSDK's DAX formula: median time divided by 3600, times the hourly list rate at
  8 vCPU / 16 GiB. The rates are in `scripts/compute-scores.py` with their source. Disk is not in the formula; see
  the README, "Cost per workload", for why, and for what Phron bills for disk (a Standard Sandbox's default 4 GiB is billed; a Devbox has 10 GiB per vCPU free).
- **Board ranks are not reproduced by the script.** ComputeSDK's board moves; re-read it at
  https://www.computesdk.com/benchmarks/sandboxes and rank the figures yourself.
- **The first run is wider and uses mixed sizes.** `scripts/run-phron.sh sandbox` runs the full list (about 40 minutes).
  Its results are in `results/`; they are not the basis of the rankings.
- **Running a suite in this repository overwrites the first run's files in `results/`** for the same benchmark names
  (git keeps the originals). Run it in a fresh clone if you want to keep them.
- **Not included:** the storage benchmarks (they need a bucket and keys), and the 1,000-create burst.

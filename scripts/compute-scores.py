#!/usr/bin/env python3
"""compute-scores.py: recompute the matrix scores from the files in results/matrix/ (no network, standard library only).

    python3 scripts/compute-scores.py

Each score is taken from ComputeSDK's own code, as it is in computesdk/benchmarks at f011b92 (the copy in this repo):

- Burst TTI (`sandbox/tti.bench.ts`): metric `ttiMs`, lower is better, ceiling 10,000 ms, weights median 0.60,
  p95 0.25, p99 0.15. Per statistic: 100 * (1 - stat / ceiling), floored at 0. Composite = sum(weight * score).
- Pause/resume (`stealth/sandbox/sandbox-pause-resume.bench.ts`): reciprocal transform, reference = ceiling
  (create 4,000 ms weight 0.10; pause 15,000 ms 0.35; resume 5,000 ms 0.45; destroy 2,500 ms 0.10).
  Per metric: 100 / (1 + median / reference). Composite = sum(weight * score), median only.
- CPU burst, file I/O: the runner prints its own score ("Score" column) in each log. The script reads it from there.
- OS capabilities: the composite is the capability score itself (ceiling 100, weight 1 on the median).

Composites are multiplied by the success rate (1.0 when every iteration passed), as ComputeSDK's scoring does.
Each printed value is quoted as the runner printed it. The ranking against ComputeSDK's board is NOT computed here:
the board is their published data, at https://www.computesdk.com/benchmarks/sandboxes, and it moves.
"""
import json
import pathlib
import re
import statistics
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
MATRIX = ROOT / "results" / "matrix"

TYPES = {
    "standard-2x4-base": "Standard Sandbox, 2 vCPU / 4 GiB (template `base`)",
    "standard-devbox-2x4": "Standard Devbox, 2 vCPU / 4 GiB (template `computer`)",
    "performance-devbox-2x4": "Performance Devbox, 2 vCPU / 4 GiB (template `computer@cpu=performance`)",
}

# Printed-score logs for each type (the runner writes these; the first printed row is the default variant).
PRINTED = {"cpu": "logs/cpu-burst.log", "fs": "logs/fs-io.log"}  # relative to each type's folder


def load(path):
    return json.loads(path.read_text())["results"][0]


def printed_scores(dirpath, rel):
    text = (dirpath / rel).read_text()
    return [float(x) for x in re.findall(r"phron\s*\|\s*([\d.]+)\s*\|", text)]


def tti_composite(dirpath):
    doc = load(dirpath / "burst_tti" / "2026-12-31.json")
    s = doc["summary"]["ttiMs"]
    score = lambda v: max(0.0, 100 * (1 - v / 10000))
    comp = 0.60 * score(s["median"]) + 0.25 * score(s["p95"]) + 0.15 * score(s["p99"])
    return s["median"], comp * doc.get("successRate", 1)


def pause_composite(dirpath):
    doc = load(dirpath / "sandbox_pause_resume" / "2026-12-31.json")
    m = doc["summary"]
    ref = {"createMs": 4000, "pauseMs": 15000, "resumeMs": 5000, "destroyMs": 2500}
    w = {"createMs": 0.10, "pauseMs": 0.35, "resumeMs": 0.45, "destroyMs": 0.10}
    comp = sum(w[k] * 100 / (1 + m[k]["median"] / ref[k]) for k in w)
    return comp * doc.get("successRate", 1)


def os_score(dirpath):
    doc = load(dirpath / "os_capabilities" / "2026-12-31.json")
    return doc["summary"]["capabilityScore"]["median"]


def main():
    dirs = {
        "standard-2x4-base": MATRIX / "standard-2x4-base",
        "standard-devbox-2x4": MATRIX / "standard-devbox-2x4",
        "performance-devbox-2x4": MATRIX / "performance-devbox-2x4",
    }
    rows = []
    for key, label in TYPES.items():
        d = dirs[key]
        tti_med, tti = tti_composite(d)
        pause = pause_composite(d)
        cpu = printed_scores(d, PRINTED["cpu"])[0]
        fs_all = printed_scores(d, PRINTED["fs"])
        rows.append((label, tti_med, tti, pause, cpu, fs_all[0], os_score(d)))
    print(f"{'type':62s} {'TTI med ms':>10s} {'TTI':>6s} {'pause':>6s} {'CPU burst':>9s} {'FS I/O':>7s} {'OS':>6s}")
    for label, tti_med, tti, pause, cpu, fs, osv in rows:
        print(f"{label:62s} {tti_med:10.0f} {tti:6.1f} {pause:6.1f} {cpu:9.1f} {fs:7.1f} {osv:6.1f}")
    dax_cost()
    return 0


# Cost per DAX workload, as ComputeSDK's DAX board defines it: the median workload time times the list rate for
# 8 vCPU / 16 GB, in USD per hour (phron.net/pricing/sandboxes, read 2026-12-31). The board's own rates come from its
# price book (pricing.json, 2026-06-29); the board footnote says "median workload time and ComputeSDK Pricing Book
# rates (8 vCPU 16 GB)". Disk is not part of that rate for any type (see README, "Best value").
DAX_RATE_PER_HOUR_8X16 = {
    "standard": ("Standard Sandbox", 0.0232),
    "standard-devbox": ("Standard Devbox", 0.044),
    "performance-devbox": ("Performance Devbox", 0.0608),
}


def dax_cost():
    print()
    print(f"{'type (8 vCPU / 16 GiB)':28s} {'DAX median s':>12s} {'USD/h':>8s} {'cost per workload':>18s}")
    for key, (label, rate) in DAX_RATE_PER_HOUR_8X16.items():
        path = ROOT / "results" / "dax" / key / "sandbox-dax" / "2026-12-31.json"
        if not path.exists():
            print(f"{label:28s} missing {path.relative_to(ROOT)}")
            continue
        its = load(path)["iterations"]
        median_s = statistics.median(i["totalMs"] / 1000 for i in its)
        print(f"{label:28s} {median_s:12.1f} {rate:8.4f} {median_s / 3600 * rate:18.6f}")


if __name__ == "__main__":
    sys.exit(main())

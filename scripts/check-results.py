#!/usr/bin/env python3
"""check-results.py: check the published results against their checksums and ComputeSDK's JSON shape.

    python3 scripts/check-results.py            # from the repo root

Reads results/SHA256SUMS (written by the run that produced the files) and checks:
  - every listed file exists and its sha256 matches (nothing was edited after the run);
  - every results/<benchmark>/<date>.json has the top-level keys `version`, `timestamp` and `results`
    (ComputeSDK's shape; `environment` and `config` are written by some benchmarks and not others), and,
    in results[], a provider entry for phron that carries one of: `features` (pass/fail checks),
    `summary` (medians) or `iterations` (per-run timings);
  - no file under results/ holds a Phron workspace or sandbox id value, or an API key value
    (the value shapes we use: UUIDv7 ids and `phron_live_` / `phron_test_` keys).
Exit 0 when all checks pass, 1 otherwise. Standard library only.
"""
import hashlib
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
RESULTS = ROOT / "results"
SUMS = RESULTS / "SHA256SUMS"
REQUIRED = ("version", "timestamp", "results")
# Values that must never appear in a published result: UUIDv7 workspace/sandbox ids, API key values.
FORBIDDEN = re.compile(r"01[0-9a-f]{6}-[0-9a-f]{4}-7[0-9a-f]{3}-[0-9a-f]{4}-[0-9a-f]{12}|phron_(live|test)_[A-Za-z0-9]+")

problems = []

def fail(msg):
    problems.append(msg)

if not SUMS.exists():
    fail("results/SHA256SUMS is missing")
else:
    for line in SUMS.read_text().splitlines():
        if not line.strip():
            continue
        digest, rel = line.split(None, 1)
        rel = rel.strip()
        path = ROOT / rel
        if not path.exists():
            fail(f"{rel}: listed but missing")
            continue
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            fail(f"{rel}: checksum differs from SHA256SUMS")

for path in sorted(p for p in RESULTS.rglob("*") if p.is_file() and p.name != "SHA256SUMS"):
    rel = path.relative_to(ROOT)
    text = path.read_text(errors="replace")
    if FORBIDDEN.search(text):
        fail(f"{rel}: contains an id or key shape that must not be published")
    if path.suffix != ".json":
        continue
    try:
        doc = json.loads(text)
    except json.JSONDecodeError as e:
        fail(f"{rel}: not JSON ({e})")
        continue
    for key in REQUIRED:
        if key not in doc:
            fail(f"{rel}: missing top-level key {key!r}")
    phron = [r for r in doc.get("results", []) if r.get("provider") == "phron"]
    if not phron:
        fail(f"{rel}: no results entry for provider 'phron'")
    for r in phron:
        if not any(k in r for k in ("features", "summary", "iterations")):
            fail(f"{rel}: phron entry has none of features, summary, iterations")

if problems:
    print("FAILED")
    for p in problems:
        print(" -", p)
    sys.exit(1)
count = len(list(RESULTS.rglob("*.json")))
print(f"OK: {count} result files, checksums and shape pass")

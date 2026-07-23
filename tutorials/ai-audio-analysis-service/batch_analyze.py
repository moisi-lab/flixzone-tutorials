#!/usr/bin/env python3
"""Batch analyze recordings from a list file."""
import requests
import sys
import json
import time

API_BASE = "http://localhost:8084"

def batch_analyze(server: str, filenames: list):
    results = []
    for i, fname in enumerate(filenames):
        print(f"[{i+1}/{len(filenames)}] {fname}...", end=" ")
        t0 = time.time()
        resp = requests.get(
            f"{API_BASE}/analyze",
            params={"server": server, "file": fname},
            timeout=120)
        elapsed = time.time() - t0

        if resp.status_code == 200:
            data = resp.json()
            mos = data.get('nisqa', {}).get('mos', -1)
            print(f"MOS={mos} ({elapsed:.1f}s)")
            results.append(data)
        else:
            print(f"FAILED: {resp.status_code}")
            results.append({"file": fname, "error": resp.text})

    return results

if __name__ == '__main__':
    server = sys.argv[1]
    with open(sys.argv[2]) as f:
        files = [line.strip() for line in f if line.strip()]
    results = batch_analyze(server, files)

    # Write summary
    with open('batch_results.json', 'w') as f:
        json.dump(results, f, indent=2)

    # Print quality distribution
    scores = [r['nisqa']['mos'] for r in results
              if isinstance(r.get('nisqa'), dict)
              and r['nisqa'].get('mos', -1) > 0]
    if scores:
        import statistics
        print(f"\nResults: {len(scores)} analyzed")
        print(f"  Mean MOS: {statistics.mean(scores):.2f}")
        print(f"  Median MOS: {statistics.median(scores):.2f}")
        print(f"  Min MOS: {min(scores):.2f}")
        print(f"  Below 3.0: {sum(1 for s in scores if s < 3.0)}")

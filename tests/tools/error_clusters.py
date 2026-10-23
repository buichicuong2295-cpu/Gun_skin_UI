"""Clusters the JSON lines of tests/tools/error_logger.gd (env ERROR_LOG) by (file:line, message).
Usage: python tests/tools/error_clusters.py <log.jsonl | dir of *.jsonl> [...] [--json out.json] [--top N]
The location of a script error is its first backtrace frame (the engine's C++ file:line is kept as "engine").
Numbers in the message (instance ids, sizes) are masked so one bug is one cluster.
"""
import json
import os
import re
import sys
from collections import defaultdict


def entries(paths):
    for p in paths:
        files = [os.path.join(p, f) for f in sorted(os.listdir(p)) if f.endswith(".jsonl")] if os.path.isdir(p) else [p]
        for f in files:
            with open(f, encoding="utf-8", errors="replace") as fh:
                for line in fh:
                    line = line.strip()
                    if line:
                        try:
                            yield json.loads(line)
                        except ValueError:
                            pass


def key(e):
    bt = e.get("backtrace") or []
    loc = bt[0].rsplit(" ", 1)[0] if bt else e.get("at", "")
    msg = re.sub(r"0x[0-9a-fA-F]+|\b\d+\b", "#", e.get("message", ""))[:220]
    return loc, msg


def main(argv):
    out_json, top, paths = None, 0, []
    i = 0
    while i < len(argv):
        if argv[i] == "--json":
            out_json = argv[i + 1]; i += 2; continue
        if argv[i] == "--top":
            top = int(argv[i + 1]); i += 2; continue
        paths.append(argv[i]); i += 1
    clusters = defaultdict(lambda: {"count": 0, "tests": set(), "type": "", "engine": "", "sample": None})
    for e in entries(paths):
        c = clusters[key(e)]
        c["count"] += 1
        c["tests"].add(e.get("test", ""))
        c["type"] = e.get("type", "")
        c["engine"] = e.get("at", "")
        c["sample"] = c["sample"] or e
    rows = sorted(clusters.items(), key=lambda kv: -kv[1]["count"])
    if top:
        rows = rows[:top]
    for (loc, msg), c in rows:
        tests = sorted(c["tests"])
        print("%5d  %-8s %s\n       %s\n       tests(%d): %s" % (c["count"], c["type"], loc, msg, len(tests),
              ", ".join(tests[:8]) + (" ..." if len(tests) > 8 else "")))
    print("TOTAL clusters=%d entries=%d" % (len(clusters), sum(c["count"] for c in clusters.values())))
    if out_json:
        with open(out_json, "w", encoding="utf-8") as fh:
            json.dump([{"at": loc, "message": msg, "count": c["count"], "type": c["type"], "engine": c["engine"],
                        "tests": sorted(c["tests"]), "backtrace": c["sample"].get("backtrace")} for (loc, msg), c in rows],
                      fh, indent=1)


if __name__ == "__main__":
    main(sys.argv[1:])

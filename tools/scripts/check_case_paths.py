"""Find case-mismatched res:// paths anywhere in the project.

Android FS is case-sensitive; Windows is not. Mismatches break preload at runtime.
Scans all .gd, .tscn, .tres, .gdextension, .cfg, .godot files for "res://..." refs.
"""
import os
import re
import sys

PROJECT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))

# Match "res://path.ext" with common Godot resource extensions
PATH_RE = re.compile(r'"res://([^"]+\.(?:gd|tscn|tres|png|json|cfg|wav|ogg|mp3|atlas|spine-json|skel|csv|cs|so|dll|dylib|ttf|otf|svg|webp))"')

# Folders to scan (skip godot caches and binary deps that aren't run-time content)
SCAN_FOLDERS = ["autoload", "modules", "scripts", "scenes", "shaders", "addons", "platform"]
SCAN_ROOT_FILES = ["project.godot"]

def list_files_lower_to_real(root):
    m = {}
    for dirpath, _, filenames in os.walk(root):
        # Skip generated caches
        if "/.godot/" in dirpath.replace("\\", "/") + "/":
            continue
        for f in filenames:
            full = os.path.join(dirpath, f)
            rel = os.path.relpath(full, root).replace("\\", "/")
            m[rel.lower()] = rel
    return m

def collect_refs(root, folders, root_files):
    refs = {}  # path -> set of source files
    targets = []
    for fld in folders:
        p = os.path.join(root, fld)
        if not os.path.isdir(p):
            continue
        for dirpath, _, filenames in os.walk(p):
            if "/.godot/" in dirpath.replace("\\", "/") + "/":
                continue
            for f in filenames:
                if f.endswith((".gd", ".tscn", ".tres", ".gdextension", ".cfg")):
                    targets.append(os.path.join(dirpath, f))
    for f in root_files:
        targets.append(os.path.join(root, f))
    for t in targets:
        try:
            with open(t, "r", encoding="utf-8", errors="ignore") as f:
                text = f.read()
        except OSError:
            continue
        for m in PATH_RE.findall(text):
            refs.setdefault(m, set()).add(os.path.relpath(t, root).replace("\\", "/"))
    return refs

def main():
    files = list_files_lower_to_real(PROJECT)
    refs = collect_refs(PROJECT, SCAN_FOLDERS, SCAN_ROOT_FILES)

    bad = []
    missing = []
    for ref in sorted(refs.keys()):
        actual = files.get(ref.lower())
        if actual is None:
            missing.append((ref, refs[ref]))
        elif actual != ref:
            bad.append((ref, actual, refs[ref]))

    if bad:
        print("=== CASE MISMATCH ===")
        for ref, actual, sources in bad:
            print(f"  ref:    res://{ref}")
            print(f"  actual: res://{actual}")
            print(f"  in:     {', '.join(sorted(sources))}")
            print()
    if missing:
        print("=== MISSING (no file at any case) ===")
        for ref, sources in missing:
            print(f"  ref:    res://{ref}")
            print(f"  in:     {', '.join(sorted(sources))}")
            print()
    if not bad and not missing:
        print("OK — all referenced paths match case.")
    return 1 if bad else 0

if __name__ == "__main__":
    sys.exit(main())

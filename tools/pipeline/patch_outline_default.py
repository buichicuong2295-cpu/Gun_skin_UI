"""Fix the default text outline size in the existing layout scenes in place.

Cocos Studio leaves OutlineSize out of a layout when it is the default 1, and the Cocos loaders read a missing one as 1
(timelineParser-2.x getParam(json["OutlineSize"], 1), ccs-parser `json["OutlineSize"] || 1`). csd2tscn used to write
that outline as Godot outline_size 1 instead of 1 x OUTLINE_FACTOR (3) like the explicit sizes.

The scenes under scenes/content and scenes/ccs carry later fixes, so they are not regenerated: each layout is
converted in memory twice (the fixed converter and the old default), and for every Label whose LabelSettings outline
differs between the two, only the `outline_size` line of the LabelSettings that Label uses in the existing scene is
rewritten, and only while it still holds the old value. A LabelSettings shared with a Label that is not affected (or
needs another size) is reported and left alone.

Usage: python tools/pipeline/patch_outline_default.py [--client ../client_master] [--market vn] [--dry-run]
"""

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/csd2tscn"))
sys.path.insert(0, str(ROOT / "tools/pipeline"))

import build_ui  # noqa: E402
import converter as conv_mod  # noqa: E402
from converter import TSCNConverter  # noqa: E402
from parser import parse_layout  # noqa: E402
from plist_parser import SpriteSheetLookup  # noqa: E402
from resources import ResourceRegistry  # noqa: E402

NODE_RE = re.compile(r'^\[node name="([^"]+)"(?:[^\]]*?parent="([^"]*)")?')
SUB_RE = re.compile(r'^\[sub_resource type="LabelSettings" id="([^"]+)"\]')
LS_RE = re.compile(r'^label_settings = SubResource\("([^"]+)"\)$')
OUTLINE_RE = re.compile(r'^outline_size = (\d+)$')


def has_default_outline(node) -> bool:
    p = node.properties
    if p.get("OutlineEnabled") == "True" and "OutlineSize" not in p:
        return True
    return any(has_default_outline(c) for c in node.children)


def sections(text: str) -> list[list[str]]:
    out, cur = [], []
    for line in text.split("\n"):
        if line.startswith("[") and cur:
            out.append(cur)
            cur = []
        cur.append(line)
    out.append(cur)
    return out


def label_outlines(text: str) -> dict[tuple[str, str], int]:
    """scene text -> {(node name, parent): outline_size of the LabelSettings it uses}"""
    sizes, nodes = {}, {}
    for sec in sections(text):
        m = SUB_RE.match(sec[0])
        if m:
            sizes[m.group(1)] = next((int(mm.group(1)) for l in sec if (mm := OUTLINE_RE.match(l))), 0)
            continue
        m = NODE_RE.match(sec[0])
        if m:
            for l in sec[1:]:
                mm = LS_RE.match(l)
                if mm and mm.group(1) in sizes:
                    nodes[(m.group(1), m.group(2) or "")] = sizes[mm.group(1)]
    return nodes


def convert(csd, out: Path, lookup, index, default: int) -> str:
    conv_mod.COCOS_DEFAULT_OUTLINE_SIZE = default
    conv = TSCNConverter(ResourceRegistry({}, output_root=ROOT, sprite_lookup=lookup, file_index=index))
    conv.ccs_codegen = "scenes/content" not in out.as_posix()
    return conv.convert(csd)


def patch(scene: Path, changes: dict[tuple[str, str], tuple[int, int]], dry_run: bool) -> tuple[list[str], list[str]]:
    """changes: {(name, parent): (old size, new size)} -> (patched labels, problems)"""
    raw = scene.read_bytes().decode("utf-8")
    crlf = "\r\n" in raw  # the checkout's line endings are kept (core.autocrlf)
    if crlf and raw.count("\r\n") != raw.count("\n"):
        return [], ["mixed line endings, left alone"]
    text = raw.replace("\r\n", "\n")
    secs = sections(text)
    subs = {}  # LabelSettings id -> section
    users = {}  # LabelSettings id -> [node keys]
    for sec in secs:
        m = SUB_RE.match(sec[0])
        if m:
            subs[m.group(1)] = sec
            continue
        m = NODE_RE.match(sec[0])
        if m:
            for l in sec[1:]:
                mm = LS_RE.match(l)
                if mm:
                    users.setdefault(mm.group(1), []).append((m.group(1), m.group(2) or ""))
    key_sub = {k: sid for sid, ks in users.items() for k in ks}
    done, problems = [], []
    patched_subs = set()
    for key, (old, new) in sorted(changes.items()):
        label = f"{key[1]}/{key[0]}" if key[1] else key[0]
        sid = key_sub.get(key)
        if sid is None or sid not in subs:
            problems.append(f"{label}: no LabelSettings sub_resource in the scene")
            continue
        others = [k for k in users[sid] if k != key and changes.get(k, (None, None))[1] != new]
        if others:
            problems.append(f"{label}: LabelSettings {sid} shared with {others}")
            continue
        if sid in patched_subs:
            done.append(label)
            continue
        sec = subs[sid]
        idx = next((i for i, l in enumerate(sec) if OUTLINE_RE.match(l)), None)
        if idx is not None and int(OUTLINE_RE.match(sec[idx]).group(1)) == new:
            continue  # already patched
        if idx is None or int(OUTLINE_RE.match(sec[idx]).group(1)) != old:
            cur = OUTLINE_RE.match(sec[idx]).group(1) if idx is not None else "none"
            problems.append(f"{label}: outline_size is {cur}, expected {old} (changed later, left alone)")
            continue
        sec[idx] = f"outline_size = {new}"
        patched_subs.add(sid)
        done.append(label)
    if done and not dry_run:
        out = "\n".join("\n".join(s) for s in secs)
        scene.write_bytes((out.replace("\n", "\r\n") if crlf else out).encode("utf-8"))
    return done, problems


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--client", type=Path, default=ROOT.parent / "client_master")
    ap.add_argument("--market", default="vn")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()
    client = args.client.resolve()
    lookup = SpriteSheetLookup()
    for d in [client / f"res_{args.market}/texture", client / "res/texture"]:
        for plist in sorted(d.rglob("*.plist")) if d.exists() else []:
            if plist.stem.endswith("-en") and plist.with_name(plist.stem[:-3] + f"-{args.market}.plist").exists():
                continue
            lookup.load_plist(str(plist))
    index = build_ui.build_file_index([ROOT / f"assets/markets/{args.market}", ROOT / "assets/common"])
    default = conv_mod.COCOS_DEFAULT_OUTLINE_SIZE
    n_scenes = n_labels = n_problems = 0
    try:
        for out, src in sorted(build_ui.layout_jobs(client, args.market)[0].items()):
            csd = parse_layout(str(src))
            if csd.root is None or not has_default_outline(csd.root) or not out.exists():
                continue
            new = label_outlines(convert(csd, out, lookup, index, default))
            old = label_outlines(convert(csd, out, lookup, index, 0))  # the old converter: a missing size -> 1
            changes = {k: (old[k], new[k]) for k in new if k in old and old[k] != new[k]}
            if not changes:
                continue
            done, problems = patch(out, changes, args.dry_run)
            rel = out.relative_to(ROOT).as_posix()
            if done:
                n_scenes += 1
                n_labels += len(done)
                print(rel, len(done), done)
            for p in problems:
                n_problems += 1
                print(f"  ! {rel}: {p}")
    finally:
        conv_mod.COCOS_DEFAULT_OUTLINE_SIZE = default
    print(f"{'would patch' if args.dry_run else 'patched'} {n_labels} labels in {n_scenes} scenes, {n_problems} problems")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

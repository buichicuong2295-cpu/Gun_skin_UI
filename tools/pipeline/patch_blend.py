"""Add the Cocos BlendFunc materials (csd2tscn TSCNConverter._blend_mode) to the existing layout scenes in place.

The scenes under scenes/content and scenes/ccs carry later fixes, so they are not regenerated wholesale: each layout
with a non-default Sprite BlendFunc is converted to a temporary file and only its CanvasItemMaterial sub_resource and
the nodes' `material = SubResource(...)` lines are copied into the existing scene (load_steps bumped). A node that
already has a material is left alone.

Usage: python tools/pipeline/patch_blend.py [--client ../client_master] [--market vn] [--dry-run]
"""

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/csd2tscn"))
sys.path.insert(0, str(ROOT / "tools/pipeline"))

import build_ui  # noqa: E402
from converter import TSCNConverter  # noqa: E402
from parser import parse_layout  # noqa: E402
from plist_parser import SpriteSheetLookup  # noqa: E402
from resources import ResourceRegistry  # noqa: E402

NODE_RE = re.compile(r'^\[node name="([^"]+)"(?:[^\]]*?parent="([^"]*)")?')


def has_blend(node) -> bool:
    bf = node.properties.get("BlendFunc")
    if node.ctype == "SpriteObjectData" and isinstance(bf, dict) and (bf.get("Src"), bf.get("Dst")) != ("1", "771"):
        return True
    return any(has_blend(c) for c in node.children)


def sections(text: str) -> list[list[str]]:
    out, cur = [], []
    for line in text.split("\n"):
        if line.startswith("[") and cur:
            out.append(cur)
            cur = []
        cur.append(line)
    out.append(cur)
    return out


def blend_info(text: str) -> tuple[dict[str, list[str]], dict[tuple[str, str], str]]:
    """generated scene -> ({material id: sub_resource lines}, {(node name, parent): material id})"""
    mats, nodes = {}, {}
    for sec in sections(text):
        m = re.match(r'^\[sub_resource type="CanvasItemMaterial" id="([^"]+)"\]', sec[0])
        if m:
            mats[m.group(1)] = [l for l in sec if l.strip()]
            continue
        m = NODE_RE.match(sec[0])
        if m:
            for l in sec[1:]:
                mm = re.match(r'^material = SubResource\("([^"]+)"\)$', l)
                if mm and mm.group(1) in mats:
                    nodes[(m.group(1), m.group(2) or "")] = mm.group(1)
    return mats, nodes


def patch(scene: Path, generated: str) -> list[str]:
    mats, nodes = blend_info(generated)
    if not nodes:
        return []
    text = scene.read_text(encoding="utf-8")
    secs = sections(text)
    taken = {m.group(1) for m in re.finditer(r'^\[sub_resource [^\]]*id="([^"]+)"', text, re.M)}
    rename = {}
    for mid in mats:
        new = mid
        while new in taken:
            new += "_b"
        rename[mid] = new
    used, done = set(), []
    for sec in secs:
        m = NODE_RE.match(sec[0])
        if not m:
            continue
        key = (m.group(1), m.group(2) or "")
        mid = nodes.get(key)
        if mid is None or any(l.startswith("material = ") for l in sec):
            continue
        end = len(sec)
        while end > 1 and not sec[end - 1].strip():
            end -= 1
        sec.insert(end, f'material = SubResource("{rename[mid]}")')
        used.add(mid)
        done.append(f"{key[1]}/{key[0]}" if key[1] else key[0])
    if not used:
        return []
    first_node = next(i for i, s in enumerate(secs) if s[0].startswith("[node "))
    block = []
    for mid in mats:
        if mid in used:
            block.append([f'[sub_resource type="CanvasItemMaterial" id="{rename[mid]}"]'] + mats[mid][1:] + [""])
    secs[first_node:first_node] = block
    out = "\n".join("\n".join(s) for s in secs)
    out = re.sub(r"^\[gd_scene load_steps=(\d+)", lambda m: f"[gd_scene load_steps={int(m.group(1)) + len(block)}",
                 out, count=1)
    scene.write_text(out, encoding="utf-8")
    return done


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
    for out, src in sorted(build_ui.layout_jobs(client, args.market)[0].items()):
        csd = parse_layout(str(src))
        if csd.root is None or not has_blend(csd.root) or not out.exists():
            continue
        conv = TSCNConverter(ResourceRegistry({}, output_root=ROOT, sprite_lookup=lookup, file_index=index))
        conv.ccs_codegen = "scenes/content" not in out.as_posix()
        generated = conv.convert(csd)
        rel = out.relative_to(ROOT).as_posix()
        if args.dry_run:
            print(rel, sorted(f"{p}/{n}" for n, p in blend_info(generated)[1]))
            continue
        done = patch(out, generated)
        if done:
            print(rel, done)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

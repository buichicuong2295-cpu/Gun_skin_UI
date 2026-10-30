"""Convert every runtime UI layout of client_master into Godot scenes (run after build_assets.py).

The Cocos client loads layouts from published Cocos Studio JSON, not from the .csd sources (which differ in
hundreds of places), so the JSON is the input:

    res/content/<x>.json, res_<mk>/content/<x>.json  -> scenes/content/<x>.tscn   (resource.js "content/<x>.json")
    tools/ccs/ccs/export/<rel>.json                   -> scenes/ccs/<rel>.tscn      (_ccs.* classes, ccs-parser input)
    tools/studiox/<folder>/<x>.json                   -> scenes/ccs/game/<folder>/<x>.tscn  (StudioX layouts: the
                                                         ccs-parser inputConfig.json entries with root tools/studiox;
                                                         they win over a stale export JSON / .csd of the same name)
    ProjectNode targets that were never published    -> scenes/ccs/<rel>.tscn      from tools/ccs/ccs/cocosstudio/<rel>.csd

Sprite frames resolve through the runtime plists (-> assets/**/frames/*.tres from build_assets.py); loose images and
fonts resolve by file name to their mirrored copy under assets/ (market first, then common).

Usage: python tools/pipeline/build_ui.py [--client ../client_master] [--market vn] [--only game/cheat/ui]
  --only <text>: convert only the layouts whose output path contains <text> (scripts/core/ccs.gd is still written
  from the whole job list), e.g. after a StudioX folder changed
"""

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/csd2tscn"))

from csd2tscn import convert_file  # noqa: E402
from plist_parser import SpriteSheetLookup  # noqa: E402
from resources import ResourceRegistry  # noqa: E402
from parser import is_studiox, normalize_studiox  # noqa: E402

LOOSE_EXT = {".png", ".jpg", ".ttf", ".fnt", ".otf"}


def build_file_index(asset_roots: list[Path]) -> dict[str, str]:
    """file name -> res:// path for loose images/fonts; earlier roots win (market before common)."""
    index: dict[str, str] = {}
    for root in asset_roots:
        if not root.exists():
            continue
        for p in root.rglob("*"):
            if p.suffix.lower() not in LOOSE_EXT or "frames" in p.parts:
                continue
            if p.suffix.lower() == ".png" and (p.parent / "frames" / p.stem).is_dir():
                continue  # repacked sprite-sheet atlas, frames are referenced through .tres
            index.setdefault(p.name, "res://" + p.relative_to(ROOT).as_posix())
    return index


def is_layout_json(p: Path) -> bool:
    try:
        data = json.loads(p.read_text(encoding="utf-8-sig"))
    except Exception:
        return False
    return isinstance(data, dict) and isinstance(data.get("Content"), dict) and "ObjectData" in (data["Content"].get("Content") or {})


def project_node_paths(p: Path) -> set[str]:
    out = set()

    def walk(o):
        if o.get("ctype") == "ProjectNodeObjectData":
            fd = o.get("FileData") or {}
            if fd.get("Type") != "Default" and fd.get("Path"):
                out.add(fd["Path"].replace("\\", "/"))
        for c in o.get("Children") or []:
            walk(c)

    if p.suffix == ".json":
        data = json.loads(p.read_text(encoding="utf-8-sig"))
        if is_studiox(data):
            normalize_studiox(data)  # ProjectNode paths get their "game/" prefix back
        walk(data["Content"]["Content"]["ObjectData"])
    else:
        import re
        out.update(m.replace("\\", "/") for m in re.findall(r'<FileData Type="Normal" Path="([^"]+\.csd)"', p.read_text(encoding="utf-8")))
    return out


def studiox_layouts(client: Path) -> list[tuple[Path, Path]]:
    """(StudioX json, scenes/ccs/game/<folder>/<name>.tscn) for the ccs-parser input folders rooted in tools/studiox
    (Parser.parseClasses reads the folder's own files, not sub-folders)."""
    cfg = client / "tools/ccs-parser/inputConfig.json"
    if not cfg.exists():
        return []
    out = []
    for e in json.loads(cfg.read_text(encoding="utf-8")).get("inputSubFolders", []):
        if not isinstance(e, dict) or e.get("ext") != ".json" or not e.get("root"):
            continue
        folder = client / e["root"] / e["folder"]
        for p in sorted(folder.glob("*.json")) if folder.is_dir() else []:
            try:
                data = json.loads(p.read_text(encoding="utf-8-sig"))
            except Exception:
                continue
            if is_studiox(data):
                out.append((p, ROOT / "scenes/ccs/game" / e["folder"] / (p.stem + ".tscn")))
    return out


def layout_jobs(client: Path, market: str) -> tuple[dict[Path, Path], list[str]]:
    """(output scene -> source layout, missing ProjectNode targets) for every runtime UI layout"""
    ccs = client / "tools/ccs/ccs"
    jobs: dict[Path, Path] = {}  # output -> source (later sources override: market content over common)
    for content in [client / "res/content", client / f"res_{market}/content"]:
        for p in sorted(content.rglob("*.json")):
            if is_layout_json(p):
                jobs[ROOT / "scenes/content" / p.relative_to(content).with_suffix(".tscn")] = p
    export = ccs / "export"
    for p in sorted(export.rglob("*.json")):
        if is_layout_json(p):
            jobs[ROOT / "scenes/ccs" / p.relative_to(export).with_suffix(".tscn")] = p

    # StudioX layouts (ccs-parser inputConfig.json: {"folder": ..., "root": "tools/studiox", "ext": ".json"}): the client's
    # _ccs classes are generated from them, so they replace the export JSON / .csd those layouts were moved from
    for p in studiox_layouts(client):
        jobs[p[1]] = p[0]

    # _ccs.* classes whose export JSON is not in the repo (ccs-parser ran on the dev machine): use the .csd source.
    # tools/pipeline notes: ~118 of them differ slightly from the generated src/game/_ccs/*.js -> check per screen.
    cocos = ccs / "cocosstudio"
    for p in sorted((cocos / "game").rglob("*.csd")):
        out = ROOT / "scenes/ccs" / p.relative_to(cocos).with_suffix(".tscn")
        if out not in jobs:
            jobs[out] = p

    # ProjectNode closure: published JSON if it exists, else the .csd source
    pending = list(jobs.values())
    seen = set(jobs.values())
    missing = []
    while pending:
        src = pending.pop()
        for ref in project_node_paths(src):
            stem = ref.rsplit(".", 1)[0]
            out = ROOT / "scenes/ccs" / (stem + ".tscn")
            if out in jobs:
                continue
            content_stem = stem[len("game/"):] if stem.startswith("game/") else stem
            cand = next((c for c in [export / (stem + ".json"), client / "res/content" / (content_stem + ".json"),
                                     ccs / "cocosstudio" / (stem + ".csd")] if c.exists()), None)
            if cand is None:
                missing.append(f"{ref} (from {src.relative_to(client)})")
                continue
            jobs[out] = cand
            if cand not in seen:
                seen.add(cand)
                pending.append(cand)
    dead = {line.strip() for line in (ROOT / "tools/pipeline/dead_layouts.txt").read_text(encoding="utf-8").splitlines()
            if line.strip() and not line.startswith("#")}
    jobs = {out: src for out, src in jobs.items() if out.relative_to(ROOT).as_posix() not in dead}
    return jobs, missing


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--client", type=Path, default=ROOT.parent / "client_master")
    ap.add_argument("--market", default="vn")
    ap.add_argument("--only", default="", help="convert only outputs whose path contains this text")
    args = ap.parse_args()
    client = args.client.resolve()

    lookup = SpriteSheetLookup()
    for d in [client / f"res_{args.market}/texture", client / "res/texture"]:
        if d.exists():
            n = 0
            for plist in sorted(d.rglob("*.plist")):
                # localized text sheets (text-0-en / text-0-vn ...): the client loads only the market language one
                # (res.sheet_text_0 -> text-0-<lang>); the English copy is the fallback when that one is missing
                if plist.stem.endswith("-en") and plist.with_name(plist.stem[:-3] + f"-{args.market}.plist").exists():
                    continue
                n += lookup.load_plist(str(plist))
            print(f"frames from {d}: {n}")
    index = build_file_index([ROOT / f"assets/markets/{args.market}", ROOT / "assets/common"])
    print(f"loose images/fonts indexed: {len(index)}")
    registry = ResourceRegistry({}, output_root=ROOT, sprite_lookup=lookup, file_index=index)

    # runtime lookup for ResMgr: sprite-frame name -> .tres, loose file name -> path (UIUtils.loadTexture by name)
    frames = {name: registry._get_tres_path(f, name) for name, f in lookup._frames.items()}
    frames = {k: v for k, v in frames.items() if (ROOT / v[len("res://"):]).exists()}
    out_index = ROOT / f"assets/markets/{args.market}/frame_index.json"
    out_index.write_text(json.dumps({"frames": frames, "files": index}, ensure_ascii=False, indent=0), encoding="utf-8")
    print(f"frame index: {len(frames)} frames, {len(index)} files -> {out_index.relative_to(ROOT)}")

    jobs, missing = layout_jobs(client, args.market)

    ok = failed = 0
    for out, src in sorted(jobs.items()):
        if args.only and args.only not in out.relative_to(ROOT).as_posix():
            continue
        try:
            convert_file(src, out, registry)
            ok += 1
        except Exception as e:  # report and continue: one broken layout must not stop the batch
            failed += 1
            print(f"  FAILED {src.relative_to(client)}: {type(e).__name__}: {e}")
    print(f"converted {ok} layouts ({failed} failed) -> scenes/content, scenes/ccs")

    # scripts/core/ccs.gd: Ccs.<ClassName> -> scenes/ccs path (JS _ccs.<ClassName>); first path wins on name clashes
    consts, dup = {}, []
    godot_classes = set((ROOT / "tools/pipeline/godot_classes.txt").read_text().split())
    for out in sorted(o for o in jobs if "scenes/ccs" in o.as_posix()):
        name = out.stem
        if not name.isidentifier():
            continue
        if name in godot_classes:  # e.g. _ccs.PopupMenu -> Ccs.PopupMenu_ (same rule as proto enums)
            name += "_"
        if name in consts:
            dup.append(name)
            continue
        consts[name] = "res://" + out.relative_to(ROOT).as_posix()
    lines = ["## Ccs — GENERATED by tools/pipeline/build_ui.py. Do not edit.",
             "## JS _ccs.<ClassName> / ccs layouts -> Ccs.<ClassName> (scene path under scenes/ccs);",
             "## names that are Godot classes get a trailing _ (Ccs.PopupMenu_, Ccs.Popup_).",
             "class_name Ccs", "extends RefCounted", ""]
    lines += [f'const {k} := "{v}"' for k, v in consts.items()]
    lines += ["", f"## {len(dup)} names used twice (first path kept): {', '.join(sorted(set(dup)))}", ""]
    (ROOT / "scripts/core/ccs.gd").write_text("\n".join(lines), encoding="utf-8")
    for m in sorted(set(missing)):
        print("  MISSING ProjectNode target:", m)
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())

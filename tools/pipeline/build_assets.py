"""Mirror client_master runtime resources into the Godot project (re-runnable, incremental).

    client_master/res/...        -> assets/common/...
    client_master/res_<mk>/...   -> assets/markets/<mk>/...

Per file kind:
  * sprite-sheet .plist + .png   -> repacked atlas + one AtlasTexture .tres per frame (tools/csd2tscn/plist2tres.py)
  * gzip-ASTC ".png"            -> lossless PNG from tools/texture-packer exports, else decoded with astcenc
  * spine .json (3.7/3.8)       -> .spine-json 4.2 (tools/convertSpine/spine_convert_3to4.py); .atlas/.png copied
  * everything else             -> copied as is (json, mp3, ttf, fnt, bin, particle plist, shaders...)

Nothing here is hand-edited: the output folders are gitignored and rebuilt from client_master.

Usage: python tools/pipeline/build_assets.py [--client ../client_master] [--market vn] [--only common|market]
"""

import argparse
import gzip
import json
import plistlib
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/csd2tscn"))
sys.path.insert(0, str(ROOT / "tools/convertSpine"))

import plist2tres  # noqa: E402
import spine_convert_3to4  # noqa: E402

SKIP_EXT = {".gitkeep", ".DS_Store"}
# files of the client that neither the JS client nor the port uses; event14, event29, pick luck and auto shoot:
# dropped features
SKIP_FILES = {"texture/particle/dragon_buff.plist", "texture/particle/Dragon_Buff.png",
              "texture/spine/mini-games/npc_loto.json",  # npc_loto: a spine 3.7 json without its atlas
              "texture/sheet/event/dice.plist", "texture/sheet/event/dice.png",  # event14 dice
              *(f"texture/spine/pickLuck/skeleton.{e}" for e in ["atlas", "json", "png"]),
              *(f"texture/particular/dynamic-update/{n}" for n in [
                  "event14_bgr_1.png", "event14_bgr_2.png", "event14_bgr_3.png", "event14_bgr_4.png",
                  "event14_bgr_5.png", "event_14_banner.png", "event_29_0_banner.png",
                  "auto_shoot_popup.png", "popup_auto_shoot_feature.png"])}


def is_layout(rel: Path) -> bool:
    """The Cocos Studio layouts (content/**/*.json, .csb): build_ui converts them from the client into
    scenes/content and scenes/ccs, nothing reads a copy under assets."""
    return rel.parts[0] == "content" and rel.suffix in (".json", ".csb")
# Cocos files whose extension Godot would try to import as its own format (shaders are ported by hand)
RENAME_EXT = {".material": ".material.cocos"}


def is_gzip(p: Path) -> bool:
    with open(p, "rb") as f:
        return f.read(2) == b"\x1f\x8b"


def is_sprite_sheet(plist: Path) -> bool:
    """TexturePacker sheet (frames + texture) vs particle plist."""
    try:
        with open(plist, "rb") as f:
            data = plistlib.load(f)
    except Exception:
        return False
    return isinstance(data, dict) and "frames" in data and plist.with_suffix(".png").exists()


def is_spine_json(p: Path) -> bool:
    if p.suffix != ".json" or not p.with_suffix(".atlas").exists():
        return False
    try:
        return spine_convert_3to4.is_spine_json(json.loads(p.read_text(encoding="utf-8")))
    except Exception:
        return False


def up_to_date(src: Path, dst: Path) -> bool:
    return dst.exists() and dst.stat().st_mtime >= src.stat().st_mtime


class Stats(dict):
    def add(self, key: str, n: int = 1) -> None:
        self[key] = self.get(key, 0) + n


BMFONT_CHANNELS = re.compile(r" (alphaChnl|redChnl|greenChnl|blueChnl)=\d+")


def copy_bmfont(src: Path, dst: Path) -> None:
    """Cocos ignores the BMFont channel keys and draws the page texture as RGBA. Godot follows them: with
    alphaChnl=1 (outline) / RGB=0 (glyph) it rebuilds the glyphs from one channel and the colours are lost
    (reward_coin / number_gold_gradient came out white). Without the keys Godot keeps the RGBA texture."""
    text = src.read_text(encoding="utf-8", errors="replace")
    dst.write_text(BMFONT_CHANNELS.sub("", text), encoding="utf-8", newline="")
    shutil.copystat(src, dst)


def mirror(src_root: Path, dst_root: Path, prefix: str, stats: Stats) -> None:
    files = [p for p in src_root.rglob("*") if p.is_file() and p.suffix not in SKIP_EXT]
    sheets = {p for p in files if p.suffix == ".plist" and p.relative_to(src_root).as_posix() not in SKIP_FILES
              and is_sprite_sheet(p)}
    sheet_pngs = {p.with_suffix(".png") for p in sheets}
    stamp_dir = ROOT / ".pipeline_cache" / prefix.replace("/", "_")

    for p in files:
        rel = p.relative_to(src_root)
        if is_layout(rel) or rel.as_posix() in SKIP_FILES:
            continue
        dst = dst_root / rel
        if p.suffix in RENAME_EXT:
            dst = dst.with_name(p.stem + RENAME_EXT[p.suffix])
        if p in sheets or p in sheet_pngs:
            continue
        if p.suffix == ".json" and is_spine_json(p):
            out = dst.with_suffix(".spine-json")
            if up_to_date(p, out):
                stats.add("spine (cached)")
                continue
            dst.parent.mkdir(parents=True, exist_ok=True)
            if spine_convert_3to4.process_file(str(p), str(dst)):
                stats.add("spine converted")
            else:  # already 4.x or unsupported: keep as .spine-json for the plugin
                shutil.copy2(p, out)
                stats.add("spine copied")
            continue
        if up_to_date(p, dst):
            stats.add("cached")
            continue
        dst.parent.mkdir(parents=True, exist_ok=True)
        if p.suffix == ".png" and is_gzip(p):
            img = plist2tres.open_atlas_image(p) if p.with_suffix(".plist").exists() else _decode_astc(p)
            if img is None:
                stats.add("FAILED gzip-astc")
                print(f"  FAILED {rel}: gzip-ASTC without source")
                continue
            img.save(dst)
            stats.add("png from gzip-astc")
            continue
        if p.suffix == ".fnt":
            copy_bmfont(p, dst)
            stats.add("bmfont")
            continue
        shutil.copy2(p, dst)
        stats.add("copied")

    # sprite sheets: repack only when the plist/png changed since the last run
    stamp_dir.mkdir(parents=True, exist_ok=True)
    for plist in sorted(sheets):
        stamp = stamp_dir / (str(plist.relative_to(src_root)).replace("/", "_").replace("\\", "_") + ".stamp")
        newest = max(plist.stat().st_mtime, plist.with_suffix(".png").stat().st_mtime)
        if stamp.exists() and stamp.stat().st_mtime >= newest:
            stats.add("sheet (cached)")
            continue
        n = plist2tres.repack_atlas(plist, ROOT, prefix, src_root)
        stats.add("sheet frames", n)
        stats.add("sheets")
        stamp.touch()


def _decode_astc(p: Path):
    """Lone gzip-ASTC image (no plist): same fallback chain as sheets."""
    fake_plist = p.with_suffix(".plist")
    if not fake_plist.exists():
        # open_atlas_image compares plists to pick a lossless source; without one only astcenc applies
        if plist2tres.ASTCENC is None:
            return None
        import subprocess
        import tempfile
        from PIL import Image
        with tempfile.TemporaryDirectory() as tmp:
            astc = Path(tmp) / "t.astc"
            out = Path(tmp) / "t.png"
            astc.write_bytes(gzip.decompress(p.read_bytes()))
            subprocess.run([str(plist2tres.ASTCENC), "-dl", str(astc), str(out)], check=True, capture_output=True)
            return Image.open(out).convert("RGBA")
    return plist2tres.open_atlas_image(p)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--client", type=Path, default=ROOT.parent / "client_master")
    ap.add_argument("--market", default="vn")
    ap.add_argument("--only", choices=["common", "market"])
    args = ap.parse_args()

    client = args.client.resolve()
    plist2tres.PNG_FALLBACK_DIRS.append(client / "tools/texture-packer")
    plist2tres.ASTCENC = client / "tools/astc/astcenc.exe"

    jobs = []
    if args.only in (None, "common"):
        jobs.append((client / "res", ROOT / "assets/common", "assets/common"))
    if args.only in (None, "market"):
        jobs.append((client / f"res_{args.market}", ROOT / f"assets/markets/{args.market}", f"assets/markets/{args.market}"))
    for src, dst, prefix in jobs:
        stats = Stats()
        print(f"== {src} -> {prefix}")
        mirror(src, dst, prefix, stats)
        print("   " + ", ".join(f"{k}: {v}" for k, v in sorted(stats.items())))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

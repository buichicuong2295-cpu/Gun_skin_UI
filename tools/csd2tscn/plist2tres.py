"""Convert .plist spritesheet files to Godot .tres AtlasTexture resources.

Reads atlas PNGs, extracts sprites (un-rotating as needed), repacks into
new atlas PNGs without rotation, and generates .tres AtlasTexture files.

Usage:
    python plist2tres.py --plist-dir ../res/art/spriteSheet
                         --plist-dir ../res/localize/art/spriteSheet
                         --output ../godot_bingo
                         --source-root ../res

Each sprite frame gets its own .tres file:
    Gold.png → resources/art/spriteSheet/frames/common/Gold.png.tres
"""

import argparse
from pathlib import Path

import gzip
import subprocess
import tempfile

from PIL import Image

from plist_parser import parse_plist, SpriteFrame


TRES_TEMPLATE = """\
[gd_resource type="AtlasTexture" load_steps=2 format=3]

[ext_resource type="Texture2D" path="{atlas_path}" id="1"]

[resource]
atlas = ExtResource("1")
region = Rect2({x}, {y}, {w}, {h})
"""


def _shelf_pack(sizes: list[tuple[int, int]], padding: int = 1) -> tuple[int, int, list[tuple[int, int]]]:
    """Simple shelf-packing algorithm. Returns (atlas_w, atlas_h, positions).

    sizes: list of (w, h) for each sprite
    Returns positions as list of (x, y) corresponding to each sprite.
    """
    if not sizes:
        return 0, 0, []

    # Sort by height descending for better packing, keep original indices
    indexed = sorted(enumerate(sizes), key=lambda x: -x[1][1])

    # Estimate atlas width: try to make roughly square
    total_area = sum(w * h for w, h in sizes)
    max_w = max(w for w, h in sizes)
    atlas_w = max(max_w + padding, int(total_area ** 0.5))
    # Round up to power-of-2 friendly size (multiple of 4)
    atlas_w = ((atlas_w + 3) // 4) * 4

    positions = [None] * len(sizes)
    shelf_y = 0
    shelf_h = 0
    cursor_x = 0

    for orig_idx, (w, h) in indexed:
        if cursor_x + w + padding > atlas_w:
            # New shelf
            shelf_y += shelf_h + padding
            shelf_h = 0
            cursor_x = 0
        positions[orig_idx] = (cursor_x, shelf_y)
        cursor_x += w + padding
        shelf_h = max(shelf_h, h)

    atlas_h = shelf_y + shelf_h
    # Round up height
    atlas_h = ((atlas_h + 3) // 4) * 4

    return atlas_w, atlas_h, positions


# ICA: some runtime sheets (res_<mk>/texture/sheet/*.png) are gzip-compressed ASTC with a .png name
# (client_master/tools/astc). Prefer the lossless TexturePacker export, else decode the ASTC with astcenc.
PNG_FALLBACK_DIRS: list[Path] = []
ASTCENC: Path | None = None


def _is_gzip(path: Path) -> bool:
    with open(path, "rb") as f:
        return f.read(2) == b"\x1f\x8b"


def open_atlas_image(png_path: Path) -> Image.Image | None:
    if not _is_gzip(png_path):
        return Image.open(png_path).convert("RGBA")
    plist_bytes = png_path.with_suffix(".plist").read_bytes()
    for d in PNG_FALLBACK_DIRS:
        for cand in d.glob(f"**/{png_path.name}"):
            cand_plist = cand.with_suffix(".plist")
            if not _is_gzip(cand) and cand_plist.exists() and cand_plist.read_bytes() == plist_bytes:
                print(f"  gzip-ASTC {png_path.name}: using lossless source {cand}")
                return Image.open(cand).convert("RGBA")
    if ASTCENC is None:
        print(f"  WARNING: {png_path.name} is gzip-ASTC and no source PNG / --astcenc given")
        return None
    with tempfile.TemporaryDirectory() as tmp:
        astc = Path(tmp) / "t.astc"
        out = Path(tmp) / "t.png"
        astc.write_bytes(gzip.decompress(png_path.read_bytes()))
        subprocess.run([str(ASTCENC), "-dl", str(astc), str(out)], check=True, capture_output=True)
        print(f"  gzip-ASTC {png_path.name}: decoded with astcenc (lossy)")
        return Image.open(out).convert("RGBA")


def repack_atlas(plist_path: Path, output_root: Path, res_prefix: str,
                 source_root: Path) -> int:
    """Repack one atlas: extract sprites, un-rotate, create new atlas + .tres files.

    Returns number of .tres files created.
    """
    frames = parse_plist(str(plist_path))
    if not frames:
        return 0

    atlas_png_path = plist_path.with_suffix(".png")
    if not atlas_png_path.exists():
        print(f"  WARNING: atlas PNG not found: {atlas_png_path}")
        return 0

    atlas_img = open_atlas_image(atlas_png_path)
    if atlas_img is None:
        return 0

    # Extract all sprites, un-rotating as needed
    sprite_names = list(frames.keys())
    sprite_images: list[Image.Image] = []

    for name in sprite_names:
        frame = frames[name]
        if frame.rotated:
            # In plist, rotated sprites: frame w/h are the ORIGINAL (un-rotated) size
            # but stored rotated 90° CW in the atlas, so atlas region is (x, y, h, w)
            region = atlas_img.crop((frame.x, frame.y, frame.x + frame.h, frame.y + frame.w))
            # Rotate back 90° CCW to get original orientation
            sprite = region.rotate(90, expand=True)
        else:
            sprite = atlas_img.crop((frame.x, frame.y, frame.x + frame.w, frame.y + frame.h))
        sprite_images.append(sprite)

    # Pack into new atlas
    sizes = [(img.width, img.height) for img in sprite_images]
    atlas_w, atlas_h, positions = _shelf_pack(sizes)

    new_atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    for img, (px, py) in zip(sprite_images, positions):
        new_atlas.paste(img, (px, py))

    # Save new atlas PNG
    try:
        rel = atlas_png_path.relative_to(source_root)
    except ValueError:
        rel = Path(atlas_png_path.name)

    new_atlas_path = output_root / res_prefix / rel
    new_atlas_path.parent.mkdir(parents=True, exist_ok=True)
    new_atlas.save(str(new_atlas_path), "PNG")

    atlas_godot_path = f"res://{res_prefix}/{rel.as_posix()}"

    # Generate .tres files
    plist_stem = plist_path.stem
    frames_dir = output_root / res_prefix / rel.parent / "frames" / plist_stem
    frames_dir.mkdir(parents=True, exist_ok=True)

    created = 0
    for i, name in enumerate(sprite_names):
        px, py = positions[i]
        w, h = sizes[i]
        frame = frames[name]

        tres_content = TRES_TEMPLATE.format(
            atlas_path=atlas_godot_path,
            x=px, y=py, w=w, h=h,
        )

        # Restore original size via margin when TexturePacker trimmed pixels
        src_w, src_h = frame.source_w, frame.source_h
        if src_w > 0 and src_h > 0 and (src_w != w or src_h != h):
            # plist offset = displacement of trimmed center from original center
            # Cocos Y-up → Godot Y-down: negate offset_y
            margin_left = (src_w - w) / 2 + frame.offset_x
            margin_top = (src_h - h) / 2 - frame.offset_y
            margin_extra_w = src_w - w
            margin_extra_h = src_h - h
            tres_content += (
                f"margin = Rect2({margin_left}, {margin_top}, "
                f"{margin_extra_w}, {margin_extra_h})\n"
            )

        tres_path = frames_dir / f"{name}.tres"
        tres_path.parent.mkdir(parents=True, exist_ok=True)  # ICA frame names may contain sub-folders
        tres_path.write_text(tres_content, encoding="utf-8")
        created += 1

    return created


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Convert .plist spritesheet files to Godot .tres AtlasTexture resources."
    )
    parser.add_argument("--plist-dir", type=Path, action="append", default=[],
                        help="Directory containing .plist files (can be specified multiple times).")
    parser.add_argument("--output", "-o", type=Path, required=True,
                        help="Output root directory (e.g. godot_bingo project root).")
    parser.add_argument("--res-prefix", type=str, default="resources",
                        help="Godot resource prefix (default: resources).")
    parser.add_argument("--source-root", type=Path, default=None,
                        help="Root of source resources for calculating relative paths.")
    parser.add_argument("--png-fallback-dir", type=Path, action="append", default=[],
                        help="Where to find lossless PNGs for gzip-ASTC sheets (e.g. client_master/tools/texture-packer).")
    parser.add_argument("--astcenc", type=Path, default=None,
                        help="astcenc executable to decode gzip-ASTC sheets when no lossless PNG exists.")
    args = parser.parse_args()
    PNG_FALLBACK_DIRS.extend(args.png_fallback_dir)
    global ASTCENC
    ASTCENC = args.astcenc

    if not args.plist_dir:
        print("At least one --plist-dir is required.")
        return 1

    total = 0
    for plist_dir in args.plist_dir:
        source_root = args.source_root or plist_dir.parent.parent.parent
        for plist_file in sorted(plist_dir.glob("**/*.plist")):
            count = repack_atlas(plist_file, args.output, args.res_prefix, source_root)
            print(f"{plist_file.name}: {count} .tres files")
            total += count

    print(f"\nTotal: {total} .tres files created")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())

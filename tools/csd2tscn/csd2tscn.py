"""CLI wrapper for converting Cocos Studio .csd files to Godot .tscn."""

import argparse
import shutil
from pathlib import Path

from parser import parse_layout
from resources import ResourceRegistry, load_path_map
from converter import TSCNConverter
from plist_parser import SpriteSheetLookup


def convert_file(input_path: Path, output_path: Path, registry: ResourceRegistry,
                  design_height: float = 1136.0) -> int:
    csd = parse_layout(str(input_path))
    converter = TSCNConverter(registry, design_height=design_height)
    # scenes/content/*: published layouts the client loads with ccs.load (no ccs-parser UserData rules)
    converter.ccs_codegen = "scenes/content" not in Path(output_path).as_posix()
    # Preserve script attachment from existing .tscn if present
    if output_path.exists():
        converter.set_existing_tscn(str(output_path))
    tscn_text = converter.convert(csd)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(tscn_text, encoding="utf-8")
    return registry.count()


def collect_files(folder: Path, recursive: bool,
                   ignore_folder_names: set[str] | None = None) -> list[Path]:
    if recursive:
        paths = sorted(folder.rglob("*"))
    else:
        paths = sorted(folder.iterdir())

    if not ignore_folder_names:
        return paths

    lowered = {name.lower() for name in ignore_folder_names}
    filtered: list[Path] = []
    for path in paths:
        rel_parts = path.relative_to(folder).parts
        parent_parts = rel_parts[:-1] if path.is_file() else rel_parts
        if any(part.lower() in lowered for part in parent_parts):
            continue
        filtered.append(path)
    return filtered


def copy_non_csd_files(input_folder: Path, output_folder: Path, recursive: bool,
                        ignore_folder: Path | None = None) -> int:
    copied = 0
    for path in collect_files(input_folder, recursive):
        if not path.is_file() or path.suffix.lower() == ".csd":
            continue
        if ignore_folder and (ignore_folder == path or ignore_folder in path.parents):
            continue

        dest_path = output_folder / path.relative_to(input_folder)
        dest_path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, dest_path)
        copied += 1
    return copied


def _find_resource_source(resource_root: Path, normalized_path: str, original_path: str) -> Path | None:
    candidates = [resource_root / p for p in [normalized_path, original_path]]

    if normalized_path.startswith("res/resources/"):
        candidates.extend([
            resource_root / normalized_path[4:],
            resource_root / normalized_path[13:],
        ])
    elif normalized_path.startswith("resources/"):
        candidates.extend([
            resource_root / normalized_path[10:],
            resource_root / f"res/{normalized_path}",
        ])
    elif normalized_path.startswith("res/"):
        candidates.extend([
            resource_root / normalized_path[4:],
            resource_root / f"resources/{normalized_path[4:]}",
            resource_root / f"resources/{normalized_path}",
        ])
    else:
        candidates.extend([
            resource_root / f"res/{normalized_path}",
            resource_root / f"resources/{normalized_path}",
        ])

    if original_path.startswith("res://"):
        trimmed = original_path[6:]
        candidates.append(resource_root / trimmed)
    elif original_path.startswith("res:/"):
        candidates.append(resource_root / original_path[5:])

    for candidate in candidates:
        if candidate.exists():
            return candidate
    return None


def copy_registered_resources(resource_root: Path, output_folder: Path, registry: ResourceRegistry) -> int:
    copied = 0
    for normalized_path, original_path, _, _, godot_path in registry.iter_resources():
        if not godot_path.startswith("res://"):
            continue

        dest_rel = Path(godot_path[len("res://"):])
        dest_path = output_folder / dest_rel
        if dest_path.exists():
            continue

        # For atlas PNGs, original_path is the godot path — try to resolve from resource_root
        source = _find_resource_source(resource_root, normalized_path, original_path)
        if source is None and godot_path.startswith("res://resources/"):
            # Try mapping res://resources/X → resource_root/res/X
            rel = godot_path[len("res://resources/"):]
            candidate = resource_root / "res" / rel
            if candidate.exists():
                source = candidate

        if source is None:
            continue

        dest_path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, dest_path)
        copied += 1
    return copied


def copy_res_folder_as_resources(resource_root: Path, output_folder: Path) -> int:
    source_res = resource_root / "res"
    if not source_res.exists() or not source_res.is_dir():
        return 0

    copied = 0
    dest_root = output_folder / "resources"
    for path in source_res.rglob("*"):
        if not path.is_file():
            continue
        relative_path = path.relative_to(source_res)
        dest_path = dest_root / relative_path
        dest_path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, dest_path)
        copied += 1
    return copied



def main() -> int:
    parser = argparse.ArgumentParser(
        description="Convert Cocos Studio .csd files into Godot .tscn scenes."
    )
    parser.add_argument("input", type=Path, help="Input .csd file or folder.")
    parser.add_argument("-o", "--output", type=Path, help="Output .tscn file or folder.")
    parser.add_argument("--recursive", action="store_true", help="Recursively convert .csd files in input folders.")
    parser.add_argument("--resource-root", type=Path, help="Optional root folder for source resources referenced by CSD paths.")
    parser.add_argument("--res-map", type=Path, help="Optional JSON file to remap CSD resource paths to Godot paths.")
    parser.add_argument("--window-width", type=int, default=640, help="Design viewport width (default: 640).")
    parser.add_argument("--window-height", type=int, default=1136, help="Design viewport height (default: 1136).")
    parser.add_argument("--plist-dir", type=Path, action="append", default=[],
                        help="Directory containing .plist spritesheet files (can be specified multiple times).")
    parser.add_argument("--ignore-folder-name", action="append", default=[],
                        help="Folder name (case-insensitive) to skip under input. Can be specified multiple times.")
    args = parser.parse_args()

    ignore_folder_names = set(args.ignore_folder_name) if args.ignore_folder_name else None

    if args.res_map:
        path_map = load_path_map(str(args.res_map))
    else:
        path_map = {}

    # Load spritesheet plists
    sprite_lookup = None
    if args.plist_dir:
        sprite_lookup = SpriteSheetLookup()
        for plist_dir in args.plist_dir:
            count = sprite_lookup.load_directory(str(plist_dir))
            print(f"Loaded {count} sprite frames from {plist_dir}")
        print(f"Total sprite frames: {len(sprite_lookup)}")

    output_root = args.output or (args.input if args.input.is_dir() else args.input.parent)
    registry = ResourceRegistry(path_map, output_root=output_root, sprite_lookup=sprite_lookup)

    if args.input.is_dir():
        files = [path for path in collect_files(args.input, args.recursive, ignore_folder_names)
                 if path.is_file() and path.suffix.lower() == ".csd"]
        if not files:
            print(f"No .csd files found in {args.input}")
            return 1

        if args.output and args.output.exists() and args.output.is_file():
            print("Output must be a directory when input is a folder.")
            return 1

        output_dir = args.output or args.input
        output_dir.mkdir(parents=True, exist_ok=True)
        scenes_dir = output_dir / "scenes"
        converted = 0
        for csd_path in files:
            rel_path = csd_path.relative_to(args.input).with_suffix(".tscn")
            out_path = scenes_dir / rel_path
            count = convert_file(csd_path, out_path, registry, design_height=float(args.window_height))
            print(f"Converted {csd_path} -> {out_path} ({count} resources)")
            converted += 1

        resource_root = args.resource_root or args.input
        copied = copy_registered_resources(resource_root, output_dir, registry)
        print(f"Finished converting {converted} files, copied {copied} resource files.")
        return 0

    if args.input.suffix.lower() != ".csd":
        print("Input file must have a .csd extension.")
        return 1

    output_path = args.output or args.input.with_suffix(".tscn")
    if output_path.exists() and output_path.is_dir():
        print("Output path must be a file when input is a file.")
        return 1

    count = convert_file(args.input, output_path, registry, design_height=float(args.window_height))
    print(f"Converted {args.input} -> {output_path} ({count} resources)")

    resource_root = args.resource_root or args.input.parent
    copied = copy_registered_resources(resource_root, output_path.parent, registry)
    if copied > 0:
        print(f"Copied {copied} resource files")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())

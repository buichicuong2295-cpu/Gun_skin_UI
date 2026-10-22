"""Resource path remapping and ExtResource registry for TSCN output."""

import json
import re
from pathlib import Path
from typing import Optional, NamedTuple

from plist_parser import SpriteSheetLookup, SpriteFrame


class AtlasInfo(NamedTuple):
    """Info needed to create an AtlasTexture sub_resource."""
    atlas_ext_id: int       # ExtResource ID of the atlas PNG
    region_x: int
    region_y: int
    region_w: int
    region_h: int
    rotated: bool


class ResourceRegistry:
    """Tracks external resources (textures, fonts) and assigns unique IDs."""

    def __init__(self, path_map: Optional[dict[str, str]] = None,
                 output_root: Optional[Path] = None,
                 sprite_lookup: Optional[SpriteSheetLookup] = None,
                 file_index: Optional[dict[str, str]] = None):
        self._resources: dict[str, tuple[int, str, str]] = {}  # normalized csd_path -> (id, type, original_path)
        self._next_id = 1
        self._path_map = path_map or {}
        self._output_root = output_root
        self._scene_paths: dict[str, str] = {}  # normalized csd_path → godot .tscn path
        self._sprite_lookup = sprite_lookup
        self._file_index = file_index or {}  # file name -> res:// path (loose runtime images, fonts)
        # Atlas texture tracking
        self._atlas_textures: dict[str, AtlasInfo] = {}  # normalized csd_path → AtlasInfo

    def _normalize_path(self, csd_path: str) -> str:
        """Normalize CSD resource path for registration and lookup."""
        path = csd_path.strip().replace("\\", "/")
        if path.startswith("res://"):
            path = path[6:]
        elif path.startswith("res:/"):
            path = path[5:]
        return path.lstrip("/")

    def remap_path(self, csd_path: str) -> Optional[str]:
        """Convert CSD resource path to Godot res:// path.

        Returns None for placeholder/default paths.
        """
        normalized = self._normalize_path(csd_path)
        if not normalized or normalized.startswith("Default/"):
            return None

        # Scene (.csd → .tscn) paths have their own mapping
        if normalized in self._scene_paths:
            return self._scene_paths[normalized]

        # ICA: loose images / fonts resolve by file name to the runtime copy mirrored under assets/
        # (tools/pipeline/build_assets.py), like Cocos resolving them through its search paths.
        indexed = self._file_index.get(normalized.rsplit("/", 1)[-1])
        if indexed:
            return indexed

        # Apply custom path mappings
        for prefix, replacement in self._path_map.items():
            if normalized.startswith(prefix):
                return replacement + normalized[len(prefix):]

        # Always map into res://resources/
        if normalized.startswith("res/resources/"):
            return "res://" + normalized[4:]  # strip "res/" → "resources/..."

        if normalized.startswith("resources/"):
            return "res://" + normalized  # already "resources/..."

        if normalized.startswith("res/"):
            return "res://resources/" + normalized[4:]  # strip "res/" → "resources/..."

        return "res://resources/" + normalized

    def _remap_atlas_path(self, atlas_png_path: str) -> str:
        """Convert atlas PNG filesystem path to Godot res:// path."""
        path = atlas_png_path.replace("\\", "/")
        # Strip leading ../
        while path.startswith("../"):
            path = path[3:]
        # ICA layout: <client_master>/res/... -> assets/common/..., <client_master>/res_<mk>/... -> assets/markets/<mk>/...
        m = re.search(r"/res(?:_([a-z]+))?/(.*)$", path)
        if m:
            return ("res://assets/markets/%s/%s" % (m.group(1), m.group(2))) if m.group(1) else "res://assets/common/" + m.group(2)
        # Handle absolute paths: find "res/" segment
        # e.g. D:/project/bingo/client/res/art/spriteSheet/common.png
        res_idx = path.find("/res/")
        if res_idx >= 0:
            path = path[res_idx + 1:]  # → res/art/spriteSheet/common.png
        # Now it's like res/art/spriteSheet/common.png
        if path.startswith("res/"):
            return "res://resources/" + path[4:]
        return "res://resources/" + path

    def _get_tres_path(self, frame: SpriteFrame, sprite_filename: str) -> str:
        """Get the .tres file path for a sprite in an atlas.

        Pattern: res://resources/{atlas_dir}/frames/{plist_stem}/{sprite_name}.tres
        """
        atlas_godot = self._remap_atlas_path(frame.atlas_png)
        # res://resources/art/spriteSheet/common.png → res://resources/art/spriteSheet
        atlas_dir = atlas_godot.rsplit("/", 1)[0]
        # atlas PNG stem = plist stem (common.png → common)
        plist_stem = atlas_godot.rsplit("/", 1)[1].rsplit(".", 1)[0]
        return f"{atlas_dir}/frames/{plist_stem}/{sprite_filename}.tres"

    def register_texture(self, csd_path: str, local: bool = False) -> Optional[int]:
        """Register a texture resource. Returns resource ID or None if skip.

        If sprite_lookup is available and the sprite is found in an atlas,
        registers the .tres AtlasTexture file as ext_resource.
        local: ccs-parser UserData "LocalTexture" (UIUtils.setImageTexture(img, file, true)): the loose image file even
        when an atlas has a frame of that name (rating.png is both a loose file and a login.plist frame).
        """
        if local:
            normalized = self._normalize_path(csd_path)
            key = normalized + "#local"
            if key in self._resources:
                return self._resources[key][0]
            loose = self._file_index.get(normalized.rsplit("/", 1)[-1])
            if not loose:
                return self.register_texture(csd_path)
            rid = self._next_id
            self._next_id += 1
            self._resources[key] = (rid, "Texture2D", loose)
            self._scene_paths[key] = loose
            return rid
        normalized = self._normalize_path(csd_path)
        godot_path = self.remap_path(normalized)
        if godot_path is None:
            return None

        # Already registered?
        if normalized in self._resources:
            return self._resources[normalized][0]

        # Check if this sprite is in an atlas → reference .tres file
        if self._sprite_lookup is not None:
            # ICA: TexturePacker sources (asset/sprite-sheets/<sheet>/<frame>) — the frame name keeps its folders
            # ("board_frame/mls_tab_gift_2.png"), so try that before the bare file name
            frame = None
            m = re.match(r"(?:.*/)?sprite-sheets/[^/]+/(.+)$", normalized)
            if m:
                sprite_filename = m.group(1)
                frame = self._sprite_lookup.find(sprite_filename)
            # plist sub-images keep their folders too ("endless-boss-lobby/ava_frame_power.png")
            if frame is None and "/" in normalized:
                sprite_filename = normalized
                frame = self._sprite_lookup.find(sprite_filename)
            if frame is None:
                sprite_filename = normalized.split("/")[-1]
                frame = self._sprite_lookup.find(sprite_filename)
            if frame is not None:
                tres_path = self._get_tres_path(frame, sprite_filename)
                rid = self._next_id
                self._next_id += 1
                self._resources[normalized] = (rid, "Texture2D", tres_path)
                # Bypass _resource_exists check
                self._scene_paths[normalized] = tres_path
                return rid

        # No atlas match — register as individual Texture2D
        rid = self._next_id
        self._next_id += 1
        self._resources[normalized] = (rid, "Texture2D", csd_path.strip())
        return rid

    def texture_size(self, csd_path: str) -> Optional[tuple[int, int]]:
        """The source size (px) of a layout texture: its atlas frame's sourceSize, or the loose PNG's header.
        None when unknown (Scale9Origin* insets need it: the right / bottom insets are size - origin - width)."""
        normalized = self._normalize_path(csd_path)
        if not normalized:
            return None
        if self._sprite_lookup is not None:
            names = []
            m = re.match(r"(?:.*/)?sprite-sheets/[^/]+/(.+)$", normalized)
            if m:
                names.append(m.group(1))
            if "/" in normalized:
                names.append(normalized)
            names.append(normalized.split("/")[-1])
            for nm in names:
                frame = self._sprite_lookup.find(nm)
                if frame is not None:
                    return (frame.source_w, frame.source_h)
        godot_path = self._file_index.get(normalized.rsplit("/", 1)[-1])
        if godot_path and godot_path.startswith("res://") and self._output_root is not None:
            p = Path(self._output_root) / godot_path[len("res://"):]
            try:
                with open(p, "rb") as f:
                    head = f.read(24)
                if head[:8] == b"\x89PNG\r\n\x1a\n":
                    return (int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big"))
            except OSError:
                return None
        return None

    def register_scene(self, csd_path: str) -> Optional[int]:
        """Register a scene (.csd → .tscn) resource. Returns resource ID or None."""
        normalized = self._normalize_path(csd_path)
        if not normalized:
            return None

        if normalized in self._resources:
            return self._resources[normalized][0]

        # ICA: ProjectNode paths are relative to the Cocos Studio project (game/foo/Bar.csd or the published
        # game/foo/Bar.json) -> res://scenes/ccs/game/foo/Bar.tscn (tools/pipeline/build_ui.py writes them there)
        tscn_path = normalized.rsplit(".", 1)[0] + ".tscn"
        godot_path = "res://scenes/ccs/" + tscn_path

        rid = self._next_id
        self._next_id += 1
        self._resources[normalized] = (rid, "PackedScene", csd_path.strip())
        # Store the godot_path override for .csd → .tscn
        self._scene_paths[normalized] = godot_path
        return rid

    def register_font(self, csd_path: str) -> Optional[int]:
        """Register a font resource. Returns resource ID or None if skip."""
        normalized = self._normalize_path(csd_path)
        godot_path = self.remap_path(normalized)
        if godot_path is None:
            return None

        if normalized in self._resources:
            return self._resources[normalized][0]

        rid = self._next_id
        self._next_id += 1
        self._resources[normalized] = (rid, "FontFile", csd_path.strip())
        return rid

    def get_id(self, csd_path: str, local: bool = False) -> Optional[int]:
        """Get the resource ID for a previously registered path (local: the LocalTexture loose file).

        Returns None if the resource file does not exist on disk.
        """
        if local and (self._normalize_path(csd_path) + "#local") in self._resources:
            return self._resources[self._normalize_path(csd_path) + "#local"][0]
        normalized = self._normalize_path(csd_path)
        if normalized in self._resources:
            rtype = self._resources[normalized][1]
            # Scene/Script/.tres references always valid
            if normalized in self._scene_paths or rtype == "Script":
                return self._resources[normalized][0]
            godot_path = self.remap_path(normalized)
            if godot_path is not None and self._resource_exists(godot_path):
                return self._resources[normalized][0]
        return None

    def iter_resources(self):
        """Iterate over copyable resources as (normalized_path, original_path, id, type, godot_path).

        Skips Scripts and .tres references (handled separately).
        """
        for normalized_path, (rid, rtype, original_path) in self._resources.items():
            if rtype == "Script":
                continue
            godot_path = self.remap_path(normalized_path)
            # For atlas PNGs registered with godot path as key
            if godot_path is None and normalized_path.startswith("res://"):
                godot_path = normalized_path
            if godot_path is None:
                continue
            # Skip .tres references (created by plist2tres)
            if godot_path.endswith(".tres"):
                continue
            yield normalized_path, original_path, rid, rtype, godot_path

    def _resource_exists(self, godot_path: str) -> bool:
        """Check if a resource file exists on disk relative to output_root."""
        if self._output_root is None:
            return True  # no output root set, assume exists
        if not godot_path.startswith("res://"):
            return True
        rel = godot_path[len("res://"):]
        root = self._find_project_root()
        return (root / rel).exists()

    def _find_project_root(self) -> Path:
        """Find Godot project root by walking up from output_root looking for project.godot."""
        root = self._output_root
        if root.is_file() or root.suffix:
            root = root.parent
        # Walk up to find project.godot
        candidate = root
        for _ in range(10):
            if (candidate / "project.godot").exists():
                return candidate
            parent = candidate.parent
            if parent == candidate:
                break
            candidate = parent
        return root  # fallback to original

    def get_all(self) -> list[tuple[int, str, str]]:
        """Return all ext_resources as (id, type, path) sorted by id.

        Skips atlas sprites (they become sub_resources) and resources
        whose files do not exist on disk.
        """
        result = []
        for normalized_path, (rid, rtype, _) in self._resources.items():
            if rtype in ("_AtlasSprite", "Script"):
                continue  # Atlas sprites are sub_resources; scripts are handled separately
            godot_path = self.remap_path(normalized_path)
            # For atlas PNGs registered with godot path as key
            if godot_path is None and normalized_path.startswith("res://"):
                godot_path = normalized_path
            if godot_path is None:
                continue
            # Scene references always included
            if normalized_path in self._scene_paths or self._resource_exists(godot_path):
                result.append((rid, rtype, godot_path))
        result.sort(key=lambda x: x[0])
        return result

    def count(self) -> int:
        return len(self._resources)

    def register_script(self, path: str, uid: str = "") -> int:
        """Register a script resource. Returns resource ID."""
        normalized = self._normalize_path(path)
        if normalized in self._resources:
            return self._resources[normalized][0]
        rid = self._next_id
        self._next_id += 1
        self._resources[normalized] = (rid, "Script", path)
        return rid



def load_path_map(filepath: str) -> dict[str, str]:
    """Load custom path mapping from JSON file."""
    with open(filepath, "r") as f:
        return json.load(f)

"""Parse Cocos2d .plist spritesheet files and build a sprite frame lookup."""

import plistlib
import re
from pathlib import Path
from typing import NamedTuple


class SpriteFrame(NamedTuple):
    atlas_png: str       # Path to atlas PNG (relative, same dir as plist)
    x: int
    y: int
    w: int               # Width (before rotation swap)
    h: int               # Height (before rotation swap)
    rotated: bool
    offset_x: float
    offset_y: float
    source_w: int        # Original source size width
    source_h: int        # Original source size height


def _parse_rect(s: str) -> tuple[int, int, int, int]:
    """Parse Cocos rect string '{{x,y},{w,h}}' → (x, y, w, h)."""
    nums = [int(n) for n in re.findall(r'-?\d+', s)]
    if len(nums) >= 4:
        return nums[0], nums[1], nums[2], nums[3]
    return 0, 0, 0, 0


def _parse_point(s: str) -> tuple[float, float]:
    """Parse Cocos point string '{x,y}' → (x, y)."""
    nums = [float(n) for n in re.findall(r'-?[\d.]+', s)]
    if len(nums) >= 2:
        return nums[0], nums[1]
    return 0.0, 0.0


def _parse_size(s: str) -> tuple[int, int]:
    """Parse Cocos size string '{w,h}' → (w, h)."""
    nums = [int(float(n)) for n in re.findall(r'-?[\d.]+', s)]
    if len(nums) >= 2:
        return nums[0], nums[1]
    return 0, 0


def parse_plist(plist_path: str) -> dict[str, SpriteFrame]:
    """Parse a .plist file and return dict of frame_name → SpriteFrame."""
    path = Path(plist_path)
    with open(path, 'rb') as f:
        data = plistlib.load(f)

    # Atlas PNG is same name as plist but .png
    atlas_png = str(path.with_suffix('.png'))

    frames_dict = data.get('frames', {})
    result = {}

    for frame_name, frame_data in frames_dict.items():
        frame_str = frame_data.get('frame', '{{0,0},{0,0}}')
        x, y, w, h = _parse_rect(frame_str)

        rotated = frame_data.get('rotated', False)

        offset_str = frame_data.get('offset', '{0,0}')
        offset_x, offset_y = _parse_point(offset_str)

        source_str = frame_data.get('sourceSize', '{0,0}')
        source_w, source_h = _parse_size(source_str)

        result[frame_name] = SpriteFrame(
            atlas_png=atlas_png,
            x=x, y=y, w=w, h=h,
            rotated=rotated,
            offset_x=offset_x, offset_y=offset_y,
            source_w=source_w, source_h=source_h,
        )

    return result


class SpriteSheetLookup:
    """Lookup table: sprite filename → SpriteFrame across all loaded plists."""

    def __init__(self):
        self._frames: dict[str, SpriteFrame] = {}
        self._loaded_plists: list[str] = []

    def load_plist(self, plist_path: str) -> int:
        """Load a plist file. Returns number of frames added."""
        frames = parse_plist(plist_path)
        count = 0
        for name, frame in frames.items():
            if name not in self._frames:
                self._frames[name] = frame
                count += 1
        self._loaded_plists.append(plist_path)
        return count

    def load_directory(self, directory: str, recursive: bool = True) -> int:
        """Load all .plist files in a directory. Returns total frames added."""
        total = 0
        path = Path(directory)
        pattern = '**/*.plist' if recursive else '*.plist'
        for plist_file in sorted(path.glob(pattern)):
            total += self.load_plist(str(plist_file))
        return total

    def find(self, sprite_filename: str) -> SpriteFrame | None:
        """Look up a sprite by its filename (e.g. 'Gold.png')."""
        return self._frames.get(sprite_filename)

    def __len__(self) -> int:
        return len(self._frames)

    def __contains__(self, sprite_filename: str) -> bool:
        return sprite_filename in self._frames

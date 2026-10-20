"""CSD node definitions and ctype → Godot node mapping."""

from dataclasses import dataclass, field
from typing import Optional


@dataclass
class CSDNode:
    name: str = ""
    ctype: str = ""
    tag: int = 0
    action_tag: int = 0
    size: tuple[float, float] = (0.0, 0.0)
    position: tuple[float, float] = (0.0, 0.0)
    pre_position: tuple[float, float] = (0.0, 0.0)
    pre_size: tuple[float, float] = (0.0, 0.0)
    anchor: tuple[float, float] = (0.5, 0.5)
    scale: tuple[float, float] = (1.0, 1.0)
    rotation: float = 0.0
    rotation_skew_y: float = 0.0  # CSD RotationSkewY — equals rotation when no skew applied
    color: tuple[int, int, int, int] = (255, 255, 255, 255)  # R, G, B, A (CColor tint)
    opacity: int = 255  # node-level Alpha attribute (0-255), separate from CColor tint
    visible: bool = True
    flip_x: bool = False
    flip_y: bool = False
    percent_x: bool = False  # PositionPercentXEnabled
    percent_y: bool = False  # PositionPercentYEnabled
    percent_w: bool = False  # PercentWidthEnabled
    percent_h: bool = False  # PercentHeightEnabled
    properties: dict = field(default_factory=dict)
    children: list["CSDNode"] = field(default_factory=list)


@dataclass
class CSDKeyframe:
    frame_index: int = 0
    values: dict = field(default_factory=dict)  # X,Y or Value
    easing_type: int = 0


@dataclass
class CSDTimeline:
    action_tag: int = 0
    property: str = ""  # "Position", "Scale", "Alpha", "VisibleForFrame", "RotationSkew"
    keyframes: list[CSDKeyframe] = field(default_factory=list)


@dataclass
class CSDAnimation:
    duration: int = 0
    speed: float = 1.0
    timelines: list[CSDTimeline] = field(default_factory=list)


@dataclass
class CSDFile:
    name: str = ""
    file_type: str = ""  # "Node", "Layer", "Scene"
    root: Optional[CSDNode] = None
    animation: Optional[CSDAnimation] = None
    # named clips (AnimationList / AnimationInfo): (name, start_frame, end_frame), played by code with play(name)
    animation_list: list[tuple[str, int, int]] = field(default_factory=list)


# CSD ctype → Godot node type
# For ImageViewObjectData, check Scale9Enable at runtime
CTYPE_TO_GODOT: dict[str, str] = {
    "GameNodeObjectData": "Control",
    "GameLayerObjectData": "Control",
    "SingleNodeObjectData": "Control",
    "ImageViewObjectData": "TextureRect",  # or NinePatchRect if Scale9
    "TextObjectData": "Label",
    "ButtonObjectData": "TextureButton",
    "PanelObjectData": "Panel",
    "ScrollViewObjectData": "ScrollContainer",
    "LoadingBarObjectData": "TextureProgressBar",
    "SpriteObjectData": "Sprite2D",
    "CheckBoxObjectData": "CheckBox",
    "ProjectNodeObjectData": "Control",  # scene instance
}


def godot_type_for(node: CSDNode) -> str:
    """Determine the Godot node type for a CSD node."""
    ctype = node.ctype

    if ctype == "ImageViewObjectData":
        if node.properties.get("Scale9Enable") == "True":
            return "NinePatchRect"
        return "TextureRect"

    if ctype == "ButtonObjectData":
        if node.properties.get("Scale9Enable") == "True":
            return "Button"
        return "TextureButton"

    return CTYPE_TO_GODOT.get(ctype, "Control")

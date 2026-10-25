"""Parse CSD (Cocos Studio Design) XML files into intermediate node tree."""

import json
import re
import xml.etree.ElementTree as ET
from nodes import CSDNode, CSDKeyframe, CSDTimeline, CSDAnimation, CSDFile


def _float(val: str, default: float = 0.0) -> float:
    try:
        return float(val)
    except (ValueError, TypeError):
        return default


def _int(val: str, default: int = 0) -> int:
    try:
        return int(val)
    except (ValueError, TypeError):
        return default


def _parse_node(elem: ET.Element) -> CSDNode:
    """Parse an ObjectData or AbstractNodeData element into a CSDNode."""
    node = CSDNode()
    node.name = elem.get("Name", "")
    node.ctype = elem.get("ctype", "")
    node.tag = _int(elem.get("Tag"))
    node.action_tag = _int(elem.get("ActionTag"))
    node.visible = (
        elem.get("Visible", "True") != "False"
        and elem.get("VisibleForFrame", "True") != "False"
    )
    node.flip_x = elem.get("FlipX", "False") == "True"
    node.flip_y = elem.get("FlipY", "False") == "True"
    node.opacity = _int(elem.get("Alpha"), 255)
    node.percent_x = elem.get("PositionPercentXEnabled", "False") == "True"
    node.percent_y = elem.get("PositionPercentYEnabled", "False") == "True"
    node.percent_w = (
        elem.get("PercentWidthEnabled", "False") == "True"
        or elem.get("PercentWidthEnable", "False") == "True"
    )
    node.percent_h = (
        elem.get("PercentHeightEnabled", "False") == "True"
        or elem.get("PercentHeightEnable", "False") == "True"
    )

    # Store all raw attributes for type-specific processing
    props = dict(elem.attrib)
    node.properties = props

    # Size
    size_elem = elem.find("Size")
    if size_elem is not None:
        node.size = (_float(size_elem.get("X")), _float(size_elem.get("Y")))

    # Position
    pos_elem = elem.find("Position")
    if pos_elem is not None:
        node.position = (_float(pos_elem.get("X")), _float(pos_elem.get("Y")))

    # PrePosition (relative 0-1)
    pre_pos = elem.find("PrePosition")
    if pre_pos is not None:
        node.pre_position = (_float(pre_pos.get("X")), _float(pre_pos.get("Y")))

    # PreSize (relative 0-1)
    pre_size = elem.find("PreSize")
    if pre_size is not None:
        node.pre_size = (_float(pre_size.get("X")), _float(pre_size.get("Y")))

    # AnchorPoint
    anchor = elem.find("AnchorPoint")
    if anchor is not None:
        node.anchor = (_float(anchor.get("ScaleX")), _float(anchor.get("ScaleY")))

    # Scale
    scale = elem.find("Scale")
    if scale is not None:
        node.scale = (_float(scale.get("ScaleX"), 1.0), _float(scale.get("ScaleY"), 1.0))

    # Color
    color = elem.find("CColor")
    if color is not None:
        node.color = (
            _int(color.get("R"), 255),
            _int(color.get("G"), 255),
            _int(color.get("B"), 255),
            _int(color.get("A"), 255),
        )

    # Type-specific sub-elements stored in properties
    for sub_tag in [
        "FileData", "NormalFileData", "PressedFileData", "DisabledFileData",
        "BackGroundFileData", "BackGroundSelectedFileData", "FrontCrossFileData",
        "BackGroundDisabledFileData", "FrontCrossDisabledFileData",
        "ImageFileData", "FontResource", "TextColor", "OutlineColor",
        "ShadowColor", "SingleColor", "FirstColor", "EndColor",
        "InnerNodeSize", "ColorVector", "Percent", "Direction", "Scale9Enable", "BlendFunc",
    ]:
        sub = elem.find(sub_tag)
        if sub is not None:
            node.properties[sub_tag] = dict(sub.attrib)

    # Text content sub-elements
    label_text = elem.find("LabelText")
    if label_text is not None and label_text.text is not None:
        node.properties["LabelText"] = label_text.text

    # Rotation — Cocos Studio stores rotation+skew baked into (RotationSkewX, RotationSkewY):
    # RotationSkewX = rotation + skewY, RotationSkewY = rotation + skewX.
    # When equal → pure rotation. When different → skew is present.
    # Missing attribute defaults to 0 (Cocos Studio only exports it when non-zero).
    node.rotation = _float(elem.get("RotationSkewX"))
    node.rotation_skew_y = _float(elem.get("RotationSkewY"))

    # Children
    children_elem = elem.find("Children")
    if children_elem is not None:
        for child in children_elem.findall("AbstractNodeData"):
            if not _is_fake(child):
                node.children.append(_parse_node(child))

    return node


def _is_fake(elem: ET.Element) -> bool:
    """Designer-only preview nodes, dropped like tools/csdreader (and ccs-parser's "Fake" class):
    FrameEvent contains "Fake", name contains "fake", or an image/sprite file under /_fake/."""
    if "Fake" in (elem.get("FrameEvent") or ""):
        return True
    if "fake" in (elem.get("Name") or "").lower():
        return True
    if elem.get("ctype") in ("ImageViewObjectData", "SpriteObjectData"):
        fd = elem.find("FileData")
        if fd is not None and "/_fake/" in (fd.get("Path") or ""):
            return True
    return False


def _parse_animation(anim_elem: ET.Element) -> CSDAnimation:
    """Parse an Animation element."""
    anim = CSDAnimation()
    anim.duration = _int(anim_elem.get("Duration"))
    anim.speed = _float(anim_elem.get("Speed"), 1.0)
    anim.loop = anim_elem.get("Loop", "False") == "True"

    for tl_elem in anim_elem.findall("Timeline"):
        timeline = CSDTimeline()
        timeline.action_tag = _int(tl_elem.get("ActionTag"))
        timeline.property = tl_elem.get("Property", "")

        for frame_elem in tl_elem:
            if frame_elem.tag == "Timeline":
                continue
            kf = CSDKeyframe()
            kf.frame_index = _int(frame_elem.get("FrameIndex"))

            easing = frame_elem.find("EasingData")
            if easing is not None:
                kf.easing_type = _int(easing.get("Type"))

            if frame_elem.tag == "PointFrame":
                kf.values = {"X": _float(frame_elem.get("X")), "Y": _float(frame_elem.get("Y"))}
            elif frame_elem.tag == "ScaleFrame":
                kf.values = {"X": _float(frame_elem.get("X")), "Y": _float(frame_elem.get("Y"))}
            elif frame_elem.tag == "IntFrame":
                kf.values = {"Value": _int(frame_elem.get("Value"))}
            elif frame_elem.tag == "BoolFrame":
                kf.values = {"Value": frame_elem.get("Value", "True") == "True"}
            elif frame_elem.tag == "ColorFrame":
                c = frame_elem.find("Color")
                get = (lambda k: _int(c.get(k), 255)) if c is not None else (lambda k: 255)
                kf.values = {"R": get("R"), "G": get("G"), "B": get("B")}

            timeline.keyframes.append(kf)

        anim.timelines.append(timeline)

    return anim


def parse_csd(filepath: str) -> CSDFile:
    """Parse a .csd file and return a CSDFile."""
    tree = ET.parse(filepath)
    root = tree.getroot()

    csd = CSDFile()

    # PropertyGroup
    prop_group = root.find("PropertyGroup")
    if prop_group is not None:
        csd.name = prop_group.get("Name", "")
        csd.file_type = prop_group.get("Type", "Node")

    # Content → Content → ObjectData
    content = root.find("Content")
    if content is not None:
        inner = content.find("Content")
        if inner is not None:
            # Animation
            anim_elem = inner.find("Animation")
            if anim_elem is not None:
                anim = _parse_animation(anim_elem)
                if anim.duration > 0:
                    csd.animation = anim

            anim_list = inner.find("AnimationList")
            if anim_list is not None:
                for info in anim_list.findall("AnimationInfo"):
                    csd.animation_list.append(
                        (info.get("Name", ""), _int(info.get("StartIndex")), _int(info.get("EndIndex"))))

            # ObjectData (root node)
            obj = inner.find("ObjectData")
            if obj is not None:
                csd.root = _parse_node(obj)

    return csd


# ──────────────────────── Cocos Studio published JSON (.json) ────────────────────────
# ICA runtime loads layouts from published JSON (res/content/**, tools/ccs/ccs/export/**), which can differ from the
# .csd sources. The JSON is the same tree as the XML (same keys, defaults omitted the same way), so it is rebuilt as an
# XML element tree and parsed by the code above.

# JSON frame ctype -> csd XML frame tag
_FRAME_TAGS = {
    "PointFrameData": "PointFrame", "ScaleValueFrameData": "ScaleFrame", "IntFrameData": "IntFrame",
    "BoolFrameData": "BoolFrame", "ColorFrameData": "ColorFrame", "TextureFrameData": "TextureFrame",
    "BlendFuncFrameData": "BlendFuncFrame", "EventFrameData": "EventFrame",
    "InnerActionFrameData": "InnerActionFrame",
}


# root ObjectData ctype in published JSON -> csd name
_ROOT_CTYPES = {"SingleNodeObjectData": "GameNodeObjectData", "LayerObjectData": "GameLayerObjectData"}
# JSON omits colour channels equal to 255 (an empty dict is white); csd always writes A,R,G,B
_COLOR_KEYS = {"CColor", "TextColor", "OutlineColor", "ShadowColor", "SingleColor", "FirstColor", "EndColor"}


def _xml_value(v) -> str:
    if isinstance(v, bool):
        return "True" if v else "False"
    return str(v)


def _json_to_elem(tag: str, obj: dict) -> ET.Element:
    """ObjectData / AbstractNodeData dict -> XML element (scalars = attributes, dicts = sub-elements)."""
    elem = ET.Element(tag)
    for k, v in obj.items():
        if k == "Children":
            children = ET.SubElement(elem, "Children")
            for c in v or []:
                children.append(_json_to_elem("AbstractNodeData", c))
        elif isinstance(v, dict):
            sub = ET.SubElement(elem, k)
            if k in _COLOR_KEYS:
                v = {"A": 255, "R": 255, "G": 255, "B": 255, **v}
            for sk, sv in v.items():
                if not isinstance(sv, (dict, list)):
                    sub.set(sk, _xml_value(sv))
        elif isinstance(v, list):
            continue  # e.g. ColorVector lists, not used by the converter
        elif v is not None:
            elem.set(k, _xml_value(v))
    if tag == "ObjectData" and elem.get("ctype") in _ROOT_CTYPES:
        elem.set("ctype", _ROOT_CTYPES[elem.get("ctype")])
    return elem


def _json_animation(anim: dict) -> ET.Element:
    elem = ET.Element("Animation")
    for k in ("Duration", "Speed"):
        if k in anim:
            elem.set(k, _xml_value(anim[k]))
    for tl in anim.get("Timelines", []) or []:
        t = ET.SubElement(elem, "Timeline", ActionTag=_xml_value(tl.get("ActionTag", 0)), Property=tl.get("Property", ""))
        for fr in tl.get("Frames", []) or []:
            f = ET.SubElement(t, _FRAME_TAGS.get(fr.get("ctype", ""), "Frame"))
            for k, v in fr.items():
                if isinstance(v, dict):
                    sub = ET.SubElement(f, k)
                    for sk, sv in v.items():
                        if not isinstance(sv, (dict, list)):
                            sub.set(sk, _xml_value(sv))
                elif k != "ctype" and not isinstance(v, list):
                    f.set(k, _xml_value(v))
    return elem


def parse_ccs_json(filepath: str) -> CSDFile:
    """Parse a Cocos Studio published .json layout (or a StudioX 4.x layout) and return a CSDFile."""
    with open(filepath, encoding="utf-8-sig") as f:
        data = json.load(f)
    if is_studiox(data):
        normalize_studiox(data)
    return _csd_from_json(data)


# ──────────────────────── StudioX layouts (tools/studiox/**/*.json) ────────────────────────
# StudioX (client_master tools/studiox, csd2studiox.js) saves the CocosStudio export shape with Version "4.x" and a few
# differences, normalized here like tools/ccs-parser/src/StudioxReader.js (+ the Parser.js rules its tests pin):
#  - colour channels / AnchorPoint components are written in full (255 / 0): _json_to_elem fills the same defaults;
#  - EditorVisible is the editor-only "eye" flag: dropped (codegen only reads VisibleForFrame);
#  - Fake nodes are pruned (_parse_node does it for both formats);
#  - ProjectNode paths lose the CocosStudio "game/" prefix (csd2studiox --strip-prefix game/): put back, the scenes
#    live under scenes/ccs/game/<path>;
#  - nodes carry a ZOrder (setLocalZOrder in the generated JS; UserData "zOrder: N" wins, 0 / absent = none): Cocos draws
#    siblings by local z order then arrival, so the children are stably re-ordered by it (Godot draws in tree order);
#  - SpineObjectData nodes (authored in StudioX) behave like a "Spine" frame-event node: the spine is created by code
#    from UserData, the converter keeps a plain Control (unknown ctype) with the node's transform.


def is_studiox(data) -> bool:
    """A StudioX layout: the export shape with a "4.x" Version (StudioxReader skips any other version)."""
    v = data.get("Version") if isinstance(data, dict) else None
    inner = ((data.get("Content") or {}).get("Content") or {}) if isinstance(data, dict) else {}
    return isinstance(v, str) and v.startswith("4.") and isinstance(inner.get("ObjectData"), dict)


def _studiox_zorder(node: dict) -> int:
    m = re.search(r"zOrder\s*:\s*(-?\d+)", str(node.get("UserData") or ""))
    if m:
        return int(m.group(1))
    return _int(node.get("ZOrder"))


def _normalize_studiox_node(node: dict) -> None:
    node.pop("EditorVisible", None)
    if node.get("ctype") == "ProjectNodeObjectData":
        fd = node.get("FileData")
        if isinstance(fd, dict) and fd.get("Type") != "Default" and fd.get("Path"):
            p = str(fd["Path"]).replace("\\", "/")
            if not p.startswith("game/"):
                p = "game/" + p
            fd["Path"] = p
    kids = node.get("Children")
    if isinstance(kids, list):
        kids = [c for c in kids if isinstance(c, dict)]
        for c in kids:
            _normalize_studiox_node(c)
        if any(_studiox_zorder(c) for c in kids):
            kids = sorted(kids, key=_studiox_zorder)  # stable: equal z keeps the document order
        node["Children"] = kids


def normalize_studiox(data: dict) -> dict:
    """In place: a StudioX document -> the published-JSON shape parse_ccs_json reads."""
    inner = data["Content"]["Content"]
    anim = inner.get("Animation")
    if not isinstance(anim, dict) or not isinstance(anim.get("Timelines"), list):
        anim = anim if isinstance(anim, dict) else {}
        inner["Animation"] = {"Duration": anim.get("Duration") or 0, "Speed": anim.get("Speed") or 1, "Timelines": []}
    if not isinstance(inner.get("AnimationList"), list):
        inner["AnimationList"] = []
    _normalize_studiox_node(inner["ObjectData"])
    return data


def _csd_from_json(data: dict) -> CSDFile:
    csd = CSDFile()
    csd.name = data.get("Name", "")
    csd.file_type = data.get("Type", "Node")
    inner = (data.get("Content") or {}).get("Content") or {}
    anim = inner.get("Animation")
    if anim:
        parsed = _parse_animation(_json_animation(anim))
        if parsed.duration > 0:
            csd.animation = parsed
    for info in inner.get("AnimationList") or []:
        csd.animation_list.append((info.get("Name", ""), _int(info.get("StartIndex")), _int(info.get("EndIndex"))))
    obj = inner.get("ObjectData")
    if obj:
        csd.root = _parse_node(_json_to_elem("ObjectData", obj))
    return csd


def parse_layout(filepath: str) -> CSDFile:
    """.csd (XML source) or .json (published) by extension."""
    return parse_ccs_json(filepath) if str(filepath).lower().endswith(".json") else parse_csd(filepath)


def print_tree(node: CSDNode, indent: int = 0):
    """Debug helper: print node tree."""
    prefix = "  " * indent
    print(f"{prefix}{node.name} [{node.ctype}] size={node.size} pos={node.position}")
    for child in node.children:
        print_tree(child, indent + 1)


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1:
        csd = parse_csd(sys.argv[1])
        print(f"Name: {csd.name}, Type: {csd.file_type}")
        if csd.animation:
            print(f"Animation: duration={csd.animation.duration}, speed={csd.animation.speed}, "
                  f"timelines={len(csd.animation.timelines)}")
        if csd.root:
            print_tree(csd.root)

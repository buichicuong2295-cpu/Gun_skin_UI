"""Build Godot 4 AnimationPlayer sections from parsed CSD animations.

Emits three TSCN chunks:
  1) [sub_resource type="Animation" id="Anim_<name>"]  — tracks + keys, one per clip
  2) [sub_resource type="AnimationLibrary" id="AnimLib_default"] — "default" (whole timeline) + named clips
  3) [node name="AnimationPlayer"] with libraries = {"": SubResource("AnimLib_default")}

Cocos semantics kept (frameworks/cocos2d-html5/extensions/cocostudio/timeline/ActionTimeline.js):
  * frame time = frame / (60 * Speed)  (ActionTimeline._frameInternal = 1/60, setTimeSpeed(json.Speed))
  * nothing autoplays: ccs.load only builds nodes, code calls action.play(name, loop) -> AnimationPlayer.play(name)
  * AnimationList clips (StartIndex..EndIndex) become animations named like the clip
  * frame easing (ccs.FrameEaseType) -> Godot key transition curve; Elastic/Back/Bounce/custom fall back to linear

The first two live in the sub_resource section of the .tscn; the third is a node.
build_animation_section() returns (subres_block, node_block) so the caller can
place them correctly during assembly.
"""

from typing import Dict, Optional

from nodes import CSDAnimation, CSDNode, CSDTimeline, CSDKeyframe, godot_type_for
from properties import flip_y

COCOS_FPS = 60.0

# ccs.FrameEaseType -> Godot ease() curve (>1 ease-in, (0,1) ease-out, <0 ease-in-out). Power per family:
# Sine ~1.6, Quad 2, Cubic 3, Quart 4, Quint 5, Expo 8, Circ 2.5
_EASE_POWER = {1: 1.6, 4: 2.0, 7: 3.0, 10: 4.0, 13: 5.0, 16: 8.0, 19: 2.5}


def _transition(easing_type: int) -> float:
    for first, power in _EASE_POWER.items():
        if easing_type == first:          # ..._EASEIN
            return power
        if easing_type == first + 1:      # ..._EASEOUT
            return 1.0 / power
        if easing_type == first + 2:      # ..._EASEINOUT
            return -power
    return 1.0                            # linear, elastic/back/bounce, custom


def build_animation_section(animation: CSDAnimation, root: CSDNode,
                            design_height: float = 1136.0,
                            animation_list: Optional[list] = None) -> tuple[str, str]:
    """Create Godot 4 Animation sub-resources and AnimationPlayer node.

    Returns (subresources_block, animation_player_node_block). Either or both
    may be empty strings when the animation has no usable tracks.
    """
    action_map: Dict[int, tuple[str, CSDNode, float]] = {}
    # GameLayer root with size 0 fills the viewport → design_height.
    # GameNode root with size 0 is a pin-point → children flip Y around 0.
    # Mirrors the branching in converter.convert().
    if root.ctype == "GameNodeObjectData":
        root_parent_h = root.size[1]
    else:
        root_parent_h = root.size[1] if root.size[1] > 0 else design_height
    _collect_node_paths(root, "", root_parent_h, action_map, is_root=True)

    # tracks: (node path, property, [(frame_index, value, easing)])
    tracks: list[tuple[str, str, list[tuple[int, str, int]]]] = []
    for timeline in animation.timelines:
        entry = action_map.get(timeline.action_tag)
        if not entry:
            continue
        node_path, node, parent_h = entry
        track_props = _timeline_to_track(timeline, node, parent_h)
        if not track_props or not track_props[1]:
            continue
        prop_name, keys = track_props
        # Track paths are relative to AnimationPlayer.root_node (default "..",
        # which is AnimationPlayer's parent = scene root). So the root node is
        # ".", children are just "ChildName", descendants "ChildName/Grand".
        path_prefix = "." if node_path == "" else node_path
        if prop_name == "modulate:rgb":
            # CColor tint: one track per channel so it does not fight the Alpha timeline on modulate:a
            for ch in "rgb":
                ch_keys = [(f, v.split(",")["rgb".index(ch)], e) for f, v, e in keys]
                tracks.append((path_prefix, f"modulate:{ch}", sorted(ch_keys, key=lambda k: k[0])))
            continue
        tracks.append((path_prefix, prop_name, sorted(keys, key=lambda k: k[0])))

    if not tracks:
        return "", ""

    sec_per_frame = 1.0 / (COCOS_FPS * (animation.speed or 1.0))
    clips = [("default", 0, animation.duration)]
    for name, start, end in animation_list or []:
        if name and name != "default" and end >= start:
            clips.append((name, start, end))

    subres_lines: list[str] = []
    lib_entries: list[str] = []
    for ci, (clip, start, end) in enumerate(clips):
        anim_id = f"Anim_{ci}"
        subres_lines.append(f'[sub_resource type="Animation" id="{anim_id}"]')
        subres_lines.append(f'resource_name = "{clip}"')
        subres_lines.append(f"length = {max(end - start, 0) * sec_per_frame:.5g}")
        subres_lines.append(f"loop_mode = {1 if animation.loop and clip == 'default' else 0}")
        subres_lines.append(f"step = {sec_per_frame:.5g}")
        idx = 0
        for path_prefix, prop_name, keys in tracks:
            clip_keys = _clip_keys(keys, start, end)
            if not clip_keys:
                continue
            subres_lines.append(f'tracks/{idx}/type = "value"')
            subres_lines.append(f"tracks/{idx}/imported = false")
            subres_lines.append(f"tracks/{idx}/enabled = true")
            # Godot 4 value tracks encode property in NodePath after a colon.
            subres_lines.append(f'tracks/{idx}/path = NodePath("{path_prefix}:{prop_name}")')
            subres_lines.append(f"tracks/{idx}/interp = 1")
            subres_lines.append(f"tracks/{idx}/loop_wrap = true")
            times_str = ", ".join(f"{(f - start) * sec_per_frame:.5g}" for f, _, _ in clip_keys)
            trans_str = ", ".join(f"{_transition(e):.5g}" for _, _, e in clip_keys)
            values_str = ", ".join(v for _, v, _ in clip_keys)
            subres_lines.append(f"tracks/{idx}/keys = {{")
            subres_lines.append(f'"times": PackedFloat32Array({times_str}),')
            subres_lines.append(f'"transitions": PackedFloat32Array({trans_str}),')
            subres_lines.append(f'"update": {_update_mode_for(prop_name)},')
            subres_lines.append(f'"values": [{values_str}]')
            subres_lines.append("}")
            idx += 1
        subres_lines.append("")
        lib_entries.append(f'"{clip}": SubResource("{anim_id}")')

    subres_lines.append('[sub_resource type="AnimationLibrary" id="AnimLib_default"]')
    subres_lines.append("_data = {")
    subres_lines.append(",\n".join(lib_entries))
    subres_lines.append("}")

    node_lines: list[str] = []
    node_lines.append('[node name="AnimationPlayer" type="AnimationPlayer" parent="."]')
    node_lines.append("libraries = {")
    node_lines.append('"": SubResource("AnimLib_default")')
    node_lines.append("}")

    return "\n".join(subres_lines), "\n".join(node_lines)


def _clip_keys(keys: list[tuple[int, str, int]], start: int, end: int) -> list[tuple[int, str, int]]:
    """Keys inside [start, end]; when the clip starts between keys, the previous key's value is held at start
    (Cocos evaluates the timeline at the start frame; interpolated starts are approximated by the held value)."""
    inside = [k for k in keys if start <= k[0] <= end]
    before = [k for k in keys if k[0] < start]
    if before and (not inside or inside[0][0] > start):
        f, v, e = before[-1]
        inside.insert(0, (start, v, e))
    return inside


def _update_mode_for(prop_name: str) -> int:
    # 0 = continuous (default), 1 = discrete (snap, no interpolation)
    if prop_name == "visible":
        return 1
    return 0


def _collect_node_paths(node: CSDNode, path: str, parent_h: float,
                        action_map: Dict[int, tuple[str, CSDNode, float]],
                        is_root: bool = False):
    # Register this node with ITS parent's height — the Cocos→Godot Y flip for
    # `position` and `offset_top` is relative to the parent, not to the node itself.
    if node.action_tag:
        action_map[node.action_tag] = (path, node, parent_h)

    # For this node's children, THIS node is the parent. Root with size 0
    # inherits the viewport design_height (how the scene is rendered). An
    # intermediate container with size 0 is a point — Cocos semantics require
    # parent_h = 0 so children flip around that point, matching the static
    # emitter's margin-based layout.
    if is_root:
        this_h = node.size[1] if node.size[1] > 0 else parent_h
    else:
        this_h = node.size[1]
    # children of a Sprite2D / Node2D are shifted by the parent's origin like the static emitter (converter)
    shift = (0.0, 0.0)
    if not is_root and godot_type_for(node) in ("Sprite2D", "Node2D"):
        w, h = node.size
        ax, ay = node.anchor
        shift = (-ax * w, -(1.0 - ay) * h)
    for child in node.children:
        child_path = _sanitize_name(child.name) if path == "" else f"{path}/{_sanitize_name(child.name)}"
        child.parent_shift = shift
        _collect_node_paths(child, child_path, this_h, action_map, is_root=False)


def _timeline_to_track(timeline: CSDTimeline, node: CSDNode,
                       parent_h: float) -> Optional[tuple[str, list[tuple[float, str, int]]]]:
    if timeline.property == "Position":
        keys = []
        gtype = godot_type_for(node)
        is_node2d = gtype in ("Sprite2D", "Node2D")
        ax, ay = node.anchor
        w, h = node.size
        sx, sy = getattr(node, "parent_shift", (0.0, 0.0))
        for frame in timeline.keyframes:
            x = float(frame.values.get("X", 0.0))
            y = float(frame.values.get("Y", 0.0))
            if is_node2d:
                # Sprite2D.position = anchor point (matches Cocos Position).
                # The static emitter sets sprite `offset` so texture renders
                # correctly — animation only updates anchor-point location.
                gx = x
                gy = parent_h - y
            else:
                # Control.position (with default anchors) matches offset_left/top
                # from the static emitter — use the same flip_y.
                gx = x - ax * w
                gy = flip_y(y, parent_h, h, ay)
            keys.append((frame.frame_index, f"Vector2({gx + sx:.5g}, {gy + sy:.5g})", frame.easing_type))
        return ("position", keys)

    if timeline.property == "Scale":
        keys = []
        for frame in timeline.keyframes:
            x = float(frame.values.get("X", 1.0))
            y = float(frame.values.get("Y", 1.0))
            keys.append((frame.frame_index, f"Vector2({x:.5g}, {y:.5g})", frame.easing_type))
        return ("scale", keys)

    if timeline.property in ("Alpha", "Opacity"):
        keys = []
        for frame in timeline.keyframes:
            alpha = float(frame.values.get("Value", 255)) / 255.0
            keys.append((frame.frame_index, f"{alpha:.5g}", frame.easing_type))
        return ("modulate:a", keys)

    if timeline.property == "CColor":
        keys = []
        for frame in timeline.keyframes:
            r, g, b = (frame.values.get(k, 255) / 255.0 for k in ("R", "G", "B"))
            keys.append((frame.frame_index, f"{r:.5g},{g:.5g},{b:.5g}", frame.easing_type))
        return ("modulate:rgb", keys)

    if timeline.property == "VisibleForFrame":
        keys = []
        for frame in timeline.keyframes:
            visible = frame.values.get("Value", False)
            value = "true" if visible else "false"
            keys.append((frame.frame_index, value, frame.easing_type))
        return ("visible", keys)

    if timeline.property in ("RotationSkew", "RotationSkewX", "RotationSkewY"):
        keys = []
        for frame in timeline.keyframes:
            degrees = float(frame.values.get("X", 0.0))
            keys.append((frame.frame_index, f"{degrees * 3.14159265 / 180.0:.5g}", frame.easing_type))
        return ("rotation", keys)

    return None


def _sanitize_name(name: str) -> str:
    if not name:
        return "Node"
    return name.replace("/", "_").replace(".", "_").replace(" ", "_")

"""Convert CSDFile → Godot .tscn text format."""

import math
import re

from nodes import CSDNode, CSDFile, godot_type_for
from resources import ResourceRegistry
from properties import (
    calc_offsets, calc_raw_offsets, calc_anchors_from_percent,
    clamp_nine_patch_margins, color_to_godot, has_non_white_color,
    halign_to_godot, valign_to_godot, scale9_margins, pivot_offset, cocos_layout_axis,
)
from animation import build_animation_section

# Cocos outline size -> Godot LabelSettings.outline_size (scripts/common/utility.gd OUTLINE_FACTOR)
OUTLINE_FACTOR = 3
# the outline size Cocos Studio leaves out of a layout (the loaders' default)
COCOS_DEFAULT_OUTLINE_SIZE = 1


def _has_bg_color_type(node) -> bool:
    """ccui.Layout setBackGroundColorType(ComboBoxIndex): 0 = BG_COLOR_NONE (timelineParser-2.x getParam(json, 0)).
    The old JSON / .csd omit a 0; StudioX writes it ("ComboBoxIndex": 0 with BackColorAlpha 102 = no fill)."""
    v = node.properties.get("ComboBoxIndex")
    if v is None:
        return False
    try:
        return int(v) != 0
    except (TypeError, ValueError):
        return True


class SubResourceRegistry:
    """Track sub-resources (LabelSettings, StyleBoxFlat, AtlasTexture, etc.)."""

    def __init__(self):
        self._resources: list[tuple[str, str, dict]] = []  # (id, type, props)
        self._next_id = 1
        self._atlas_cache: dict[str, str] = {}  # cache key → existing sub_resource id

    def add_atlas_texture(self, atlas_ext_id: int, region_x: int, region_y: int,
                          region_w: int, region_h: int) -> str:
        """Add an AtlasTexture sub-resource. Returns sub-resource ID string."""
        # Cache by (atlas_ext_id, region) to avoid duplicates
        cache_key = f"{atlas_ext_id}_{region_x}_{region_y}_{region_w}_{region_h}"
        if cache_key in self._atlas_cache:
            return self._atlas_cache[cache_key]

        sid = f"AtlasTexture_{self._next_id}"
        self._next_id += 1
        props = {
            "atlas": f'ExtResource("{atlas_ext_id}")',
            "region": f"Rect2({region_x}, {region_y}, {region_w}, {region_h})",
        }
        self._resources.append((sid, "AtlasTexture", props))
        self._atlas_cache[cache_key] = sid
        return sid

    def add_label_settings(self, font_id: int | None, font_size: int,
                           outline_size: int = 0, outline_color: str = "",
                           shadow_offset: tuple[float, float] = (0, 0),
                           shadow_color: str = "",
                           font_color: str = "") -> str:
        sid = f"LabelSettings_{self._next_id}"
        self._next_id += 1
        props = {}
        if font_id is not None:
            props["font"] = f'ExtResource("{font_id}")'
        props["font_size"] = str(font_size)
        if font_color:
            props["font_color"] = font_color
        if outline_size > 0:
            props["outline_size"] = str(outline_size)
            if outline_color:
                props["outline_color"] = outline_color
        if shadow_color and (shadow_offset[0] != 0 or shadow_offset[1] != 0):
            props["shadow_size"] = "1"
            props["shadow_color"] = shadow_color
            props["shadow_offset"] = f"Vector2({shadow_offset[0]}, {shadow_offset[1]})"
        self._resources.append((sid, "LabelSettings", props))
        return sid

    def add_stylebox_flat(self, bg_color: str, clip: bool = False) -> str:
        sid = f"StyleBoxFlat_{self._next_id}"
        self._next_id += 1
        props = {"bg_color": bg_color}
        self._resources.append((sid, "StyleBoxFlat", props))
        return sid

    def add_stylebox_empty(self) -> str:
        """one StyleBoxEmpty per scene (shared by the buttons that draw nothing)"""
        if "empty" in self._atlas_cache:
            return self._atlas_cache["empty"]
        sid = f"StyleBoxEmpty_{self._next_id}"
        self._next_id += 1
        self._resources.append((sid, "StyleBoxEmpty", {}))
        self._atlas_cache["empty"] = sid
        return sid

    def add_stylebox_texture(self, texture_ref: str,
                             margin_left: int = 0, margin_right: int = 0,
                             margin_top: int = 0, margin_bottom: int = 0) -> str:
        """Add a StyleBoxTexture sub-resource for 9-patch button backgrounds."""
        sid = f"StyleBoxTexture_{self._next_id}"
        self._next_id += 1
        props = {"texture": texture_ref}
        if margin_left > 0:
            props["texture_margin_left"] = f"{margin_left}.0"
        if margin_right > 0:
            props["texture_margin_right"] = f"{margin_right}.0"
        if margin_top > 0:
            props["texture_margin_top"] = f"{margin_top}.0"
        if margin_bottom > 0:
            props["texture_margin_bottom"] = f"{margin_bottom}.0"
        self._resources.append((sid, "StyleBoxTexture", props))
        return sid

    def add_canvas_item_material(self, blend_mode: int) -> str:
        """one CanvasItemMaterial per blend mode per scene (shared by the sprites with that Cocos BlendFunc)"""
        key = f"blend_{blend_mode}"
        if key in self._atlas_cache:
            return self._atlas_cache[key]
        sid = f"CanvasItemMaterial_{self._next_id}"
        self._next_id += 1
        self._resources.append((sid, "CanvasItemMaterial", {"blend_mode": str(blend_mode)}))
        self._atlas_cache[key] = sid
        return sid

    def get_all(self) -> list[tuple[str, str, dict]]:
        return self._resources


def _parse_existing_script(tscn_path: str) -> tuple[str, str, str] | None:
    """Read an existing .tscn file and extract the script ext_resource + assignment.

    Returns (uid, path, ext_id) if found, else None.
    """
    import re
    try:
        with open(tscn_path, "r", encoding="utf-8") as f:
            content = f.read()
    except (OSError, FileNotFoundError):
        return None

    # Find script ext_resource: [ext_resource type="Script" uid="..." path="..." id="..."]
    m = re.search(
        r'\[ext_resource\s+type="Script"\s+'
        r'(?:uid="([^"]*)"\s+)?'
        r'path="([^"]*)"\s+'
        r'id="([^"]*)"\]',
        content,
    )
    if not m:
        return None

    uid = m.group(1) or ""
    path = m.group(2)
    ext_id = m.group(3)

    # Verify it's actually attached to the root node (not just referenced)
    if f'script = ExtResource("{ext_id}")' in content:
        return uid, path, ext_id
    return None


class TSCNConverter:
    """Converts a CSDFile to TSCN text."""

    def __init__(self, res_registry: ResourceRegistry, design_height: float = 1136.0):
        self.res = res_registry
        self.sub_res = SubResourceRegistry()
        self.design_height = design_height
        self.lines: list[str] = []
        self._node_sections: list[str] = []
        self._anim_subres_block: str = ""
        self._anim_node_block: str = ""
        self._script_info: tuple[str, str, str] | None = None  # (uid, path, ext_id)
        self._used_ext_ids: set[int] = set()  # track ext_resource IDs used by this file
        self._parent_type = "Control"  # Godot type of the node whose children are being built
        self._parent_shift = (0.0, 0.0)  # origin shift of a Sprite2D / Node2D parent (node2d_child_shift)
        self._skew_ctx = None  # set while building the descendants of a skewed Control (SkewCtx)
        # the layout is a ccs-parser input (scenes/ccs: a generated _ccs class applies the UserData flags) rather than a
        # published layout loaded by ccs.load (scenes/content: only the engine's ck.Text fit flags apply); convert_file
        # sets it from the output path
        self.ccs_codegen = True

    def set_existing_tscn(self, tscn_path: str) -> None:
        """Preserve script from an existing .tscn file."""
        self._script_info = _parse_existing_script(tscn_path)

    def convert(self, csd: CSDFile) -> str:
        """Convert CSDFile to TSCN string."""
        if csd.root is None:
            return ""

        # Phase 0: sibling names must be unique in Godot (a .tscn with two [node] sections of the same parent + name
        # merges them into one node) -> rename the duplicates before the nodes and the animation tracks are built
        _dedupe_sibling_names(csd.root)

        # Phase 1: Pre-scan to collect all resources
        self._prescan_resources(csd.root)

        # Phase 2: Build node sections
        # GameLayer root with size 0 fills the viewport → design_height.
        # GameNode root with size 0 is a pin-point → children flip Y around 0.
        if csd.root.ctype == "GameNodeObjectData":
            parent_h = csd.root.size[1]
            self._node_sections.append('[node name="Node" type="Control"]')
            rw, rh = csd.root.size
            if rw > 0 or rh > 0:
                # ICA: keep the designed size; BaseNode.syncAllChild stretches design-size layouts to the
                # screen like ccui.Helper.doLayout, children follow through their LayoutComponent anchors.
                self._node_sections.append(f"offset_right = {rw:.5g}")
                self._node_sections.append(f"offset_bottom = {rh:.5g}")
            else:
                # Size 0,0: keep node at zero size (prevent Godot auto-expand)
                self._node_sections.append("offset_right = 0")
                self._node_sections.append("offset_bottom = 0")
            if self._script_info:
                uid, path, _ = self._script_info
                script_ext_id = self.res.register_script(path, uid)
                self._used_ext_ids.add(script_ext_id)
                self._node_sections.append(f'script = ExtResource("{script_ext_id}")')
            # a Node document's root is a cc.Node / ccui.Widget (touch disabled): it takes no taps in Cocos, a Godot
            # Control defaults to MOUSE_FILTER_STOP and swallowed every tap that reached it (same rule as the other
            # nodes: only TouchEnable widgets take input)
            touch = csd.root.properties.get("TouchEnable") == "True"
            self._node_sections.append(f"mouse_filter = {0 if touch else 2}")
            ud = _user_data(csd.root)
            if ud:
                self._node_sections.append(f'metadata/user_data = "{_escape_string(ud)}"')
            for child in csd.root.children:
                self._build_node(child, ".", parent_h)
        else:
            parent_h = csd.root.size[1] if csd.root.size[1] > 0 else self.design_height
            self._build_node(csd.root, "", parent_h, is_root=True)

        # Phase 3: Build animation if present
        if csd.animation and csd.animation.timelines:
            self._anim_subres_block, self._anim_node_block = build_animation_section(
                csd.animation, csd.root, self.design_height, csd.animation_list
            )

        # Phase 4: Assemble TSCN
        return self._assemble()

    def _prescan_resources(self, node: CSDNode):
        """Recursively scan node tree to register all resources."""
        props = node.properties

        # Scenes (.csd references → PackedScene)
        if node.ctype == "ProjectNodeObjectData":
            fdata = props.get("FileData")
            if isinstance(fdata, dict) and fdata.get("Type") != "Default":
                path = fdata.get("Path", "")
                if path and _is_layout(path):
                    self.res.register_scene(path)

        # Textures (skip .csd paths — handled above as scenes)
        for key in ["FileData", "NormalFileData", "PressedFileData",
                     "DisabledFileData", "ImageFileData",
                     "BackGroundFileData", "BackGroundSelectedFileData",
                     "FrontCrossFileData", "BackGroundDisabledFileData",
                     "FrontCrossDisabledFileData"]:
            fdata = props.get(key)
            if isinstance(fdata, dict) and fdata.get("Type") != "Default":
                path = fdata.get("Path", "")
                if path and not _is_layout(path):
                    self.res.register_texture(path, _is_local_texture(node))

        # Fonts
        fdata = props.get("FontResource")
        if isinstance(fdata, dict) and fdata.get("Type") != "Default":
            path = fdata.get("Path", "")
            if path:
                self.res.register_font(path)

        for child in node.children:
            self._prescan_resources(child)

    def _build_node(self, node: CSDNode, parent_path: str,
                    parent_h: float, is_root: bool = False):
        """Build a [node] section for this CSD node."""
        user_data = _user_data(node)
        if self.ccs_codegen and not is_root:
            self._apply_reset_size(node, user_data)
        godot_type = godot_type_for(node)
        node_name = _sanitize_name(node.name)
        skew_ctx = self._skew_ctx
        skew_shift = skew_ctx.shift(node) if skew_ctx is not None else (0.0, 0.0)
        # A widget's FlipX / FlipY (ccui.Widget.setFlippedX) is a negative scale around the anchor point: the rect and
        # the children mirror too, which the negative Godot scale below does. Only a cc.Sprite flips its texture alone
        # (Sprite2D flip_h / flip_v), and a Sprite is never a NinePatchRect: no split node any more.
        split_flip = False

        lines = []

        # Node header
        scene_rid = None
        if node.ctype == "ProjectNodeObjectData":
            fdata = node.properties.get("FileData")
            if isinstance(fdata, dict) and fdata.get("Type") != "Default":
                path = fdata.get("Path", "")
                if path and _is_layout(path):
                    scene_rid = self.res.get_id(path)

        if is_root:
            lines.append(f'[node name="{node_name}" type="{godot_type}"]')
            current_path = "."
        elif scene_rid is not None:
            self._used_ext_ids.add(scene_rid)
            parent_ref = parent_path if parent_path != "." else "."
            lines.append(f'[node name="{node_name}" parent="{parent_ref}" instance=ExtResource("{scene_rid}")]')
            current_path = f"{parent_path}/{node_name}" if parent_path != "." else node_name
        else:
            parent_ref = parent_path if parent_path != "." else "."
            lines.append(f'[node name="{node_name}" type="{godot_type}" parent="{parent_ref}"]')
            current_path = f"{parent_path}/{node_name}" if parent_path != "." else node_name

        # Layout properties
        if is_root:
            rw, rh = node.size
            if rw > 0 and rh > 0:
                # ICA: designed size (see GameNode root above); BaseNode decides whether to stretch it
                lines.append(f"offset_right = {rw:.5g}")
                lines.append(f"offset_bottom = {rh:.5g}")
            else:
                # size-0 layer fills the viewport
                lines.append("anchors_preset = 15")
                lines.append("anchor_right = 1.0")
                lines.append("anchor_bottom = 1.0")
                lines.append("grow_horizontal = 2")
                lines.append("grow_vertical = 2")
            if self._script_info:
                uid, path, _ = self._script_info
                script_ext_id = self.res.register_script(path, uid)
                self._used_ext_ids.add(script_ext_id)
                lines.append(f'script = ExtResource("{script_ext_id}")')
        else:
            self._emit_layout(lines, node, parent_h, is_root)

        # Type-specific properties
        if godot_type == "TextureRect":
            self._emit_texture_rect(lines, node)
        elif godot_type == "NinePatchRect" and split_flip:
            lines.append("self_modulate = Color(1, 1, 1, 0)")
        elif godot_type == "NinePatchRect":
            self._emit_nine_patch(lines, node)
        elif godot_type == "Label":
            self._emit_label(lines, node)
        elif godot_type == "TextureButton":
            self._emit_button(lines, node)
        elif godot_type == "Button":
            self._emit_button_scale9(lines, node)
        elif godot_type == "TextureProgressBar":
            self._emit_progress_bar(lines, node)
        elif godot_type == "ScrollContainer":
            self._emit_scroll_container(lines, node)
        elif godot_type == "Panel":
            self._emit_panel(lines, node)
        elif godot_type == "CheckBox":
            self._emit_checkbox(lines, node)
        elif godot_type == "Sprite2D":
            self._emit_sprite(lines, node)

        # Common: modulate color (CColor tint × node-level Alpha attribute)
        if has_non_white_color(node):
            r, g, b, a = node.color
            a = a * node.opacity // 255
            lines.append(f"modulate = {color_to_godot(r, g, b, a)}")

        # Common: Cocos BlendFunc (cc.Sprite.setBlendFunc) -> CanvasItemMaterial blend_mode, per node like Cocos (a
        # Godot material is not inherited by the children unless they use_parent_material)
        blend = self._blend_mode(node)
        if blend is not None:
            lines.append(f'material = SubResource("{self.sub_res.add_canvas_item_material(blend)}")')

        # Common: input. Cocos widgets only take touches when TouchEnable is on (buttons, touchable panels,
        # lists...); everything else lets touches through (RootPopup closes on a tap that reaches it).
        # Godot Controls default to STOP, so map explicitly: on -> STOP, off -> IGNORE.
        if godot_type not in ("Sprite2D", "Node2D"):
            touch = node.properties.get("TouchEnable") == "True"
            lines.append(f"mouse_filter = {0 if touch else 2}")

        # Common: visibility
        if not node.visible:
            lines.append("visible = false")

        # UserData: kept for the runtime / game code (JS getComponent("ComExtensionData").getCustomProperty(),
        # DragonBoard _imgAvatar "AVATAR_TYPE_SQUARE", ...) and the ccs-parser flags the runtime applies
        if user_data:
            lines.append(f'metadata/user_data = "{_escape_string(user_data)}"')
            lines.extend(self._user_data_meta(node, user_data, is_root))

        # Common: scale + flip
        # ccui.Widget.setFlippedX / Y = setScaleX / Y(-scale) around the anchor point: the rect mirrors around the
        # anchor and the children mirror too, as a negative Godot scale around the pivot (= anchor point) does. Only a
        # cc.Sprite (Sprite2D) flips its texture alone, its children and rect unchanged: flip_h / flip_v.
        scale_x, scale_y = node.scale
        tex_flip = godot_type == "Sprite2D" and (node.flip_x or node.flip_y)
        if tex_flip:
            if node.flip_x:
                lines.append("flip_h = true")
            if node.flip_y:
                lines.append("flip_v = true")
        elif not split_flip:
            if node.flip_x:
                scale_x = -scale_x
            if node.flip_y:
                scale_y = -scale_y
        if (scale_x, scale_y) != (1.0, 1.0):
            lines.append(f"scale = Vector2({scale_x:.5g}, {scale_y:.5g})")

        # Common: rotation + skew
        # Cocos transform for (RotationSkewX=rx, RotationSkewY=ry):
        #     | cos(ry), -sin(rx) |
        #     | sin(ry),  cos(rx) |
        # Godot Node2D compose Rot(r)*Skew(s):
        #     | cos(r), -sin(r+s) |
        #     | sin(r),  cos(r+s) |
        # Matching → r = ry, s = rx - ry. When rx == ry → pure rotation, s = 0.
        deg_to_rad = 3.14159265 / 180.0
        rx = node.rotation
        ry = node.rotation_skew_y
        if abs(rx - ry) < 0.01:
            # Pure rotation — preserve original precision.
            if rx != 0:
                lines.append(f"rotation = {rx * deg_to_rad}")
        else:
            rot_deg = ry
            skew_deg = rx - ry
            if rot_deg != 0:
                lines.append(f"rotation = {rot_deg * deg_to_rad}")
            # Godot skew support: Node2D family only. For Control family, we emit
            # a `skew_rad` metadata key — the SkewApplier autoload picks it up at
            # runtime and attaches the control_skew.gdshader material. This keeps
            # tscn output compact (no per-scene ShaderMaterial SubResource).
            if godot_type in ("Sprite2D", "Node2D"):
                lines.append(f"skew = {skew_deg * deg_to_rad}")
            else:
                lines.append(f"metadata/skew_rad = {skew_deg * deg_to_rad:.6f}")

        # Children of a Sprite2D / Node2D: Cocos places them from the parent's bottom-left corner, the Godot origin
        # is the parent's anchor point -> shift every position / offset by the parent's origin
        sx, sy = self._parent_shift
        if (sx, sy) != (0.0, 0.0) and not is_root:
            lines = [_shift_layout_line(l, sx, sy) for l in lines]
        if skew_shift != (0.0, 0.0) and not is_root:
            lines = [_shift_layout_line(l, skew_shift[0], skew_shift[1]) for l in lines]

        self._node_sections.append("\n".join(lines))

        if split_flip:
            w, h = node.size
            flip_lines = [
                f'[node name="{_sanitize_name(node.name + "_flip")}" type="NinePatchRect" parent="{current_path}"]',
                "anchor_right = 1", "anchor_bottom = 1",
                f"pivot_offset = Vector2({w / 2:.5g}, {h / 2:.5g})",
            ]
            self._emit_nine_patch(flip_lines, node)
            flip_lines.append("mouse_filter = 2")
            flip_lines.append(f"scale = Vector2({-1 if node.flip_x else 1}, {-1 if node.flip_y else 1})")
            self._node_sections.append("\n".join(flip_lines))

        # Recurse children
        # Root with size 0 inherits design_height (viewport fallback). An
        # intermediate container with size 0 is a point — children flip Y
        # around 0 so margin- and absolute-positioning stay consistent with
        # the animation emitter.
        if is_root:
            child_parent_h = node.size[1] if node.size[1] > 0 else parent_h
        else:
            child_parent_h = node.size[1]
        if godot_type == "ScrollContainer" and node.children:
            # ScrollContainer content uses InnerNodeSize for scrollable area
            inner_size = node.properties.get("InnerNodeSize")
            inner_w = float(inner_size.get("Width", node.size[0])) if isinstance(inner_size, dict) else node.size[0]
            inner_h = float(inner_size.get("Height", node.size[1])) if isinstance(inner_size, dict) else node.size[1]

            content_name = _sanitize_name(node.name + "_Content")
            content_ref = current_path if current_path != "." else "."
            content_path = f"{current_path}/{content_name}" if current_path != "." else content_name
            content_lines = [
                f'[node name="{content_name}" type="Control" parent="{content_ref}"]',
                f"custom_minimum_size = Vector2({inner_w:.5g}, {inner_h:.5g})",
            ]
            self._node_sections.append("\n".join(content_lines))
            # Children use InnerNodeSize height for Y-flip
            content_parent_h = inner_h if inner_h > 0 else child_parent_h
            prev = self._parent_type
            prev_shift = self._parent_shift
            self._parent_type = "Control"
            self._parent_shift = (0.0, 0.0)
            for child in node.children:
                self._build_node(child, content_path, content_parent_h)
            self._parent_type = prev
            self._parent_shift = prev_shift
            return

        prev = self._parent_type
        prev_shift = self._parent_shift
        self._parent_type = godot_type
        self._parent_shift = node2d_child_shift(node) if godot_type in ("Sprite2D", "Node2D") else (0.0, 0.0)
        skewed = godot_type not in ("Sprite2D", "Node2D") and abs(node.rotation - node.rotation_skew_y) >= 0.01
        prev_ctx = self._skew_ctx
        self._skew_ctx = SkewCtx.of(node) if skewed else (skew_ctx.child(node) if skew_ctx is not None else None)
        for child in node.children:
            self._build_node(child, current_path, child_parent_h)
        self._skew_ctx = prev_ctx
        self._parent_type = prev
        self._parent_shift = prev_shift

    def _blend_mode(self, node: CSDNode) -> int | None:
        """Cocos BlendFunc of a Sprite -> Godot CanvasItemMaterial.BlendMode, None = the default blend.
        Only cc.Sprite reads it (ccs-parser CCSpriteParser.parseBlendFunc, timelineParser-2.x initSprite); particles
        set their own blend by code (CCParticleSystem). Missing Src / Dst keep cc.BlendFunc.ALPHA_PREMULTIPLIED (1, 771).
        The generated _ccs classes always call setBlendFunc; ccs.load (scenes/content) skips a func whose src is 1.
        Cocos textures are premultiplied, Godot's are not: (1, 771) and (770, 771) both draw as Godot's MIX; any
        dst ONE (770/1 or 1/1) is an additive glow (BLEND_MODE_ADD); dst-colour multiply (774/0, 0/768) is MUL."""
        bf = node.properties.get("BlendFunc")
        if node.ctype != "SpriteObjectData" or not isinstance(bf, dict):
            return None
        src, dst = _int_or(bf.get("Src"), 1), _int_or(bf.get("Dst"), 771)
        if not self.ccs_codegen and src == 1:
            return None
        if dst == 1:
            return 1  # BLEND_MODE_ADD
        if (src, dst) in ((774, 0), (0, 768)):
            return 3  # BLEND_MODE_MUL
        return None

    def _apply_reset_size(self, node: CSDNode, user_data: str) -> None:
        """ccs-parser CCUIImageViewParser.parseCustomAttribute: UserData "ResetSize" (case-sensitive; "resetSize" is no
        flag) skips parseSize: no content size, no scale9 -> the ImageView takes its texture's size (ignoreSize off with a
        zero custom size), around its anchor point"""
        if node.ctype != "ImageViewObjectData" or "ResetSize" not in user_data or "Empty" in user_data:
            return
        ts = self._tex_size(node)
        if not ts or ts[0] <= 0 or ts[1] <= 0:
            return
        node.properties["Scale9Enable"] = "False"
        node.size = (float(ts[0]), float(ts[1]))

    def _user_data_meta(self, node: CSDNode, user_data: str, is_root: bool) -> list[str]:
        """metadata the runtime acts on for the ccs-parser UserData flags of a _ccs class node"""
        out = []
        if not self.ccs_codegen or is_root:
            return out
        # BaseParser.parseSize: "FullScreen" (also FullScreenPopup / FullScreenBackground) -> setContentSize(cc.winSize)
        # (BaseNode._collect, the window size is a runtime value); the class root is never parsed
        if "FullScreen" in user_data:
            out.append("metadata/full_screen = true")
        # CKImageViewParser.parseLimitSize: ck.ImageView "LimitSize" -> setLimitSize(w, h): loadImage fits the image
        # inside it (UIUtils.fitMin(img, w, h, false))
        if str(node.properties.get("FrameEvent") or "") == "ck.ImageView" and "LimitSize" in user_data:
            out.append(f"metadata/limit_size = Vector2({node.size[0]:.5g}, {node.size[1]:.5g})")
        return out

    def _emit_layout(self, lines: list[str], node: CSDNode, parent_h: float,
                     is_root: bool):
        """Emit position/size using offsets."""
        # Sprite2D is a Node2D, not Control — use position instead of offsets.
        if godot_type_for(node) == "Sprite2D":
            self._emit_sprite_layout(lines, node, parent_h)
            return

        if self._parent_type not in ("Sprite2D", "Node2D"):
            # ICA: anchors/offsets that reproduce ccui.LayoutComponent (edges, percent, stretch; no edge keeps the
            # designed distance to the parent's left/bottom), so layouts behave like Cocos when a parent resizes
            # (full-screen layouts on screens taller than 1136).
            al, ar, ol, orr = cocos_layout_axis(node, "x")
            at, ab, ot, ob = cocos_layout_axis(node, "y")
            for k, v in (("anchor_left", al), ("anchor_right", ar), ("anchor_top", at), ("anchor_bottom", ab),
                         ("offset_left", ol), ("offset_right", orr), ("offset_top", ot), ("offset_bottom", ob)):
                lines.append(f"{k} = {v:.6g}")
            self._emit_pivot(lines, node)
            return

        # Control under a Node2D (sprite): Godot anchors would follow the viewport, so keep absolute offsets
        w, h = node.size
        ax, ay = node.anchor
        px, py = node.position

        left_margin = node.properties.get("LeftMargin")
        right_margin = node.properties.get("RightMargin")
        top_margin = node.properties.get("TopMargin")
        bottom_margin = node.properties.get("BottomMargin")

        if (w, h) == (0.0, 0.0) and not node.percent_x and not node.percent_y:
            # Marker / grouping node (e.g. SingleNodeObjectData with no texture).
            # If CSD provided LeftMargin/TopMargin we still need to position the
            # node origin — children are anchored relative to it. Without this
            # branch checking margins, _nodeLock-style markers silently drop to
            # (0, 0) and their child icons appear at the parent's top-left
            # corner instead of the designed location.
            lines.append("anchor_left = 0")
            lines.append("anchor_right = 0")
            lines.append("anchor_top = 0")
            lines.append("anchor_bottom = 0")
            lm_val = float(left_margin) if left_margin is not None else 0.0
            tm_val = float(top_margin) if top_margin is not None else 0.0
            lines.append(f"offset_left = {lm_val:.5g}")
            lines.append(f"offset_right = {lm_val:.5g}")
            lines.append(f"offset_top = {tm_val:.5g}")
            lines.append(f"offset_bottom = {tm_val:.5g}")
        elif node.percent_x or node.percent_y:
            # Percent position / size under a Sprite2D / Node2D: Godot anchors here would be fractions of the
            # viewport (the parent is no Control), and the Sprite's size never changes -> the designed Position is
            # exact: absolute offsets (the parent's origin shift is added by _build_node)
            left, top, right, bottom = calc_offsets(node, parent_h)
            lines.append(f"offset_left = {left:.5g}")
            lines.append(f"offset_top = {top:.5g}")
            lines.append(f"offset_right = {right:.5g}")
            lines.append(f"offset_bottom = {bottom:.5g}")
        elif left_margin is not None or right_margin is not None or top_margin is not None or bottom_margin is not None:
            # Handle X axis
            if left_margin is not None:
                lm = float(left_margin)
                lines.append("anchor_left = 0")
                lines.append("anchor_right = 0")
                lines.append(f"offset_left = {lm:.5g}")
                lines.append(f"offset_right = {lm + w:.5g}")
            elif right_margin is not None:
                rm = float(right_margin)
                lines.append("anchor_left = 1")
                lines.append("anchor_right = 1")
                lines.append(f"offset_right = {-rm:.5g}")
                lines.append(f"offset_left = {-rm - w:.5g}")
            else:
                left, _, right, _ = calc_offsets(node, parent_h)
                lines.append(f"offset_left = {left:.5g}")
                lines.append(f"offset_right = {right:.5g}")
            # Handle Y axis
            if top_margin is not None:
                tm = float(top_margin)
                lines.append("anchor_top = 0")
                lines.append("anchor_bottom = 0")
                lines.append(f"offset_top = {tm:.5g}")
                lines.append(f"offset_bottom = {tm + h:.5g}")
            elif bottom_margin is not None:
                bm = float(bottom_margin)
                lines.append("anchor_top = 1")
                lines.append("anchor_bottom = 1")
                lines.append(f"offset_bottom = {-bm:.5g}")
                lines.append(f"offset_top = {-bm - h:.5g}")
            else:
                _, top, _, bottom = calc_offsets(node, parent_h)
                lines.append(f"offset_top = {top:.5g}")
                lines.append(f"offset_bottom = {bottom:.5g}")
        else:
            # Absolute positioning
            left, top, right, bottom = calc_offsets(node, parent_h)
            lines.append(f"offset_left = {left:.5g}")
            lines.append(f"offset_top = {top:.5g}")
            lines.append(f"offset_right = {right:.5g}")
            lines.append(f"offset_bottom = {bottom:.5g}")

        self._emit_pivot(lines, node)

    def _emit_pivot(self, lines: list[str], node: CSDNode):
        # Anchor point in Cocos maps to pivot_offset in Godot control nodes.
        # Needed for correct scale/rotation behavior on ALL nodes.
        if node.size != (0.0, 0.0):
            px_offset, py_offset = pivot_offset(node)
            if px_offset != 0 or py_offset != 0:
                # a turned / scaled Text grows to its string: a Cocos anchor point is a ratio of the content size,
                # so it keeps turning about its anchor (pivot_offset_ratio), not about the designer's pixel point
                turned = (node.scale != (1.0, 1.0) or node.rotation != 0 or node.rotation_skew_y != 0)
                if node.ctype == "TextObjectData" and turned:
                    w, h = node.size
                    lines.append(f"pivot_offset_ratio = Vector2({round(px_offset / w, 4)}, {round(py_offset / h, 4)})")
                else:
                    lines.append(f"pivot_offset = Vector2({px_offset}, {py_offset})")

    def _emit_sprite_layout(self, lines: list[str], node: CSDNode, parent_h: float):
        """Emit position for Sprite2D (Node2D) nodes.

        Sprite2D uses `position` (anchor point) + `offset` (shift texture from
        position). Matching Cocos: `position` = anchor point in Godot coords;
        `offset` shifts the centered texture so it visually lands where the
        center would be. This makes scale/rotation pivot around the anchor
        point, matching Cocos behavior (Cocos scale/rotate pivots on anchor).
        """
        px, py = node.position
        ax, ay = node.anchor
        w, h = node.size
        # Position = anchor point location (flip Y only)
        godot_x = px
        godot_y = parent_h - py
        if godot_x != 0 or godot_y != 0:
            lines.append(f"position = Vector2({godot_x:.5g}, {godot_y:.5g})")
        # Offset = center-to-position vector so texture still renders visually
        # centered on the old center location. Skip when anchor is (0.5, 0.5).
        off_x = (0.5 - ax) * w
        off_y = (ay - 0.5) * h
        if off_x != 0 or off_y != 0:
            lines.append(f"offset = Vector2({off_x:.5g}, {off_y:.5g})")

    def _tex_size(self, node: CSDNode, key: str = "FileData") -> tuple[int, int] | None:
        """the source size of the node's texture (Scale9Origin* insets need it)"""
        fdata = node.properties.get(key)
        if not isinstance(fdata, dict) or fdata.get("Type") == "Default":
            return None
        return self.res.texture_size(fdata.get("Path", ""))

    def _texture_ref(self, csd_path: str, node: CSDNode | None = None) -> str | None:
        """Return a texture reference string (ExtResource); node: its UserData "LocalTexture" picks the loose file."""
        rid = self.res.get_id(csd_path, node is not None and _is_local_texture(node))
        if rid is None:
            return None
        self._used_ext_ids.add(rid)
        return f'ExtResource("{rid}")'

    def _no_texture(self, node: CSDNode) -> bool:
        """ccs-parser BaseParser.getTexturePath: UserData "Empty" (also "EmptyString") -> the image gets no texture"""
        return self.ccs_codegen and "Empty" in _user_data(node)

    def _emit_texture_rect(self, lines: list[str], node: CSDNode):
        fdata = node.properties.get("FileData")
        if isinstance(fdata, dict) and fdata.get("Type") != "Default" and not self._no_texture(node):
            ref = self._texture_ref(fdata.get("Path", ""), node)
            if ref:
                lines.append(f'texture = {ref}')
        lines.append("expand_mode = 1")

    def _emit_nine_patch(self, lines: list[str], node: CSDNode):
        fdata = node.properties.get("FileData")
        has_texture = False
        if isinstance(fdata, dict) and fdata.get("Type") != "Default" and not self._no_texture(node):
            ref = self._texture_ref(fdata.get("Path", ""), node)
            if ref:
                lines.append(f'texture = {ref}')
                has_texture = True

        insets = scale9_margins(node, self._tex_size(node))
        margins = clamp_nine_patch_margins(insets, node.size[0], node.size[1])
        for k, v in margins.items():
            if v > 0:
                lines.append(f"{k} = {v}")
        # caps larger than the node: no slicing at this size, the frame's insets kept for a later resize
        # (BaseNode.fixClampedNinePatch slices with them once the node is big enough: PopupMenu grows per button)
        if margins != insets:
            lines.append("metadata/scale9_insets = Vector4i(%d, %d, %d, %d)" % (
                insets["patch_margin_left"], insets["patch_margin_top"],
                insets["patch_margin_right"], insets["patch_margin_bottom"]))

        # NinePatchRect without texture renders as solid black — make it transparent
        if not has_texture:
            lines.append("self_modulate = Color(1, 1, 1, 0)")

    def _emit_label(self, lines: list[str], node: CSDNode):
        props = node.properties
        text = props.get("LabelText", "")
        # ICA ccs-parser rules (tools/ccs-parser/src/parsers/BaseParser.js getTextString) driven by UserData:
        # Empty/EmptyString -> "", localize[2|3] -> text is a localization key (resolved at runtime by BaseNode),
        # UpperCase -> upper-cased
        user_data = props.get("UserData", "") or ""
        localize = False
        if "EmptyString" in user_data or "Empty" in user_data:
            text = ""
        elif "localize" in user_data and text:
            localize = True
            key = text.replace(" ", "_").replace(":", "")
            m2 = re.search(r"localize2:(.*?)(?:,|$)", user_data)
            m3 = re.search(r"localize3:(.*?)(?:,|$)", user_data)
            if "localize2" in user_data:
                key = "txt_" + (m2.group(1) + "_" if m2 else "") + key.lower()
            elif "localize3" in user_data:
                key = (m3.group(1) + "_" if m3 else "") + key.lower()
            text = key
        elif "UpperCase" in user_data:
            text = text.upper()
        if text:
            lines.append(f'text = "{_escape_string(text)}"')
        if localize:
            lines.append("metadata/localize_key = true")
        if localize and "UpperCase" in user_data:
            lines.append("metadata/upper_case = true")
        # ccs-parser custom class (FrameEvent): HtmlText labels are rebuilt at runtime (BaseNode -> HtmlText)
        if props.get("FrameEvent") == "HtmlText":
            lines.append("metadata/html_text = true")
            if props.get("IsCustomSize") in ("True", True):
                lines.append("metadata/html_wrap = true")
            if props.get("OutlineEnabled") in ("True", True) and "nooutline" not in user_data.lower():
                lines.append("metadata/html_outline = true")
        # ck.Text (src/ui/CKText.js): its fit flags re-run on every setString (BaseNode attaches scripts/common/ck_text.gd)
        ck_fits = []
        frame_event = str(props.get("FrameEvent") or "")
        custom_size = props.get("IsCustomSize") in ("True", True)
        if (frame_event == "ck.Text") if self.ccs_codegen else ("ck.Text" in frame_event):
            lines.append("metadata/ck_text = true")
            ck_fits = _ck_text_fits(user_data, self.ccs_codegen, custom_size)
            if ck_fits:
                lines.append(f'metadata/ck_fit = "{_escape_string(",".join(ck_fits))}"')
                if custom_size:
                    lines.append("metadata/ck_custom_size = true")

        # Alignment
        halign = props.get("HorizontalAlignmentType", "")
        if halign:
            lines.append(f"horizontal_alignment = {halign_to_godot(halign)}")

        valign = props.get("VerticalAlignmentType", "")
        if valign:
            lines.append(f"vertical_alignment = {valign_to_godot(valign)}")

        # Custom-size labels clip to their bounding box (matches Cocos behavior).
        # Only enable autowrap when the rect height fits 2+ lines — otherwise
        # autowrap on a single-line-tall rect splits text onto a 2nd line that
        # clip_text then cuts off entirely (labelName disappearing bug).
        if props.get("IsCustomSize") == "True":
            lines.append("clip_text = true")
            _font_size_for_wrap = int(props.get("FontSize", 14))
            # fitMultipleLine: the font shrinks until the wrapped text fits the box (Cocos wraps a custom-size text)
            if node.size[1] >= _font_size_for_wrap * 2 or "multiple" in ck_fits:
                lines.append("autowrap_mode = 3")
        # Grow direction from the CSD anchor point, so a label whose text needs more room than its rect (an auto-size
        # label, or a custom-size one whose font line height exceeds the box: Godot grows a Control to its minimum
        # size) expands around its anchor point like Cocos keeps it (mirrors Cocos ratio-based AnchorPoint).
        # GROW_DIRECTION_BEGIN=0, END=1, BOTH=2
        ax, ay = node.anchor
        grow_h = 2 if 0.0 < ax < 1.0 else (0 if ax >= 1.0 else 1)
        grow_v = 2 if 0.0 < ay < 1.0 else (1 if ay >= 1.0 else 0)
        # Note: Cocos ay=1.0 (top-anchor, Y-up) -> in Godot Y-down this is the
        # TOP edge -> label should grow DOWNWARD = GROW_DIRECTION_END (1).
        #       Cocos ay=0.0 (bottom-anchor) -> Godot bottom -> grow UP = BEGIN (0).
        # (emitted in this order since the first version: the non-BOTH directions first)
        for key, val in sorted((("grow_horizontal", grow_h), ("grow_vertical", grow_v)), key=lambda kv: kv[1] == 2):
            lines.append(f"{key} = {val}")

        # LabelSettings sub-resource
        font_id = None
        fres = props.get("FontResource")
        if isinstance(fres, dict) and fres.get("Path"):
            font_id = self.res.get_id(fres["Path"])
            if font_id is not None:
                self._used_ext_ids.add(font_id)

        font_size = int(props.get("FontSize", 14))

        outline_enabled = props.get("OutlineEnabled", "False") == "True"
        # Cocos OutlineSize renders visibly thicker than Godot's outline_size.
        # Scale up to match the original Cocos look.
        # Cocos Studio omits OutlineSize when it is the default 1: the loaders read a missing one as 1
        # (timelineParser getParam(json["OutlineSize"], 1), ccs-parser `json["OutlineSize"] || 1`)
        outline_size = int(float(props.get("OutlineSize", COCOS_DEFAULT_OUTLINE_SIZE))) * OUTLINE_FACTOR \
            if outline_enabled else 0
        outline_color_data = props.get("OutlineColor")
        outline_color = ""
        if outline_enabled and outline_color_data and isinstance(outline_color_data, dict):
            outline_color = color_to_godot(
                int(outline_color_data.get("R", 0)),
                int(outline_color_data.get("G", 0)),
                int(outline_color_data.get("B", 0)),
                int(outline_color_data.get("A", 255)),
            )
            if outline_size <= 0:
                outline_size = 1
        # ccs-parser BaseParser.getOutlineColor: UserData "stroke:#RRGGBB[AA][@percent]" (an outline colour with alpha)
        # wins over OutlineColor
        if outline_enabled and self.ccs_codegen:
            rgba = _parse_color_hex(_user_data_value(user_data, "stroke"))
            if rgba:
                outline_color = color_to_godot(*rgba)

        shadow_enabled = props.get("ShadowEnabled", "False") == "True"
        # Cocos is Y-up (negative Y = below); Godot is Y-down (positive Y = below).
        # Flip Y so shadow stays on the same visual side.
        # (the layouts always carry both offsets; ccs-parser CCUITextParser reads `ShadowOffsetY || -2`, so an explicit
        # 0 is -2 in the generated _ccs classes, e.g. event36 _txtNote1)
        shadow_y = float(props.get("ShadowOffsetY", 0))
        if self.ccs_codegen and shadow_y == 0:
            shadow_y = -2.0
        shadow_offset = (
            float(props.get("ShadowOffsetX", 0)),
            -shadow_y,
        )
        shadow_color_data = props.get("ShadowColor")
        shadow_color = ""
        if shadow_color_data and isinstance(shadow_color_data, dict) and shadow_enabled:
            shadow_color = color_to_godot(
                int(shadow_color_data.get("R", 0)),
                int(shadow_color_data.get("G", 0)),
                int(shadow_color_data.get("B", 0)),
                int(shadow_color_data.get("A", 255)),
            )

        # Font color from CColor or TextColor nodes
        font_color = ""
        color_props = props.get("TextColor")
        if isinstance(color_props, dict):
            font_color = color_to_godot(
                int(color_props.get("R", 255)),
                int(color_props.get("G", 255)),
                int(color_props.get("B", 255)),
                int(color_props.get("A", 255)),
            )
            node.color = (255, 255, 255, 255)
        elif node.color != (255, 255, 255, 255):
            font_color = color_to_godot(*node.color)
            node.color = (255, 255, 255, 255)

        sid = self.sub_res.add_label_settings(
            font_id, font_size,
            outline_size=outline_size if outline_enabled else 0,
            outline_color=outline_color,
            shadow_offset=shadow_offset,
            shadow_color=shadow_color,
            font_color=font_color,
        )
        lines.append(f'label_settings = SubResource("{sid}")')

    def _emit_button(self, lines: list[str], node: CSDNode):
        """Emit TextureButton properties for non-Scale9 buttons."""
        props = node.properties
        for key, attr in [("NormalFileData", "texture_normal"),
                          ("PressedFileData", "texture_pressed"),
                          ("DisabledFileData", "texture_disabled")]:
            fdata = props.get(key)
            if isinstance(fdata, dict) and fdata.get("Type") != "Default":
                ref = self._texture_ref(fdata.get("Path", ""))
                if ref:
                    lines.append(f'{attr} = {ref}')

        # Prevent Godot from auto-expanding button to texture size.
        # CSD Size defines the node bounds; texture size may differ.
        lines.append("ignore_texture_size = true")
        # Cocos ccui.Button with Scale9=false stretches its texture to fit Size
        # (the background sprite is scaled to the node bounds). STRETCH_SCALE (0)
        # mirrors that. KEEP_CENTERED (3) was wrong — it drew texture at native
        # size, making buttons look bigger than CSD when Size < texture size.
        lines.append("stretch_mode = 0")

    def _emit_button_scale9(self, lines: list[str], node: CSDNode):
        """Emit Button properties for Scale9 buttons with StyleBoxTexture 9-patch."""
        props = node.properties
        # clamped to the size like a NinePatchRect: a StyleBoxTexture's margins are the Button's minimum size, larger
        # margins grew the button past its Cocos size (Cocos squeezes the cap insets instead)
        margins = clamp_nine_patch_margins(scale9_margins(node, self._tex_size(node, "NormalFileData")), node.size[0], node.size[1])
        ml = margins["patch_margin_left"]
        mr = margins["patch_margin_right"]
        mt = margins["patch_margin_top"]
        mb = margins["patch_margin_bottom"]

        # Map CSD button states to Godot Button theme_override_styles
        state_mapping = [
            ("NormalFileData", "normal"),
            ("PressedFileData", "pressed"),
            ("DisabledFileData", "disabled"),
        ]

        # a ccui.Button draws only its state images: a state without one shows the normal image (Cocos keeps the normal
        # renderer), none at all draws nothing -> StyleBoxEmpty instead of Godot's default theme box; no focus frame
        styles = {}
        for csd_key, godot_state in state_mapping:
            fdata = props.get(csd_key)
            if isinstance(fdata, dict) and fdata.get("Type") != "Default":
                ref = self._texture_ref(fdata.get("Path", ""))
                if ref:
                    sid = self.sub_res.add_stylebox_texture(
                        ref, ml, mr, mt, mb
                    )
                    styles[godot_state] = sid
                    lines.append(f'theme_override_styles/{godot_state} = SubResource("{sid}")')
        fallback = None
        if "normal" in styles:
            # hover style = normal to avoid Godot's default hover
            normal_fdata = props.get("NormalFileData")
            ref = self._texture_ref(normal_fdata.get("Path", ""))
            fallback = self.sub_res.add_stylebox_texture(ref, ml, mr, mt, mb)
        for godot_state in ("normal", "pressed", "disabled"):
            if godot_state not in styles:
                sid = fallback or self.sub_res.add_stylebox_empty()
                lines.append(f'theme_override_styles/{godot_state} = SubResource("{sid}")')
        lines.append(f'theme_override_styles/hover = SubResource("{fallback or self.sub_res.add_stylebox_empty()}")')
        lines.append(f'theme_override_styles/focus = SubResource("{self.sub_res.add_stylebox_empty()}")')

    def _emit_progress_bar(self, lines: list[str], node: CSDNode):
        props = node.properties
        fdata = props.get("ImageFileData")
        if isinstance(fdata, dict) and fdata.get("Type") != "Default":
            ref = self._texture_ref(fdata.get("Path", ""))
            if ref:
                lines.append(f'texture_progress = {ref}')

        percent = float(props.get("Percent", props.get("ProgressInfo", 0)))
        lines.append("min_value = 0")
        lines.append("max_value = 100")
        lines.append(f"value = {percent}")

        # Fill direction: Cocos ProgressType → Godot fill_mode
        progress_type = props.get("ProgressType", "")
        if progress_type == "Right_To_Left":
            lines.append("fill_mode = 1")

        # Cocos LoadingBar always stretches texture to fit Size.
        # Godot TextureProgressBar needs nine_patch_stretch to do the same.
        lines.append("nine_patch_stretch = true")
        if props.get("Scale9Enable") == "True":
            margins = scale9_margins(node, self._tex_size(node, "ImageFileData"))
            for csd_key, godot_key in [
                ("patch_margin_left", "stretch_margin_left"),
                ("patch_margin_right", "stretch_margin_right"),
                ("patch_margin_top", "stretch_margin_top"),
                ("patch_margin_bottom", "stretch_margin_bottom"),
            ]:
                val = margins[csd_key]
                if val > 0:
                    lines.append(f"{godot_key} = {val}")

    def _emit_checkbox(self, lines: list[str], node: CSDNode):
        props = node.properties
        mapping = [
            ("BackGroundFileData", "texture_unchecked"),
            ("BackGroundSelectedFileData", "texture_checked"),
            ("BackGroundDisabledFileData", "texture_disabled"),
            ("FrontCrossFileData", "texture_checked"),
            ("FrontCrossDisabledFileData", "texture_disabled"),
        ]
        for key, attr in mapping:
            fdata = props.get(key)
            if isinstance(fdata, dict) and fdata.get("Type") != "Default":
                ref = self._texture_ref(fdata.get("Path", ""))
                if ref:
                    lines.append(f'{attr} = {ref}')

        if props.get("SelectedState", "False") == "True" or props.get("IsChecked", "False") == "True":
            lines.append("pressed = true")
        # the theme's check icon can be larger than the Cocos size: grow around the anchor point like a label
        ax, ay = node.anchor
        lines.append(f"grow_horizontal = {2 if 0.0 < ax < 1.0 else (0 if ax >= 1.0 else 1)}")
        lines.append(f"grow_vertical = {2 if 0.0 < ay < 1.0 else (1 if ay >= 1.0 else 0)}")

    def _emit_scroll_container(self, lines: list[str], node: CSDNode):
        if node.properties.get("ClipAble") == "True":
            lines.append("clip_contents = true")

        # The scrolling axis is SHOW_NEVER (3): a Cocos ScrollView draws its scroll bar over the content, a visible
        # Godot bar takes room -> the container's minimum size (content + bar) exceeded the Cocos size and the
        # ScrollContainer grew by the bar width (its anchor point moved 4 px). Scripts that keep a bar set it.
        # The other axis is DISABLED (0), unless the inner container is larger than the view on it: a disabled axis
        # makes the content's size the container's minimum size (the container grew to the inner width); Cocos
        # keeps the view size and clips -> SHOW_NEVER there too.
        scroll_dir = node.properties.get("ScrollDirectionType", "Vertical")
        inner = node.properties.get("InnerNodeSize")
        inner_w = float(inner.get("Width", 0)) if isinstance(inner, dict) else 0.0
        inner_h = float(inner.get("Height", 0)) if isinstance(inner, dict) else 0.0
        if scroll_dir == "Horizontal":
            lines.append("horizontal_scroll_mode = 3")
            lines.append(f"vertical_scroll_mode = {3 if inner_h > node.size[1] + 0.5 else 0}")
        else:
            lines.append(f"horizontal_scroll_mode = {3 if inner_w > node.size[0] + 0.5 else 0}")
            lines.append("vertical_scroll_mode = 3")

    def _panel_has_background(self, node: CSDNode) -> bool:
        has_combo = _has_bg_color_type(node)
        bg_alpha = int(node.properties.get("BackColorAlpha", 255 if has_combo else 0))
        if bg_alpha > 0 and has_combo:
            return True

        bg_file = node.properties.get("BackGroundFileData")
        if isinstance(bg_file, dict) and bg_file.get("Type") != "Default":
            return True

        return False

    def _emit_panel(self, lines: list[str], node: CSDNode):
        if node.properties.get("ClipAble") == "True":
            lines.append("clip_contents = true")

        # Background color via StyleBox
        # Cocos defaults BackColorAlpha to 255 when omitted and ComboBoxIndex is set
        has_combo = _has_bg_color_type(node)
        bg_alpha = int(node.properties.get("BackColorAlpha", 255 if has_combo else 0))
        single_color = node.properties.get("SingleColor")
        color_info = None
        if isinstance(single_color, dict) and bg_alpha > 0:
            color_info = single_color
        elif isinstance(node.properties.get("FirstColor"), dict) and bg_alpha > 0:
            color_info = node.properties.get("FirstColor")

        if not has_combo or (self.ccs_codegen and "IgnoreFill" in _user_data(node)):
            # Panels without ComboBoxIndex in Cocos should not receive a filled background in Godot.
            # ccs-parser BaseParser.parseLayoutBgr: UserData "IgnoreFill" -> no background colour / image
            bg_color = "Color(1, 1, 1, 0)"
        elif color_info is not None:
            bg_color = color_to_godot(
                int(color_info.get("R", 150)),
                int(color_info.get("G", 200)),
                int(color_info.get("B", 255)),
                bg_alpha,
            )
        elif bg_alpha > 0:
            # ComboBoxIndex present with alpha but no explicit color — Cocos defaults to black
            bg_color = color_to_godot(0, 0, 0, bg_alpha)
        else:
            bg_color = "Color(1, 1, 1, 0)"

        sid = self.sub_res.add_stylebox_flat(bg_color)
        lines.append(f'theme_override_styles/panel = SubResource("{sid}")')

    def _emit_sprite(self, lines: list[str], node: CSDNode):
        fdata = node.properties.get("FileData")
        if isinstance(fdata, dict) and fdata.get("Type") != "Default" and not self._no_texture(node):
            ref = self._texture_ref(fdata.get("Path", ""), node)
            if ref:
                lines.append(f'texture = {ref}')

    def _assemble(self) -> str:
        """Assemble final TSCN text."""
        parts = []

        # Header — only include ext_resources actually used by this file
        all_ext = self.res.get_all()
        ext_resources = [(rid, rtype, rpath) for rid, rtype, rpath in all_ext
                         if rid in self._used_ext_ids]
        sub_resources = self.sub_res.get_all()
        has_script = self._script_info is not None
        # Animation sub_resources (Animation + AnimationLibrary) aren't in sub_res
        # registry because their values are multi-line blocks that don't fit the
        # k=v shape — count them here so load_steps is correct.
        anim_sub_count = 2 if self._anim_subres_block else 0
        load_steps = (
            len(ext_resources)
            + len(sub_resources)
            + anim_sub_count
            + (1 if has_script else 0)
            + 1
        )
        parts.append(f"[gd_scene load_steps={load_steps} format=3]")
        parts.append("")

        # Script ext_resource (preserved from existing tscn)
        if self._script_info:
            uid, path, _old_ext_id = self._script_info
            # Use the ID from register_script() so it matches the node reference
            script_rid = self.res.get_id(path)
            if script_rid is not None:
                uid_part = f' uid="{uid}"' if uid else ""
                parts.append(f'[ext_resource type="Script"{uid_part} path="{path}" id="{script_rid}"]')

        # External resources
        for rid, rtype, rpath in ext_resources:
            parts.append(f'[ext_resource type="{rtype}" path="{rpath}" id="{rid}"]')
        if ext_resources or has_script:
            parts.append("")

        # Sub-resources
        for sid, stype, sprops in sub_resources:
            parts.append(f'[sub_resource type="{stype}" id="{sid}"]')
            for k, v in sprops.items():
                parts.append(f"{k} = {v}")
            parts.append("")

        # Animation sub-resources (must come before the AnimationPlayer node references them).
        if self._anim_subres_block:
            parts.append(self._anim_subres_block)
            parts.append("")

        # Nodes
        for section in self._node_sections:
            parts.append(section)
            parts.append("")

        # AnimationPlayer node — placed last so its NodePath references resolve.
        if self._anim_node_block:
            parts.append(self._anim_node_block)
            parts.append("")

        return "\n".join(parts)


def _is_layout(path: str) -> bool:
    """ProjectNode target: .csd source or published .json layout (ICA runtime uses the JSON)."""
    return path.lower().endswith((".csd", ".json"))


def _int_or(value, default: int) -> int:
    try:
        return int(value)
    except (TypeError, ValueError):
        return default


def _sanitize_name(name: str) -> str:
    """Sanitize node name for Godot (remove invalid chars)."""
    if not name:
        return "Node"
    # Replace characters that are invalid in Godot node names
    return name.replace("/", "_").replace(".", "_").replace(" ", "_")


def _dedupe_sibling_names(node: CSDNode) -> None:
    """Cocos Studio allows siblings with the same name (Event22Tutorial _imgStep_3 x2, CCFinishAlbumPopup _btnClaim x2).
    The generated _ccs JS assigns this.<name> once per node, so the LAST one is what the client code holds: it keeps
    the name, the earlier ones become <name>_dup<k> (k = 1, 2... in document order). layout_diff.gd applies the same
    rule when it matches the JSON nodes."""
    groups: dict[str, list[CSDNode]] = {}
    for c in node.children:
        groups.setdefault(_sanitize_name(c.name), []).append(c)
    taken = set(groups)
    for name, same in groups.items():
        k = 0
        for c in same[:-1]:
            k += 1
            while f"{name}_dup{k}" in taken:
                k += 1
            c.name = f"{name}_dup{k}"
            taken.add(c.name)
    for c in node.children:
        _dedupe_sibling_names(c)


def _escape_string(s: str) -> str:
    """Escape string for TSCN format."""
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def node2d_child_shift(node) -> tuple[float, float]:
    """Godot local position of the Cocos point (0, h) of a Sprite2D / Node2D parent: its top-left corner seen from
    its origin (= its anchor point), (-ax * w, -(1 - ay) * h). Cocos children are placed from the bottom-left."""
    w, h = node.size
    ax, ay = node.anchor
    return (-ax * w, -(1.0 - ay) * h)


class SkewCtx:
    """Descendants of a skewed Control. A Control cannot skew (converter: metadata/skew_rad, a shader skews only the
    node's own drawing) and keeps the rotation RotationSkewY; Cocos maps the whole subtree through the skew matrix
    (cocos2d Node transform, y up: x axis (cos -ry, sin -ry) * scaleX, y axis (-sin -rx, cos -rx) * scaleY, around the
    anchor point). Each descendant gets the Godot (y down) shift that puts its anchor point where Cocos draws it, so
    the positions match; the descendants' drawing is still not skewed.
    L = S^-1 R^-1 M S - I (skewed node frame) gives the extra offset of a point q there: L (q - anchor); each node gets
    L (q - q_parent) on top of what its moved parent already carries."""

    def __init__(self, L, lin, origin, q_parent):
        self.L, self.lin, self.origin, self.q_parent = L, lin, origin, q_parent

    @staticmethod
    def of(node):
        w, h = node.size
        ax, ay = node.anchor
        sx, sy = node.scale
        rx, ry = math.radians(-node.rotation), math.radians(-node.rotation_skew_y)
        m = ((math.cos(ry), -math.sin(rx)), (math.sin(ry), math.cos(rx)))  # M (columns x axis, y axis)
        r_inv = ((math.cos(ry), math.sin(ry)), (-math.sin(ry), math.cos(ry)))  # R(ry)^-1
        a = _mul(r_inv, m)
        if sx == 0 or sy == 0:
            a = ((1.0, 0.0), (0.0, 1.0))
        else:
            a = ((a[0][0], a[0][1] * sy / sx), (a[1][0] * sx / sy, a[1][1]))  # S^-1 A S
        L = ((a[0][0] - 1.0, a[0][1]), (a[1][0], a[1][1] - 1.0))
        return SkewCtx(L, ((1.0, 0.0), (0.0, 1.0)), (0.0, 0.0), (ax * w, ay * h))

    def _q(self, node):
        px, py = node.position
        return (self.origin[0] + self.lin[0][0] * px + self.lin[0][1] * py,
                self.origin[1] + self.lin[1][0] * px + self.lin[1][1] * py)

    def shift(self, node):
        q = self._q(node)
        d = (q[0] - self.q_parent[0], q[1] - self.q_parent[1])
        ex = (self.L[0][0] * d[0] + self.L[0][1] * d[1], self.L[1][0] * d[0] + self.L[1][1] * d[1])
        det = self.lin[0][0] * self.lin[1][1] - self.lin[0][1] * self.lin[1][0]
        if abs(det) < 1e-9:
            return (0.0, 0.0)
        lx = (self.lin[1][1] * ex[0] - self.lin[0][1] * ex[1]) / det  # back to the parent's frame
        ly = (-self.lin[1][0] * ex[0] + self.lin[0][0] * ex[1]) / det
        return (lx, -ly)

    def child(self, node):
        """context for the children of node (a descendant of the skewed Control)"""
        q = self._q(node)
        sx, sy = node.scale
        r = math.radians(-node.rotation_skew_y)
        rs = ((math.cos(r) * sx, -math.sin(r) * sy), (math.sin(r) * sx, math.cos(r) * sy))
        lin = _mul(self.lin, rs)
        w, h = node.size
        ax, ay = node.anchor
        origin = (q[0] - lin[0][0] * ax * w - lin[0][1] * ay * h, q[1] - lin[1][0] * ax * w - lin[1][1] * ay * h)
        return SkewCtx(self.L, lin, origin, q)


def _mul(a, b):
    return ((a[0][0] * b[0][0] + a[0][1] * b[1][0], a[0][0] * b[0][1] + a[0][1] * b[1][1]),
            (a[1][0] * b[0][0] + a[1][1] * b[1][0], a[1][0] * b[0][1] + a[1][1] * b[1][1]))


_SHIFT_RE = re.compile(r"^(position|offset_left|offset_right|offset_top|offset_bottom) = (.*)$")
_VEC_RE = re.compile(r"^Vector2\(([-\d.e+]+), ([-\d.e+]+)\)$")


def _shift_layout_line(line: str, sx: float, sy: float) -> str:
    m = _SHIFT_RE.match(line)
    if not m:
        return line
    key, val = m.group(1), m.group(2)
    if key == "position":
        vm = _VEC_RE.match(val)
        if not vm:
            return line
        return f"position = Vector2({float(vm.group(1)) + sx:.5g}, {float(vm.group(2)) + sy:.5g})"
    d = sx if key in ("offset_left", "offset_right") else sy
    return f"{key} = {float(val) + d:.5g}"


def _user_data(node) -> str:
    v = node.properties.get("UserData")
    return v if isinstance(v, str) else ""


def _user_data_value(user_data: str, key: str) -> str:
    """BaseParser.getUserDataValue: the value of a "key:value" token of the comma-separated UserData ("" when absent)"""
    for token in user_data.split(","):
        token = token.strip()
        if token.lower().startswith(key.lower() + ":"):
            return token[len(key) + 1:].strip()
    return ""


def _parse_color_hex(value: str):
    """ParserUtils.parseColorHex: #RRGGBB / #RRGGBBAA / #RRGGBB@<opacity %> -> (r, g, b, a), None when invalid"""
    s = (value or "").strip()
    if not s:
        return None
    alpha_pct = None
    if "@" in s:
        s, pct = s.split("@", 1)
        m = re.match(r"\s*([-+]?\d*\.?\d+)", pct)
        if not m:
            return None
        alpha_pct = max(0.0, min(100.0, float(m.group(1))))
        s = s.strip()
    if s.startswith("#"):
        s = s[1:]
    if not re.fullmatch(r"[0-9a-fA-F]+", s) or len(s) not in (6, 8):
        return None
    r, g, b = int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16)
    a = int(s[6:8], 16) if len(s) == 8 else 255
    if alpha_pct is not None:
        a = int(alpha_pct * 255 / 100 + 0.5)  # Math.round
    return (r, g, b, a)


def _ck_text_fits(user_data: str, ccs_codegen: bool, custom_size: bool) -> list[str]:
    """ck.Text auto-fits from UserData.
    ccs-parser CKTextParser.parseFitCustomSize: the first of fitSingleLine / fitMultipleLine / fitTextWidth[:N] /
    ellipsis[:str]. Published layouts (timelineParser-2.x initText): fitSingleLine and / or fitMultipleLine.
    The single / multiple / ellipsis fits work on the custom size (ck.Text __customSize: an auto-size text has none, the
    JS warns and skips), so they are kept for custom-size texts only."""
    if not user_data:
        return []
    if not ccs_codegen:
        fits = [f for f, flag in (("single", "fitSingleLine"), ("multiple", "fitMultipleLine")) if flag in user_data]
        return fits if custom_size else []
    if "fitSingleLine" in user_data:
        return ["single"] if custom_size else []
    if "fitMultipleLine" in user_data:
        return ["multiple"] if custom_size else []
    if "fitTextWidth" in user_data:
        m = re.search(r"fitTextWidth:(\d+)", user_data)
        return [f"width:{m.group(1) if m else -1}"]
    if "ellipsis" in user_data:
        m = re.search(r"ellipsis:(.*?)(?:,|$)", user_data)
        val = m.group(1).strip().strip("\"'") if m else ""
        return [f"ellipsis:{val}" if val else "ellipsis"] if custom_size else []
    return []


def _is_local_texture(node) -> bool:
    """ccs-parser UserData "LocalTexture": the image is a loose file (UIUtils.setImageTexture(img, file, true))"""
    return "LocalTexture" in str(node.properties.get("UserData", "") or "")

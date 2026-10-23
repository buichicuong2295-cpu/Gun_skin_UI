"""Property mapping and coordinate transforms from CSD to Godot TSCN."""

from nodes import CSDNode


def flip_y(cocos_y: float, parent_h: float, node_h: float, anchor_y: float) -> float:
    """Convert Cocos Y (bottom-left origin) to Godot Y (top-left origin).

    In Cocos, Position is relative to parent with anchor offset already applied.
    The position represents where the anchor point of the node is placed.
    Godot uses top-left corner as position reference.
    """
    # cocos_y is the Y of the anchor point from parent's bottom-left
    # Convert to top-left: godot_anchor_y = parent_h - cocos_y
    # Then offset to get top-left corner: godot_y = godot_anchor_y - anchor_y * node_h
    # But Godot measures from top, so: godot_y = parent_h - cocos_y - (1 - anchor_y) * node_h
    # Simplified: the top-left corner in Godot coords
    return parent_h - cocos_y - node_h * (1.0 - anchor_y)


def calc_offsets(node: CSDNode, parent_h: float) -> tuple[float, float, float, float]:
    """Calculate Godot offset_left, offset_top, offset_right, offset_bottom.

    Returns (left, top, right, bottom).
    """
    w, h = node.size
    ax, ay = node.anchor
    px, py = node.position

    left = px - ax * w
    top = flip_y(py, parent_h, h, ay)
    right = left + w
    bottom = top + h

    return left, top, right, bottom


def calc_raw_offsets(node: CSDNode, parent_h: float) -> tuple[float, float, float, float]:
    """Calculate Godot offset values from raw Cocos position without anchor adjustment."""
    w, h = node.size
    px, py = node.position

    left = px
    top = parent_h - py
    right = left + w
    bottom = top + h

    return left, top, right, bottom


def calc_anchors_from_percent(node: CSDNode) -> dict[str, float]:
    """Calculate Godot anchor values from CSD PrePosition/PreSize for percent-positioned nodes."""
    props = {}
    ppx, ppy = node.pre_position
    psx, psy = node.pre_size
    ax, ay = node.anchor

    if node.percent_x:
        # Anchor X: the anchor point is at ppx fraction of parent width
        props["anchor_left"] = ppx - ax * psx if node.percent_w else ppx
        props["anchor_right"] = ppx + (1.0 - ax) * psx if node.percent_w else ppx

    if node.percent_y:
        # Anchor Y: CSD ppy is from bottom, Godot from top → flip
        godot_ppy = 1.0 - ppy
        props["anchor_top"] = godot_ppy - (1.0 - ay) * psy if node.percent_h else godot_ppy
        props["anchor_bottom"] = godot_ppy + ay * psy if node.percent_h else godot_ppy

    return props


def _f(v, default: float = 0.0) -> float:
    try:
        return float(v)
    except (TypeError, ValueError):
        return default


def cocos_layout_axis(node: CSDNode, axis: str) -> tuple[float, float, float, float]:
    """Godot (anchor_min, anchor_max, offset_min, offset_max) for one axis, reproducing
    ccui.LayoutComponent.refreshLayout (frameworks/cocos2d-html5/extensions/ccui/layouts/UILayoutComponent.js)
    with the flag rules of its setters and of timelineParser-2.x setLayoutComponent:
      * an edge (Left/Right/Both) disables position percent; StretchXEnable wins over PercentXEnable
      * NONE edge, no percent: position is kept as designed, i.e. from the LEFT / from the BOTTOM (Cocos y up)
    Position of the anchor point and size are linear in the parent size P: value = coef * P + const.
    axis "x": Godot min/max = left/right; axis "y": Godot min/max = top/bottom (y down, converted from Cocos y up).
    """
    p = node.properties
    if axis == "x":
        edge = p.get("HorizontalEdge", "")
        use_pos_pct, use_size_pct = node.percent_x, node.percent_w
        stretch = p.get("StretchWidthEnable") == "True"
        m_low, m_high = _f(p.get("LeftMargin")), _f(p.get("RightMargin"))
        pos, size, anchor = node.position[0], node.size[0], node.anchor[0]
        pp, ps = node.pre_position[0], node.pre_size[0]
        low_edge, high_edge, both_edge = "LeftEdge", "RightEdge", "BothEdge"
    else:
        edge = p.get("VerticalEdge", "")
        use_pos_pct, use_size_pct = node.percent_y, node.percent_h
        stretch = p.get("StretchHeightEnable") == "True"
        m_low, m_high = _f(p.get("BottomMargin")), _f(p.get("TopMargin"))
        pos, size, anchor = node.position[1], node.size[1], node.anchor[1]
        pp, ps = node.pre_position[1], node.pre_size[1]
        low_edge, high_edge, both_edge = "BottomEdge", "TopEdge", "BothEdge"

    if edge not in (low_edge, high_edge, both_edge):
        edge = ""  # NONE
    else:
        use_pos_pct = False
    if stretch:
        use_size_pct = False

    # size(P) = sc * P + sk
    if edge == both_edge and stretch:
        sc, sk = 1.0, -m_low - m_high
    elif stretch or use_size_pct:
        sc, sk = ps, 0.0
    else:
        sc, sk = 0.0, size

    # anchor-point position(P) = pc * P + pk   (Cocos: from the low side, left / bottom)
    if edge == low_edge or (edge in ("", both_edge) and stretch):
        pc, pk = anchor * sc, m_low + anchor * sk
    elif edge == high_edge:
        pc, pk = 1.0 - (1.0 - anchor) * sc, -m_high - (1.0 - anchor) * sk
    elif use_pos_pct or edge == both_edge:
        pc, pk = pp, 0.0
    else:
        pc, pk = 0.0, pos

    # low/high edges of the node, Cocos space
    low_c, low_k = pc - anchor * sc, pk - anchor * sk
    high_c, high_k = low_c + sc, low_k + sk
    if axis == "x":
        return low_c, high_c, low_k, high_k
    # Godot y from the top: y = P - cocos_y  -> top edge comes from Cocos' high edge
    return 1.0 - high_c, 1.0 - low_c, -high_k, -low_k


def color_to_godot(r: int, g: int, b: int, a: int) -> str:
    """Convert RGBA (0-255) to Godot Color string."""
    return f"Color({r / 255:.5g}, {g / 255:.5g}, {b / 255:.5g}, {a / 255:.5g})"


def has_non_white_color(node: CSDNode) -> bool:
    """Check if color (CColor tint × node Alpha) is not default white."""
    r, g, b, a = node.color
    combined_a = a * node.opacity // 255
    return (r, g, b, combined_a) != (255, 255, 255, 255)


def combined_alpha(node: CSDNode) -> int:
    """CColor.A × node.Alpha → final modulate alpha (0-255)."""
    return node.color[3] * node.opacity // 255


def halign_to_godot(csd_align: str) -> int:
    """Convert CSD HorizontalAlignmentType to Godot enum value."""
    return {"HT_Left": 0, "HT_Center": 1, "HT_Right": 2}.get(csd_align, 0)


def valign_to_godot(csd_align: str) -> int:
    """Convert CSD VerticalAlignmentType to Godot enum value."""
    return {"VT_Top": 0, "VT_Center": 1, "VT_Bottom": 2}.get(csd_align, 0)


def scale9_margins(node: CSDNode, tex_size: tuple[int, int] | None = None) -> dict[str, int]:
    """Extract Scale9/NinePatch margins from CSD node properties.

    LeftEage/RightEage/TopEage/BottomEage (the .csd); the published JSON may only carry the cap insets rect
    Scale9OriginX/Y + Scale9Width/Height (ccui capInsets): left / top = origin, right / bottom = the texture's
    size - origin - width / height (tex_size)."""
    props = node.properties
    eages = ("LeftEage", "RightEage", "TopEage", "BottomEage")
    left = int(float(props.get("LeftEage", 0)))
    right = int(float(props.get("RightEage", 0)))
    top = int(float(props.get("TopEage", 0)))
    bottom = int(float(props.get("BottomEage", 0)))
    # an origin of 0 is left out of the JSON (black_friday Event16Layer _imgBg: only Scale9OriginY / Width / Height)
    scale9_keys = ("Scale9OriginX", "Scale9OriginY", "Scale9Width", "Scale9Height")
    if not any(k in props for k in eages) and any(k in props for k in scale9_keys) and tex_size:
        ox, oy = float(props.get("Scale9OriginX", 0)), float(props.get("Scale9OriginY", 0))
        sw, sh = float(props.get("Scale9Width", 0)), float(props.get("Scale9Height", 0))
        left, top = int(ox), int(oy)
        right = max(0, int(tex_size[0] - ox - sw))
        bottom = max(0, int(tex_size[1] - oy - sh))

    return {
        "patch_margin_left": left,
        "patch_margin_right": right,
        "patch_margin_top": top,
        "patch_margin_bottom": bottom,
    }


def clamp_nine_patch_margins(margins: dict[str, int], width: float, height: float) -> dict[str, int]:
    """Clamp 9-patch margins so they never exceed the node size."""
    def clamp_pair(a: int, b: int, max_size: float) -> tuple[int, int]:
        total = a + b
        if total <= max_size or total == 0:
            return a, b
        # Cocos scales both caps down to fit (Scale9Sprite xScale / yScale < 1): the frame drawn whole, squeezed. Godot
        # keeps margins 1:1, so clamped caps dropped the middle of the frame (GuiChat tab buttons): no slicing instead.
        if max_size > 0:
            return 0, 0
        ratio = max_size / total
        a_new = int(round(a * ratio))
        b_new = int(round(max_size - a_new))
        if a_new + b_new > max_size:
            if a_new >= b_new:
                a_new = max(0, a_new - 1)
            else:
                b_new = max(0, b_new - 1)
        return a_new, b_new

    left, right = clamp_pair(margins["patch_margin_left"], margins["patch_margin_right"], width)
    top, bottom = clamp_pair(margins["patch_margin_top"], margins["patch_margin_bottom"], height)

    return {
        "patch_margin_left": left,
        "patch_margin_right": right,
        "patch_margin_top": top,
        "patch_margin_bottom": bottom,
    }


def pivot_offset(node: CSDNode) -> tuple[float, float]:
    """Calculate Godot absolute pivot_offset (pixels) from CSD AnchorPoint."""
    ax, ay = node.anchor
    w, h = node.size
    # Godot pivot is from top-left, CSD anchor Y is from bottom
    return (ax * w, (1.0 - ay) * h)



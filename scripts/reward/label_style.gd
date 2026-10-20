## LabelStyle — ccui.Text style setters (setFontSize / setTextColor / enableOutline / enableShadow) for converted
## Labels; edits the label's own LabelSettings copy (Utility._settings).
class_name LabelStyle
extends RefCounted


static func setFontSize(label: Label, size: int) -> void:
	if is_instance_valid(label):
		Utility._settings(label).font_size = size
		label.remove_meta(&"_defaultFontSize")  # TextUtils.fitTextWidth starts from the new size


static func setTextColor(label: Label, color: Color) -> void:
	Utility.setTextColor(label, color)


static func enableOutline(label: Label, color: Color, size: int) -> void:
	Utility.setOutline(label, color, size)


## enableShadow(color, cc.size(dx, dy), blur): Cocos offset is y up
static func enableShadow(label: Label, color: Color, offset: Vector2 = Vector2(2, -2), _blur: float = 0) -> void:
	if not is_instance_valid(label):
		return
	var s := Utility._settings(label)
	s.shadow_color = color
	s.shadow_offset = Vector2(offset.x, -offset.y)
	s.shadow_size = 0


## Cocos setAnchorPoint(ax, ay) (y up): the node keeps its Cocos position, so it moves around the new anchor
static func setAnchorPoint(node: Control, ax: float, ay: float) -> void:
	var cx := UIUtils.getCocosX(node)
	var parent := node.get_parent() as Control
	var cy := (parent.size.y if parent else 0.0) - (node.position.y + node.pivot_offset.y)
	node.pivot_offset = Vector2(ax * node.size.x, (1.0 - ay) * node.size.y)
	node.position = Vector2(cx - node.pivot_offset.x, (parent.size.y if parent else 0.0) - cy - node.pivot_offset.y)

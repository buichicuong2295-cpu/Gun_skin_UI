## GuildInfoUi — helpers of the guild search / info / location views (no JS counterpart as such):
## UIUtils.setContainer for the zero-size converted widgets, UIUtils.createMileStoneSlot, the title slot of the
## search list, ActionUtils.createHorizontalShake, ItemCell.addGlowYellow, and calls to views of other groups by
## name (a view not ported yet: the "unavailable" popup instead of a parse error).
class_name GuildInfoUi
extends RefCounted

## the frames the _ccs ctors (src/game/_ccs/guild/info.js, location.js) set with UIUtils.setImageTexture; the
## converted layouts carry none for the "guild-info/..." ones (applyTextures sets them all)
const TEXTURES := {
	"GuildGetContributeGuildPopup": [
		["_imgPopup", "popup_02.png"],
		["_iconNoc", "guild-shop/noc_cay_cuoc.png"],
		["_imgButton", "guild-contribute/btn_green.png"],
		["_imgContributeIcon", "guild_contribute_point.png"],
		["_imgButton", "guild-contribute/btn_green.png"],
		["_imgQuestIcon", "guild-quest/icon_Quest.png"],
	],
	"GuildLevelProgressWidget": [
		["_imgLevelProgressBg", "guild-info/XP_progress_2.png"],
		["_imgProgressBar", "guild-info/XP_progress_1.png"],
		["_imgXpIcon", "guild-info/icon_XP.png"],
	],
	"GuildLevelUpBenefitWidget": [
		["_imgIconBg", "guild-level-up/benefit-frame-3.png"],
		["_imgIcon", "guild-level-up/benefit-member-icon.png"],
	],
	"GuildLevelUpPopup": [
		["_imgHeader", "guild-level-up/congrat-frame-title.png"],
		["_imgTextCongrat", "ChucMung_11.png"],
		["_imgPopup", "guild-level-up/congrat-popup.png"],
		["_imgLight", "guild-level-up/congrat-popup-light.png"],
		["_imgFrame", "guild-level-up/level_frame.png"],
		["_imgBenefitBg", "guild-level-up/benefit-frame.png"],
	],
	"GuildLocationSelectWidget": [
		["_imgBackground", "guild-info/frame_location_2.png"],
		["_imgBackground2", "guild-info/frame_location_2.png"],
		["_imgArrow", "guild-info/icon_location_popout.png"],
		["_imgLocationIcon", "guild-info/icon_location_1.png"],
	],
	"GuildLocationWidget": [
		["_imgBackground", "guild-info/frame_location_3.png"],
		["_imgArrow", "guild-info/icon_location_2.png"],
	],
}


## the k-th node named N of the layout (nested layouts excluded) gets the k-th frame listed for N; a node the
## converter hid for want of a texture (self_modulate alpha 0) shows again
static func applyTextures(node: BaseNode, layout: String) -> void:
	var pairs: Array = TEXTURES.get(layout, [])
	var root := node.getRootNode()
	if pairs.is_empty() or root == null:
		return
	var byName := {}
	for c in root.find_children("*", "", true, false):
		if c.owner != root and c.owner != null:
			continue  # a nested layout's node
		var nm := String(c.name)
		if not byName.has(nm):
			byName[nm] = []
		byName[nm].append(c)
	var used := {}
	for p in pairs:
		var list: Array = byName.get(p[0], [])
		var k: int = used.get(p[0], 0)
		used[p[0]] = k + 1
		var tex := ResMgr.getTexture(p[1])
		if k >= list.size() or tex == null:
			continue
		var n: Node = list[k]
		if n is CanvasItem:
			(n as CanvasItem).self_modulate.a = 1
		if n is TextureRect:
			(n as TextureRect).texture = tex
		elif n is NinePatchRect:
			(n as NinePatchRect).texture = tex


## UIUtils.setContainer(widget, container) for a converted widget whose root is a zero-size node with the container
## centred on it: the widget takes the container's size, the container sits at the widget's top-left
static func setContainer(w: BaseNode, container: Control) -> void:
	var root := w.getRootNode()
	var sz := container.size
	w.size = sz
	w.custom_minimum_size = sz
	w.pivot_offset = container.pivot_offset
	if root:
		root.position = -container.position


## UIUtils.createMileStoneSlot(size): an empty widget of that size (a list item) holding the milestone at its centre
static func createMileStoneSlot(sz: Vector2, milestone: Control = null) -> Control:
	var slot := Control.new()
	slot.size = sz
	slot.custom_minimum_size = sz
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	if milestone:
		slot.add_child(milestone)
		milestone.position = sz * 0.5
	return slot


## GuildSearchInfoPopup.createTitleSlot: a centred brown title (25, shadow) at 45 % of the slot height (y up)
static func createTitleSlot(content: String, width: float, height: float) -> Control:
	var slot := createMileStoneSlot(Vector2(width, height))
	var title := Utility.createText(content, 25)
	title.name = "_title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	LabelStyle.setTextColor(title, Color("#7F3F24"))
	LabelStyle.enableShadow(title, Color("#F9EFD9"), Vector2(0, -1))
	title.size = Vector2(width, height)
	title.position = Vector2(0, height * 0.05)
	slot.add_child(title)
	return slot


## ActionUtils.createHorizontalShake(nShake, time, ...): shake left / right around the current x, back to it
static func shake(node: Control, nShake: int = 2, time: float = 0.1, dx: float = 5) -> void:
	if not is_instance_valid(node):
		return
	if node.has_meta(&"_shakeX"):
		node.position.x = node.get_meta(&"_shakeX")
	var x := node.position.x
	node.set_meta(&"_shakeX", x)
	var t := node.create_tween()
	for i in nShake:
		t.tween_property(node, "position:x", x - dx, time * 0.25)
		t.tween_property(node, "position:x", x + dx, time * 0.5)
		t.tween_property(node, "position:x", x, time * 0.25)
	t.tween_callback(func(): node.remove_meta(&"_shakeX"))


## ItemCell.addGlowYellow(dScale): two rotating glows behind the item
static func addGlowYellow(cell: ItemCell, dScale: float = 1.0) -> void:
	var img := cell.getImgItem()
	var c := img.position + img.size * 0.5 if img else Vector2.ZERO
	var specs := [["wheel_eff_congrate.png", 0.7, 10.0], ["wheel_eff_congrate2.png", 1.4, -10.0]]
	for i in specs.size():
		var tex := ResMgr.getTexture(specs[i][0])
		if tex == null:
			continue
		var glow := TextureRect.new()
		glow.name = "glowYellow_%d" % (i + 1)
		glow.texture = tex
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.size = tex.get_size()
		glow.pivot_offset = glow.size * 0.5
		glow.scale = Vector2.ONE * float(specs[i][1]) * dScale
		var parent: Control = img.get_parent() if img else cell
		glow.position = c - glow.pivot_offset
		parent.add_child(glow)
		parent.move_child(glow, 0)
		var t := glow.create_tween().set_loops()
		t.tween_property(glow, "rotation", TAU * signf(specs[i][2]), absf(specs[i][2])).as_relative()


## a static method of a view by its class name (views of other groups may still be missing)
static func callView(className: String, method: String, args: Array = []) -> Variant:
	for c in ProjectSettings.get_global_class_list():
		if str(c["class"]) == className:
			var script := load(str(c["path"])) as Script
			if script and script.has_method(method):
				return script.callv(method, args)
	PopupManager.showPopupUnavailable()
	return null


## Utility.creatEditBox over a frame: a GuildEditBox filling it
static func createEditBox(frame: Control, fontSize: int, color: Color, delegate: Object) -> GuildEditBox:
	var e := GuildEditBox.new()
	e.setup(fontSize, color)
	e.size = frame.size
	e.position = Vector2.ZERO
	frame.add_child(e)
	e.setDelegate(delegate)
	return e

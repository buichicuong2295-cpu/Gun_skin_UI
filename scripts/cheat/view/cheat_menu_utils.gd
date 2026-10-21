## CheatMenuUtils — helpers shared by the cheat views (CheatMenu, GuildCheatMenu, TestUIMenu, assistive touch):
## UIUtils.initPressableWidget / ActionUtils.addPressActionButton on layouts (tap = release without a drag, press
## zoom), meow.cc.addEditbox (a LineEdit over the layout box, the box's Text as style), the vertical ccui.ListView
## of the layout turned into a ScrollList (its children become the list items), UIUtils.fitMin.
class_name CheatMenuUtils
extends RefCounted

const TAP_THRESHOLD := 10.0
const PRESS_SCALE := 0.9


## initPressableWidget(widget, callback): callback on a tap (not after a drag of the list behind)
static func onTap(widget: Control, callback: Callable, pressAction: bool = true) -> void:
	if widget == null:
		return
	if widget.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		widget.mouse_filter = Control.MOUSE_FILTER_PASS
	widget.gui_input.connect(func(e: InputEvent):
		var pressed := false
		var released := false
		var pos := Vector2.ZERO
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			pressed = e.pressed
			released = not e.pressed
			pos = (e as InputEventMouseButton).global_position
		elif e is InputEventScreenTouch:
			pressed = e.pressed
			released = not e.pressed
			pos = (e as InputEventScreenTouch).position
		else:
			return
		if pressed:
			widget.set_meta(&"_tapStart", pos)
			if pressAction:
				_pressFx(widget, true)
		elif released and widget.has_meta(&"_tapStart"):
			var start: Vector2 = widget.get_meta(&"_tapStart")
			widget.remove_meta(&"_tapStart")
			if pressAction:
				_pressFx(widget, false)
			if start.distance_to(pos) <= TAP_THRESHOLD:
				Sound.playSoundEffect(SoundEffects.button_click)
				callback.call())


static func _pressFx(widget: Control, down: bool) -> void:
	widget.pivot_offset = widget.size * 0.5
	var base: Vector2 = widget.get_meta(&"_baseScale", widget.scale)
	if down:
		widget.set_meta(&"_baseScale", base)
	var t := widget.create_tween()
	t.tween_property(widget, "scale", base * PRESS_SCALE if down else base, 0.05)


## meow.cc.addEditbox(layout, txt): a LineEdit filling the layout box with the Text's font / size / colour; the
## Text is hidden (its string is the default placeholder)
static func addEditbox(box: Control, txt: Control, placeholder: String = "") -> LineEdit:
	var edit := LineEdit.new()
	edit.name = "editBox"
	edit.flat = true
	edit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edit.placeholder_text = placeholder if placeholder != "" else (str(txt.get("text")) if txt else "")
	if txt:
		# a Label, or the CustomRichText a "_text..." Label became (BaseNode)
		var ls: LabelSettings = txt.get("label_settings") if txt is Label else null
		var fontSize := ls.font_size if ls else txt.get_theme_font_size("normal_font_size" if txt is RichTextLabel else "font_size")
		var color := ls.font_color if ls else txt.get_theme_color("default_color" if txt is RichTextLabel else "font_color")
		edit.add_theme_font_size_override("font_size", fontSize)
		edit.add_theme_color_override("font_color", color)
		edit.add_theme_color_override("font_placeholder_color", Color(color, 0.45))
		if ls and ls.font:
			edit.add_theme_font_override("font", ls.font)
		edit.alignment = HORIZONTAL_ALIGNMENT_CENTER if txt.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER \
			else HORIZONTAL_ALIGNMENT_LEFT
		txt.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(edit)
	return edit


## the layout's ListView (a plain Control, children laid out top-down at conversion time) -> a ScrollList filling
## it, the children moved in as items (same order and size, `separation` = the ListView item margin)
static func listViewToScrollList(listView: Control, separation: float) -> ScrollList:
	var children: Array = []
	for c in listView.get_children():
		if c is Control:
			children.append(c)
	var sizes: Array = children.map(func(c): return (c as Control).size)
	var list := ScrollList.new()
	list.name = "_scrollList"
	list.separation = separation
	list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	listView.add_child(list)
	for i in children.size():
		var c: Control = children[i]
		listView.remove_child(c)
		c.owner = null
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		c.position = Vector2.ZERO
		c.size = sizes[i]
		list.add_item(c)
	return list


## ccui.ListView.refreshView for a fixed (non-scrolling) inner list whose converted children sit in the inner
## container's coordinates (off the list's own rect): the list grows down to its parent's bottom and the children
## are stacked from its top, `margin` apart
static func stackListView(listView: Control, margin: float) -> void:
	var parent := listView.get_parent() as Control
	var top := listView.position.y
	var left := listView.position.x
	var w := listView.size.x
	listView.set_anchors_preset(Control.PRESET_TOP_LEFT)
	listView.position = Vector2(left, top)
	listView.size = Vector2(w, maxf(parent.size.y - top, listView.size.y))
	var y := 0.0
	for c in listView.get_children():
		if not (c is Control) or not (c as Control).visible:
			continue
		var cc := c as Control
		var sz := cc.size
		cc.set_anchors_preset(Control.PRESET_TOP_LEFT)
		cc.position = Vector2(cc.position.x, y)
		cc.size = sz
		y += sz.y + margin


## UIUtils.fitMin(node, w, h): scale the node to fit w x h (around its centre)
static func fitMin(node: Control, w: float, h: float) -> void:
	if node == null or node.size.x <= 0 or node.size.y <= 0:
		return
	var s := minf(w / node.size.x, h / node.size.y)
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2(s, s)


## Utility.reloadImageTexture + fitMin, the image stays centred where it was
static func setIcon(img: Control, frame: String, w: float, h: float) -> bool:
	if img == null or frame == "" or ResMgr.getTexture(frame) == null:
		return false
	var center := img.position + img.size * 0.5
	Utility.reloadImageTexture(img, frame)
	img.position = center - img.size * 0.5
	fitMin(img, w, h)
	return true


## _getNumberValue(editBox): the digits (and a leading '-') of the text, 0 when there are none
static func getNumberValue(edit: LineEdit) -> float:
	if edit.text == "":
		NotificationLayer.getInstance().notifyBot("VALUE IS NULL")
		return 0
	var cleaned := ""
	for i in edit.text.length():
		var ch := edit.text[i]
		if (ch >= "0" and ch <= "9") or ch == "-":
			cleaned += ch
	if not cleaned.is_valid_int():
		return 0
	return float(cleaned)

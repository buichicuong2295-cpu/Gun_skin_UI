## Utility — ported subset of src/base/Utility.js (label styling used by core popups)
## Godot Labels from csd2tscn carry their own LabelSettings; it is duplicated before editing so shared
## resources never change behind other labels' backs.
class_name Utility
extends RefCounted

## Cocos outlines render thicker than Godot outline_size (same factor as csd2tscn)
const OUTLINE_FACTOR := 3


static func _settings(label: Label) -> LabelSettings:
	if label.label_settings == null:
		label.label_settings = LabelSettings.new()
	elif not label.has_meta(&"_own_settings"):
		label.label_settings = label.label_settings.duplicate()
		label.set_meta(&"_own_settings", true)
	return label.label_settings


static func setTextColor(label: Label, color: Color) -> void:
	if is_instance_valid(label):
		_settings(label).font_color = color


## Utility.setOutline(label, _, color, size)
static func setOutline(label: Label, color: Color, size: int) -> void:
	if not is_instance_valid(label):
		return
	var s := _settings(label)
	s.outline_color = color
	s.outline_size = size * OUTLINE_FACTOR


static func setTextBtnOrange(label: Label) -> void:
	if not is_instance_valid(label):
		return
	setTextColor(label, Color8(85, 18, 3))
	setOutline(label, Color8(164, 148, 148), 2)


static func setTextBtnGreen(label: Label) -> void:
	if not is_instance_valid(label):
		return
	setTextColor(label, Color8(0, 88, 18))
	setOutline(label, Color8(0, 207, 42), 2)


## Utility.getDefaultFont(): gc.DEFAULT_FONT
static func getDefaultFont() -> Font:
	return ResMgr.getFont("font_default_bold.ttf")


## Utility.getNumberFont(): ClientConfig.getFontNumber -> fonts/font_vn.ttf
static func getNumberFont() -> Font:
	return ResMgr.getFont("font_vn.ttf")


## new ccui.Text(text, Utility.getDefaultFont(), size): a centred, auto-sized label.
## Cocos text sits at its anchor (centre); use setCenter() to place it.
static func createText(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	var s := LabelSettings.new()
	s.font = getDefaultFont()
	s.font_size = font_size
	l.label_settings = s
	l.set_meta(&"_own_settings", true)
	return l


## Place a code-created node with its centre at Cocos point p (y up) of the parent's content height.
## The node keeps that centre when its size changes (labels re-fit their text).
static func setCenter(node: Control, p: Vector2, parent_height: float) -> void:
	var c := Vector2(p.x, parent_height - p.y)
	node.set_meta(&"_center", c)
	_recenter(node)
	if not node.resized.is_connected(_recenter.bind(node)):
		node.resized.connect(_recenter.bind(node))


static func _recenter(node: Control) -> void:
	var c: Vector2 = node.get_meta(&"_center")
	if node is Label:
		node.size = node.get_combined_minimum_size()  # same size -> no new resized signal
	node.pivot_offset = node.size * 0.5
	node.position = c - node.size * 0.5


## Utility.reloadImageTexture(image, frame): load the frame and take its size (setContentSize(getVirtualRendererSize())),
## the anchor point (pivot) stays where it was
static func reloadImageTexture(image: Control, frame: String) -> void:
	if not is_instance_valid(image):
		return
	var tex := ResMgr.getTexture(frame)
	if tex == null:
		push_warning("<Utility.reloadImageTexture> sprite frame not found %s %s" % [frame, image.name])
		return
	UIUtils.loadTexture(image, frame)
	UIUtils.setCocosWidth(image, tex.get_size().x)
	UIUtils.setCocosHeight(image, tex.get_size().y)


## Utility.scaleBgrToFull(img): grow the content size to the window (cc.winSize) when smaller; the anchor point stays.
## cc.winSize is known before the node enters the tree: the root's visible rect (a tall phone is taller than the
## 640x1136 design; the design size left the reborn result background short, cut at the top and bottom)
static func scaleBgrToFull(img: Control) -> void:
	if not is_instance_valid(img):
		return
	var tree := Engine.get_main_loop() as SceneTree
	var win: Vector2 = img.get_viewport_rect().size if img.is_inside_tree() 		else (tree.root.get_visible_rect().size if tree and tree.root else BaseNode.DESIGN_SIZE)
	var s := img.size
	if s.x < win.x:
		UIUtils.setCocosWidth(img, win.x)
	if s.y < win.y:
		UIUtils.setCocosWidth(img, win.x)
		UIUtils.setCocosHeight(img, win.y)

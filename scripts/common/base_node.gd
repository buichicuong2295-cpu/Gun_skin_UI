## BaseNode — ported from src/base/screen/BaseNode.js + BaseScreen.js
## Loads a converted layout (Res.X -> scenes/content/*.tscn), keeps a name -> node map (JS `this[name]` after
## syncAllChild) and wires buttons to onTouchBeganEvent / onTouchEndEvent(sender) like the JS classes.
##   JS: this.syncAllChild(res.PopInformWithEmo); this.btnOk ...      (BaseScreen: "btn_Ok" is also bound as "btnOk")
##   GD: syncAllChild(Res.PopInformWithEmo); ui("btnOk") ...
## Full-screen layouts (size >= design size) are stretched to the visible area like ccui.Helper.doLayout;
## the converter already turned percent positions/edges into anchors.
class_name BaseNode
extends Control

const DESIGN_SIZE := Vector2(640, 1136)
const PRESSED_ZOOM := -0.1  # setZoomScale(-0.1)
const PRESS_TIME := 0.05

var _rootNode: Control = null
var _action: AnimationPlayer = null  # screenConfig.action (timeline), null when the layout has none
var _nodes: Dictionary = {}  # name -> Node (all descendants, raw names + BaseScreen "a_b" -> "ab" aliases)
var _onSound := true
## BaseScreen._splitName: also bind "btn_Close" as "btnClose"
var _splitName := true
## layout images from a text sheet ([node, texture property]): they follow the language (Localization.replaceTextSheet)
var _localizedImages: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## syncAllChild(res): instantiate the layout under this node and collect its children by name
func syncAllChild(scene_path: String) -> Control:
	var ps := loadLayout(scene_path)
	if ps == null:
		push_error("BaseNode.syncAllChild: cannot load %s" % scene_path)
		return null
	_rootNode = ps.instantiate() as Control
	_rootNode.set_meta(&"ccs_path", scene_path)  # the layout's source (tests/tools/layout_probe.gd)
	var root_size := _rootNode.size
	add_child(_rootNode)
	if root_size.x >= DESIGN_SIZE.x and root_size.y >= DESIGN_SIZE.y:
		# setContentSize(visibleSize) + doLayout: fill this node, which itself fills the screen
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_rootNode.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	elif anchor_left != anchor_right or anchor_top != anchor_bottom:
		# this node is stretched (popup layer): Cocos puts the smaller layout at the layer's bottom-left (y up)
		_rootNode.anchor_left = 0
		_rootNode.anchor_right = 0
		_rootNode.anchor_top = 1
		_rootNode.anchor_bottom = 1
		_rootNode.offset_left = 0
		_rootNode.offset_right = root_size.x
		_rootNode.offset_top = -root_size.y
		_rootNode.offset_bottom = 0
	else:
		size = root_size
	_action = _rootNode.get_node_or_null("AnimationPlayer") as AnimationPlayer
	# ccs-parser ParserResult.appendSetName: root UserData "setName" -> this.setName(<class name>)
	if String(_rootNode.get_meta(&"user_data", "")).contains("setName"):
		name = scene_path.get_file().get_basename()
	_nodes.clear()
	_collect(_rootNode)
	_initLocalizedImages()
	return _rootNode


## PackedScenes of the layouts built on this screen (least recently used first). An instance does not keep its
## PackedScene: without this, load() of a layout whose last instance is gone parses the .tscn again and reloads the
## frames / fonts no node holds (40-80 ms for a list row, a popup or the lobby, every time). Emptied on a screen
## change so ResourceManager.unloadUnusedResource can still free the previous screen's textures.
const LAYOUT_CACHE_MAX := 64
static var _layoutCache: Dictionary = {}
static var _layoutCacheHooked := false


static func loadLayout(scene_path: String) -> PackedScene:
	var ps: PackedScene = _layoutCache.get(scene_path)
	if ps:
		_layoutCache.erase(scene_path)  # most recent last
	else:
		ps = load(scene_path) as PackedScene
		if ps == null:
			return null
		if _layoutCache.size() >= LAYOUT_CACHE_MAX:
			_layoutCache.erase(_layoutCache.keys()[0])
		if not _layoutCacheHooked:
			_layoutCacheHooked = true
			ScreenMgr.screen_changed.connect(func(_id): _layoutCache.clear())
	_layoutCache[scene_path] = ps
	return ps


## JS `this[name]` / `this["_btnClose"]`
func ui(node_name: String) -> Node:
	var n = _nodes.get(node_name)
	if n == null:
		push_warning("%s: no child named %s" % [get_script().resource_path.get_file(), node_name])
	return n


func hasUi(node_name: String) -> bool:
	return _nodes.has(node_name)


func getRootNode() -> Control:
	return _rootNode


## ccs ActionTimeline play(name, loop)
func playAction(anim_name: String, loop: bool = false) -> void:
	if _action == null or not _action.has_animation(anim_name):
		return
	_action.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_action.play(anim_name)


# ──────────────────────── Touch (override in subclasses) ────────────────────────

func onTouchBeganEvent(_sender: Control) -> void:
	if _onSound:
		Sound.playSoundEffect(SoundEffects.button_click)


func onTouchEndEvent(_sender: Control) -> void:
	pass


func onTouchCancelledEvent(_sender: Control) -> void:
	pass


func offTouchSound() -> void:
	_onSound = false


## runActionAppear(nodeContainers): ActionGame.doZoomIn
func runActionAppear(node = null, callback: Callable = Callable()) -> void:
	ActionGame.doZoomIn(node if node is CanvasItem else _rootNode, 0.0, callback)


func runActionDisappear() -> void:
	queue_free()


# ──────────────────────── Private ────────────────────────

func _collect(n: Node) -> void:
	for c in n.get_children():
		var nm := String(c.name)
		# Godot clips a clip_text Label's children too; a Cocos Text never clips its children (e.g. a value label
		# placed under its title label)
		if c is Label and (c as Label).clip_text and c.get_child_count() > 0:
			(c as Label).clip_text = false
		# ccs-parser UserData "localize": the layout text is a localization key (csd2tscn marks it)
		if c is Label and c.has_meta(&"localize_key"):
			var t := Localization.text((c as Label).text)
			(c as Label).text = t.to_upper() if c.has_meta(&"upper_case") else t
		# ccs-parser custom class HtmlText (FrameEvent, csd2tscn metadata/html_text)
		if c is Label and c.has_meta(&"html_text"):
			c = HtmlText.createFromText(c as Label)
		# BaseNode/BaseScreen: Text nodes named "text_..." become CustomRichText (markup-capable labels)
		elif c is Label and (nm.contains("text_") or nm.begins_with("_text")):
			c = CustomRichText.createFromText(c as Label)
		# ck.Text UserData fitSingleLine / fitMultipleLine / fitTextWidth / ellipsis (csd2tscn metadata/ck_fit):
		# re-fitted on every text change like ck.Text.setString
		elif c is Label and c.has_meta(&"ck_fit"):
			CKText.attach(c as Label)
		elif c is Label and c.has_meta(&"ck_text"):
			TextUtils.defaultFontSize(c as Label)  # ck.Text setDefaultFontSize: TextUtils fits start from it
		# ccs-parser BaseParser.parseSize: UserData "FullScreen" -> setContentSize(cc.winSize)
		if c is Control and c.has_meta(&"full_screen"):
			_sizeToWinSize(c as Control)
		_collectLocalizedImage(c)
		_nodes[nm] = c
		if _splitName:
			var parts := nm.split("_")
			if parts.size() == 2:
				_nodes[parts[0] + parts[1]] = c
		if c is BaseButton:
			_wireButton(c as BaseButton)
		_collect(c)


## setContentSize(cc.winSize) keeping the anchor point (the visible design area, also before entering the tree)
static func _sizeToWinSize(c: Control) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var win: Vector2 = tree.root.get_visible_rect().size if tree and tree.root else DESIGN_SIZE
	UIUtils.setCocosWidth(c, win.x)
	UIUtils.setCocosHeight(c, win.y)


const _TEXTURE_PROPS := {"TextureRect": [&"texture"], "NinePatchRect": [&"texture"], "Sprite2D": [&"texture"],
	"TextureButton": [&"texture_normal", &"texture_pressed", &"texture_disabled"]}


## images with text (text sheet frames) take the current language's frame (LanguageMgr.addTextSheet: the sheets are
## swapped before the layout loads its frames)
func _collectLocalizedImage(c: Node) -> void:
	var props = _TEXTURE_PROPS.get(c.get_class())
	if props == null:
		return
	for prop: StringName in props:
		if Localization.localizeNodeTexture(c, prop):
			_localizedImages.append([c, prop])


## EVENT_LOCALIZE (a language change while the layout is shown) / entering the tree again: the images follow
func _initLocalizedImages() -> void:
	if _localizedImages.is_empty() or tree_entered.is_connected(_onLocalizedImagesEnter):
		return
	tree_entered.connect(_onLocalizedImagesEnter)
	if is_inside_tree():
		_onLocalizedImagesEnter()


func _onLocalizedImagesEnter() -> void:
	relocalizeImages()
	EventBus.addListenerToNode(self, CustomEvent.EVENT_LOCALIZE, func(_v): relocalizeImages())


func relocalizeImages() -> void:
	for e: Array in _localizedImages:
		if is_instance_valid(e[0]):
			Localization.localizeNodeTexture(e[0], e[1])


func _wireButton(b: BaseButton) -> void:
	b.button_down.connect(func():
		_pressFx(b, true)
		onTouchBeganEvent(b))
	b.button_up.connect(func(): _pressFx(b, false))
	b.pressed.connect(func(): onTouchEndEvent(b))


## Cocos button pressed action: scale to 1 + zoomScale while held, back on release
func _pressFx(b: Control, down: bool) -> void:
	# zoom around the centre; a scaled button (profile tabs at 0.62) keeps where it is drawn: moving the pivot of a
	# scaled control moves its picture by (old - new pivot) * (1 - scale)
	var pivot := b.size * 0.5
	if b.pivot_offset != pivot:
		b.position += (b.pivot_offset - pivot) * (Vector2.ONE - b.scale)
		b.pivot_offset = pivot
	var base: Vector2 = b.get_meta(&"_base_scale", b.scale)
	if down:
		b.set_meta(&"_base_scale", base)
	var t := b.create_tween()
	t.tween_property(b, "scale", base * (1.0 + PRESSED_ZOOM) if down else base, PRESS_TIME)

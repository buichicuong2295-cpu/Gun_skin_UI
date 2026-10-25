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
		if c is NinePatchRect:
			fixClampedNinePatch(c as NinePatchRect)
			fixTrimmedNinePatch(c as NinePatchRect)
		elif c is BaseButton:
			fixClampedButtonStyles(c as Control)
		elif c is TextureProgressBar:
			fixLoadingBar(c as TextureProgressBar)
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
## A 9-slice smaller than its caps: Cocos scales both caps down (the whole frame, squeezed); csd2tscn used to clamp the
## margins to the node size, which Godot draws 1:1 and drops the middle of the frame (the GuiChat tab buttons: caps
## 98 + 97 of a 196 px frame clamped to 92 + 92 on a 184 px button). Margins that fill the node exactly while the frame
## is bigger are such a clamp: that axis is not sliced.
static func _clampedAxis(a: float, b: float, nodeSize: float, texSize: float) -> bool:
	return nodeSize > 0 and a + b > 0 and absf(a + b - nodeSize) <= 1.0 and texSize > nodeSize + 1.0


static func fixClampedNinePatch(np: NinePatchRect) -> void:
	if np.has_meta(&"scale9_insets"):
		fitScale9Insets(np, np.size)
		if not np.has_meta(&"_scale9Watch"):
			np.set_meta(&"_scale9Watch", true)
			np.resized.connect(func() -> void: fitScale9Insets(np, np.size))
		return
	# the _untrimmed child of a trimmed frame (fixTrimmedNinePatch) has its own insets; out of the tree its size is its
	# minimum (left + right), which reads as a clamp and dropped them (Event30 bar: the circle stretched to an oval)
	if np.texture == null or np.has_meta(&"source"):
		return
	var ts := np.texture.get_size()
	if _clampedAxis(np.patch_margin_left, np.patch_margin_right, np.size.x, ts.x):
		np.patch_margin_left = 0
		np.patch_margin_right = 0
	if _clampedAxis(np.patch_margin_top, np.patch_margin_bottom, np.size.y, ts.y):
		np.patch_margin_top = 0
		np.patch_margin_bottom = 0


## A 9-slice the converter left unsliced because its caps exceed the layout size keeps the frame's insets in the meta
## scale9_insets (left, top, right, bottom): an axis is sliced with them once the node is big enough for both caps
## (PopupMenu grows per button: 227 px in the layout, caps 150 + 125), not sliced below that. Called before a resize
## too (UIUtils.setCocosWidth / Height): margins are the NinePatchRect's minimum size, a shrink would stop there.
static func fitScale9Insets(np: NinePatchRect, size: Vector2) -> void:
	if np.texture == null:  # a trimmed frame moved to its "_untrimmed" child: sliced once, at the layout size
		return
	var v: Vector4i = np.get_meta(&"scale9_insets")
	var fitX := size.x >= v.x + v.z
	var fitY := size.y >= v.y + v.w
	var l := v.x if fitX else 0
	var r := v.z if fitX else 0
	var t := v.y if fitY else 0
	var b := v.w if fitY else 0
	if np.patch_margin_left != l or np.patch_margin_right != r:
		np.patch_margin_left = l
		np.patch_margin_right = r
	if np.patch_margin_top != t or np.patch_margin_bottom != b:
		np.patch_margin_top = t
		np.patch_margin_bottom = b


## the same for a scale9 Button's state pictures (StyleBoxTexture overrides)
static func fixClampedButtonStyles(btn: Control) -> void:
	for st in [&"normal", &"pressed", &"hover", &"disabled", &"hover_pressed"]:
		if not btn.has_theme_stylebox_override(st):
			continue
		var sb := btn.get_theme_stylebox(st) as StyleBoxTexture
		if sb == null or sb.texture == null:
			continue
		var ts := sb.texture.get_size()
		var fixX := _clampedAxis(sb.texture_margin_left, sb.texture_margin_right, btn.size.x, ts.x)
		var fixY := _clampedAxis(sb.texture_margin_top, sb.texture_margin_bottom, btn.size.y, ts.y)
		if not (fixX or fixY):
			continue
		sb = sb.duplicate() as StyleBoxTexture
		if fixX:
			sb.texture_margin_left = 0
			sb.texture_margin_right = 0
		if fixY:
			sb.texture_margin_top = 0
			sb.texture_margin_bottom = 0
		btn.add_theme_stylebox_override(st, sb)


## A 9-slice of a trimmed sheet frame (AtlasTexture margin): the native Scale9Sprite slices the untrimmed frame (the
## trim stays transparent), the layout's insets are untrimmed too; Godot slices the trimmed region with them (more than
## its size: event30 progress bar, 244 + 305 of 376 px -> a white arc) and shrinks the drawn rect by the trim. The node
## keeps its rect but no texture; a child 9-slice of the trimmed region (its tint copied) sits where the visible part
## of the untrimmed slices lands, with the insets less the trim. A texture set later replaces the child.
static var _untrimmed: Dictionary = {}  # AtlasTexture -> the same region, no margin


static func fixTrimmedNinePatch(np: NinePatchRect) -> void:
	var at := np.texture as AtlasTexture
	if at == null or at.margin.size == Vector2.ZERO:
		return
	var plain: AtlasTexture = _untrimmed.get(at)
	if plain == null:
		plain = AtlasTexture.new()
		plain.atlas = at.atlas
		plain.region = at.region
		plain.filter_clip = at.filter_clip
		_untrimmed[at] = plain
	var tl := at.margin.position
	var tr := at.margin.size - at.margin.position
	var l := float(np.patch_margin_left)
	var r := float(np.patch_margin_right)
	var t := float(np.patch_margin_top)
	var bm := float(np.patch_margin_bottom)
	var child := NinePatchRect.new()
	child.name = "_untrimmed"
	child.set_meta(&"source", at)  # the frame it shows (Event16Manager.retheme)
	child.texture = plain
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	child.self_modulate = np.self_modulate
	child.draw_center = np.draw_center
	child.axis_stretch_horizontal = np.axis_stretch_horizontal
	child.axis_stretch_vertical = np.axis_stretch_vertical
	child.patch_margin_left = int(maxf(l - tl.x, 0))
	child.patch_margin_right = int(maxf(r - tr.x, 0))
	child.patch_margin_top = int(maxf(t - tl.y, 0))
	child.patch_margin_bottom = int(maxf(bm - tr.y, 0))
	# the caps draw 1:1, so a trim inside a cap lands its own size from that edge (anchored: follows resizes)
	child.anchor_right = 1
	child.anchor_bottom = 1
	child.offset_left = tl.x
	child.offset_right = -tr.x
	child.offset_top = tl.y
	child.offset_bottom = -tr.y
	var old := np.get_node_or_null(^"_untrimmed")
	if old:
		np.remove_child(old)
		old.queue_free()
	np.add_child(child)
	np.move_child(child, 0)
	np.texture = null
	if not np.texture_changed.is_connected(_onNinePatchTexture.bind(np)):
		np.texture_changed.connect(_onNinePatchTexture.bind(np))


## a texture set on a fixed 9-slice: the child goes, the new texture is fixed again when trimmed
static func _onNinePatchTexture(np: NinePatchRect) -> void:
	if np.texture == null:
		return
	var child := np.get_node_or_null(^"_untrimmed")
	if child:
		np.remove_child(child)
		child.queue_free()
	fixTrimmedNinePatch(np)


## ccui.LoadingBar fill drawn like Cocos. Not scale9 (every ccs bar): the texture stretched over the whole bar, cut at
## the percent; scale9 (setScale9Enabled + setCapInsets: UIUtils.setLoadingBarCapInsets): a 9-slice as long as the
## filled part, both ends kept. A TextureProgressBar with nine_patch_stretch squeezes the whole texture into the filled
## part without margins (the streak bar came out thin and pointed) and cuts the end with them. Its own fill is hidden
## (tint alpha 0); a child draws it, synced on every redraw of the bar (value, size, margins, a texture set later).
static func fixLoadingBar(bar: TextureProgressBar) -> void:
	var linear := bar.fill_mode in [TextureProgressBar.FILL_LEFT_TO_RIGHT, TextureProgressBar.FILL_RIGHT_TO_LEFT]
	if not bar.nine_patch_stretch or not linear or bar.has_node(^"_fill"):
		return
	var clip := Control.new()
	clip.name = "_fill"
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := NinePatchRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.self_modulate = bar.tint_progress  # the bar's fill tint goes to the child
	bar.tint_progress = Color(bar.tint_progress, 0.0)
	clip.add_child(img)
	bar.add_child(clip)
	bar.move_child(clip, 0)
	bar.draw.connect(_syncLoadingBar.bind(bar, clip, img))
	_syncLoadingBar(bar, clip, img)


static func _syncLoadingBar(bar: TextureProgressBar, clip: Control, img: NinePatchRect) -> void:
	if bar.tint_progress.a > 0:  # a tint set on the bar later goes to the child
		img.self_modulate = bar.tint_progress
		bar.set_deferred(&"tint_progress", Color(bar.tint_progress, 0.0))
	img.texture = bar.texture_progress
	img.patch_margin_left = bar.stretch_margin_left
	img.patch_margin_right = bar.stretch_margin_right
	img.patch_margin_top = bar.stretch_margin_top
	img.patch_margin_bottom = bar.stretch_margin_bottom
	var w := bar.size.x * clampf(bar.ratio, 0.0, 1.0)
	var rtl := bar.fill_mode == TextureProgressBar.FILL_RIGHT_TO_LEFT
	clip.position = Vector2(bar.size.x - w if rtl else 0.0, 0.0)
	clip.size = Vector2(w, bar.size.y)
	if bar.stretch_margin_left + bar.stretch_margin_right > 0:
		# scale9: the slice is the filled length (at least its two ends, cut by the clip below that)
		img.size = Vector2(maxf(w, bar.stretch_margin_left + bar.stretch_margin_right), bar.size.y)
		img.position = Vector2(w - img.size.x if rtl else 0.0, 0.0)
	else:
		img.size = bar.size
		img.position = Vector2(-clip.position.x, 0.0)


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

## LoaderScene — ported from src/game/loading/view/LoaderScene.js
## The loading screen run as the scene between two screens (cc.director.runScene(new LoaderScene(res, cb))): the
## loading background, the progress bar (loading_progress + the glow dot at its tip + the loading_bar frame) with
## "Đang tải..." (dots every 0.5 s, fading 255 <-> 115), a random hint (TutorialModule.getHint) and the client version.
## It loads the screen's ResourceInfo through ResourceManager (threaded requests, progress per file, then the spines'
## skeleton data a few per frame) and calls back once everything is in.
## ScreenMgr.viewScreenById -> LoaderScene.loadForScreen(id, run): false when nothing has to be loaded (the screen runs
## at once, as before).
class_name LoaderScene
extends Control

const LOGTAG := "[LoaderScene]"

## the bar's percent, each time it moves
signal percent_changed(percent: float)
## main-thread time per frame for the spines' skeleton data (the rest of the frame keeps the animations smooth)
const SPINE_BUDGET_MSEC := 8

var resources: ResourceInfo = null
var callback := Callable()
var screenId := -1
var loadedCount := 0.0
var totalCount := 0
var time := 0

var _files := PackedStringArray()
var _spines: Array = []
var _spinesBuilt := 0
var _started := false
var _finished := false
var _percent := 0.0
var _dotCount := 0
var _dotTime := 0.0
var _fadeTime := 0.0

var layer: Control
var _loadingBar: TextureProgressBar
var dotFx: TextureRect
var _loadingText: Label
var _hint: Label
var _version: Label
## CdnUpdate: the screen shows the content download (setCdnProgress), no resource loading
var cdnMode := false


## LoaderScene.load(resources, callback): the loading screen becomes the running scene
static func loadResources(res_info: ResourceInfo, cb: Callable, screen_id: int = -1) -> LoaderScene:
	var scene := LoaderScene.new(res_info, cb)
	scene.screenId = screen_id
	var tree := Engine.get_main_loop() as SceneTree
	tree.change_scene_to_node(scene)
	return scene


## ScreenMgr.viewScreenById: the screen's resources behind the loading screen; false = nothing to load
static func loadForScreen(screen_id: int, cb: Callable) -> bool:
	if not ResourceManager.enabled:
		return false
	var mgr := ResourceManager.getInstance()
	var info := mgr.getResourcesForScene(screen_id)
	if screen_id == ScreenMgr.SCREEN_ID.LOBBY:  # the start map's background + mascot spine (not in resMg.json)
		LobbyLayer.addStartMapResources(info)
	if not mgr.needLoading(info):
		return false
	loadResources(info, cb, screen_id)
	return true


func _init(res_info: ResourceInfo = null, cb: Callable = Callable()) -> void:
	resources = res_info if res_info else ResourceInfo.new()
	callback = cb
	name = "LoaderScene"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_init_ui()
	_files = resources.getFiles()
	_spines = resources.getSpines()
	totalCount = _files.size() + _spines.size()


func _init_ui() -> void:
	_addBackground()
	_addLoadingBar()
	_addHint()
	_addTextVersion()


func _addBackground() -> void:
	layer = Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP  # the old screen is gone: nothing under it takes touches
	add_child(layer)
	var background := TextureRect.new()
	background.texture = ResMgr.getTexture(Res.background_loading)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # UIUtils.fitBgr
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(background)
	if GC.DEFAULT_LANGUAGE == LangsConfig.VN:  # gc.isUseRatingPng: anchor (0, 1) at (20, h - 20)
		var rating := TextureRect.new()
		rating.texture = ResMgr.getTexture(Res.rating_png)
		rating.position = Vector2(20, 20)
		rating.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rating.z_index = 3
		layer.add_child(rating)


## holder at (w * 0.5, h * 0.0509) (Cocos, y up): the bar, its glow dot, the frame and the "loading..." text
func _addLoadingBar() -> void:
	var node := Control.new()
	node.name = "_nodeLoading"
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.anchor_left = 0.5
	node.anchor_right = 0.5
	node.anchor_top = 1.0 - 0.0509
	node.anchor_bottom = 1.0 - 0.0509
	layer.add_child(node)

	_loadingBar = TextureProgressBar.new()
	_loadingBar.name = "_loadingBar"
	_loadingBar.texture_progress = ResMgr.getTexture(Res.loading_progress)
	_loadingBar.min_value = 0
	_loadingBar.max_value = 100
	_loadingBar.step = 0.01
	_loadingBar.value = 0
	_loadingBar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var barSize := _loadingBar.texture_progress.get_size() if _loadingBar.texture_progress else Vector2(500, 30)
	_loadingBar.size = barSize
	_loadingBar.position = -barSize * 0.5
	node.add_child(_loadingBar)

	dotFx = TextureRect.new()
	dotFx.texture = ResMgr.getTexture(Res.loading_glow)
	dotFx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loadingBar.add_child(dotFx)
	_updateGlowPosition()

	var frame := TextureRect.new()
	frame.texture = ResMgr.getTexture(Res.loading_bar)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if frame.texture:
		frame.size = frame.texture.get_size()
		frame.position = -frame.size * 0.5
	node.add_child(frame)

	_loadingText = Utility.createText(Localization.text("txt_loading") + "...", 25)
	_loadingText.name = "_loadingText"
	Utility.setTextColor(_loadingText, Color.WHITE)
	Utility.setOutline(_loadingText, Color.BLACK, 1)
	_setShadow(_loadingText, Vector2(0, 3))
	node.add_child(_loadingText)
	Utility.setCenter(_loadingText, Vector2(0, 2), 0)


## TutorialModule.getHint at (w * 0.5, h * 0.082), anchor (0.5, 0), text area w * 0.95 x 300
func _addHint() -> void:
	_hint = Utility.createText(TutorialData.getInstance().getHint(), 23)
	_hint.name = "_hint"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	Utility.setTextColor(_hint, Color.WHITE)
	Utility.setOutline(_hint, Color.BLACK, 1)
	_setShadow(_hint, Vector2(0, 2))
	_hint.anchor_left = 0.025
	_hint.anchor_right = 0.975
	_hint.anchor_top = 1.0 - 0.082
	_hint.anchor_bottom = 1.0 - 0.082
	_hint.offset_left = 0
	_hint.offset_right = 0
	_hint.offset_top = -300
	_hint.offset_bottom = 0
	layer.add_child(_hint)


## GameUtils.getClientVersionString at (w * 0.5, 2), anchor (0.5, 0)
func _addTextVersion() -> void:
	_version = Utility.createText(GuiSettingNew.getSettingVersionString(), 18)
	_version.name = "_version"
	_version.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	Utility.setTextColor(_version, Color.WHITE)
	Utility.setOutline(_version, Color.BLACK, 1)
	_version.anchor_left = 0.025
	_version.anchor_right = 0.975
	_version.anchor_top = 1.0
	_version.anchor_bottom = 1.0
	_version.offset_left = 0
	_version.offset_right = 0
	_version.offset_top = -40
	_version.offset_bottom = -2
	layer.add_child(_version)


static func _setShadow(label: Label, offset: Vector2) -> void:
	var s := label.label_settings
	if s:
		s.shadow_color = Color.BLACK
		s.shadow_offset = offset
		s.shadow_size = 1


func _updateGlowPosition() -> void:
	if not is_instance_valid(dotFx) or dotFx.texture == null:
		return
	var w := _loadingBar.size.x
	var h := _loadingBar.size.y
	var x := (_loadingBar.value - 1) / 100.0 * w
	var y := h - h * 0.45  # Cocos y up
	dotFx.position = Vector2(x, y) - dotFx.texture.get_size() * 0.5


func _setPercent(percent: float) -> void:
	if is_instance_valid(_loadingBar):
		_loadingBar.value = percent
		_updateGlowPosition()


## CdnUpdater.progress_changed: the bar, "n/m" files under it (ScreenUpdateAssets.onProcess) while downloading
func setCdnProgress(percent: float, current: int, total: int) -> void:
	_percent = percent
	_setPercent(percent)
	if is_instance_valid(_hint):
		_hint.text = "%d/%d" % [current, total] if total > 0 else ""


func getPercent() -> float:
	return _percent


func isFinished() -> bool:
	return _finished


func _process(delta: float) -> void:
	_animateText(delta)
	if _finished or cdnMode:
		return
	if not _started:  # onEnterTransitionDidFinish: the first frame is drawn before the loading starts
		_started = true
		_load()
		return
	_updateLoading()


## the "loading..." dots every 0.5 s and the fade 255 -> 115 -> 255 (0.5 s each way)
func _animateText(delta: float) -> void:
	_dotTime += delta
	if _dotTime >= 0.5:
		_dotTime -= 0.5
		_dotCount = (_dotCount + 1) % 3
		_loadingText.text = Localization.text("txt_loading") + ".".repeat(_dotCount + 1)
	_fadeTime = fmod(_fadeTime + delta, 1.0)
	var t := _fadeTime / 0.5 if _fadeTime < 0.5 else (1.0 - _fadeTime) / 0.5
	_loadingText.modulate.a = lerpf(1.0, 115.0 / 255.0, t)


func _load() -> void:
	time = Time.get_ticks_msec()
	var mgr := ResourceManager.getInstance()
	# the previous screen's layouts (BaseNode.loadLayout's PackedScenes keep their textures) go before the new
	# screen's files come in, not only once it runs (ScreenMgr.screen_changed): lower peak memory while loading
	BaseNode._layoutCache.clear()
	mgr.unloadUnusedResource(ScreenMgr.getCurScreenId(), screenId)  # ScreenMgr.unloadResourcePrevScene
	if totalCount <= 0:
		_onFinished()
		return
	mgr.request(_files, true)
	_updateLoading()


func _updateLoading() -> void:
	var mgr := ResourceManager.getInstance()
	loadedCount = mgr.poll(_files)
	# the spines' skeleton data once their files are in, within the frame budget
	var start := Time.get_ticks_msec()
	while _spinesBuilt < _spines.size() and Time.get_ticks_msec() - start < SPINE_BUDGET_MSEC:
		if not mgr.buildSpine(_spines[_spinesBuilt]):
			break
		_spinesBuilt += 1
	updateLoadedPercent()


func updateLoadedPercent() -> void:
	var done := loadedCount + _spinesBuilt
	var percent := minf(done / totalCount * 100.0, 100.0) if totalCount > 0 else 100.0
	if percent > _percent:
		_percent = percent
		_setPercent(_percent)
		percent_changed.emit(_percent)
	if loadedCount >= _files.size() and _spinesBuilt >= _spines.size():
		_onFinished()


func _onFinished() -> void:
	if _finished:
		return
	_finished = true
	time = Time.get_ticks_msec() - time
	print(LOGTAG, " screen %d: %d files + %d spines in %d ms" % [screenId, _files.size(), _spines.size(), time])
	_percent = 100.0
	_setPercent(100)
	var cb := callback
	callback = Callable()
	# the entries the previous screen's nodes still held at _load (freed since) leave the static caches too
	ResourceManager.getInstance().releaseStaticCaches()
	# LOGIN: the lobby's files load in the background while the player logs in
	if screenId == ScreenMgr.SCREEN_ID.LOGIN:
		ResourceManager.getInstance().preloadScreen(ScreenMgr.SCREEN_ID.LOBBY)
	if cb.is_valid():
		cb.call_deferred()

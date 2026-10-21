## FishLibLayer — ported from src/game/fish-lib/view/FishLibScene.js (layout Res.FISH_LIB_SCENE_CSS)
## + FishLibTab.js and TutorialTab.js (FishTutorialPage1..3, GuiChooseGun) as inner classes.
## The fish library screen (from the lobby menu / the lobby assistant): tab "guide" (3 pages: shoot, change gun,
## fish = gold; arrows slide the pages, the right arrow bounces twice a day) and tab "fish library" (every fish in rows
## of 3 FishCells, info button = FishInfoLayer). Its own background per tab and the bgm_00 music while open.
## TODO(GĐ4): the JS page 1 / 2 swimming fish are their room animation classes (Cadenpin, Caxanh, StarFish, Cachim,
## CaThanTai): here their icons (the god-of-wealth fish animates its frames), the wing (Wings ATW) is not drawn.
class_name FishLibLayer
extends BaseNode

const TAB := FishConstant.FishLibTabIndex
const NODE_NAME := "FishLibLayer"

var _tab := -1
var _fishLibTab: FishLibTab = null
var _tutorialTab: TutorialTab = null
var _pendingTab := -1


## FishLibLayer.showLayer(parent, tab)
static func showLayer(parent: Node = null, tab: int = FishConstant.FishLibTabIndex["FishLib"]) -> FishLibLayer:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	if parent.get_node_or_null(NODE_NAME):
		return parent.get_node(NODE_NAME)
	FishConfigManager.getInstance().loadConfig()
	var layer := FishLibLayer.new()
	layer._pendingTab = tab
	parent.add_child(layer)
	return layer


func _init() -> void:
	super()
	name = NODE_NAME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	syncAllChild(Res.FISH_LIB_SCENE_CSS)
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ui("_imgBackground") as TextureRect
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = load(Res.background_fish_lib) as Texture2D
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnExit") as BaseButton).pressed.connect(onBtnExitClicked)
	(ui("_btnTutorial") as BaseButton).pressed.connect(func(): _onActiveTab(TAB["Tutorial"]))
	(ui("_btnFishLib") as BaseButton).pressed.connect(func(): _onActiveTab(TAB["FishLib"]))
	_localize()
	Sound.playMusic(SoundEffects.soundMusic_bgm_00, true)


func _localize() -> void:
	var lib := ui("_txtFishLib") as Label
	var tut := ui("_txtTutorial") as Label
	lib.text = Localization.text("text_fish_lib")
	tut.text = Localization.text("txt_guide")
	Utility.reloadImageTexture(ui("_imgTitle"), "text_guide.png")
	TextUtils.fitTextWidth(lib, (ui("_btnFishLib") as Control).size.x - 15)
	TextUtils.fitTextWidth(tut, (ui("_btnTutorial") as Control).size.x - 15)


## the tabs need the laid-out screen
func _ready() -> void:
	FishConfigManager.getInstance().setScene(self)
	var bg: Control = ui("_imgBackground")
	_fishLibTab = FishLibTab.new()
	bg.add_child(_fishLibTab)
	_fishLibTab.position = Vector2(bg.size.x * 0.5, bg.size.y * (1 - 0.44))
	_fishLibTab.build()
	_tutorialTab = TutorialTab.new()
	bg.add_child(_tutorialTab)
	_tutorialTab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tutorialTab.build()
	ui("_imgBackgroundTitle").move_to_front()
	ui("_btnExit").move_to_front()
	activeTab(_pendingTab if _pendingTab > 0 else TAB["FishLib"])
	_show()


func _exit_tree() -> void:
	if FishConfigManager.getInstance().getScene() == self:
		FishConfigManager.getInstance().setScene(null)
	Sound.stopMusic()
	var screen := ScreenMgr.getCurrScreen()
	if screen is LobbyLayer:
		Sound.playMusic(SoundEffects.soundMusic_bgm_lobby_1, true)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		onBtnExitClicked()


func onBtnExitClicked() -> void:
	Sound.playSoundEffect(SoundEffects.button_click)
	queue_free()


func resetBtn() -> void:
	var off := Color8(154, 208, 240)
	for pair in [["_btnTutorial", "_txtTutorial"], ["_btnFishLib", "_txtFishLib"]]:
		var b := ui(pair[0]) as BaseButton
		b.self_modulate.a = 0
		b.disabled = false
		Utility._settings(ui(pair[1]) as Label).font_color = off
	_tutorialTab.visible = false
	_fishLibTab.visible = false


func _onActiveTab(tab: int) -> void:
	if _tab == tab:
		return
	Sound.playSoundEffect(SoundEffects.button_click)
	resetBtn()
	_tab = tab
	var on := Color.WHITE
	if tab == TAB["Tutorial"]:
		(ui("_btnTutorial") as BaseButton).self_modulate.a = 1
		(ui("_btnTutorial") as BaseButton).disabled = true
		Utility._settings(ui("_txtTutorial") as Label).font_color = on
		_tutorialTab.visible = true
		_tutorialTab._showTutorial()
	else:
		(ui("_btnFishLib") as BaseButton).self_modulate.a = 1
		(ui("_btnFishLib") as BaseButton).disabled = true
		Utility._settings(ui("_txtFishLib") as Label).font_color = on
		_fishLibTab.visible = true
	changeBackgroundFollowTab()


func changeBackgroundFollowTab() -> void:
	(ui("_imgBackground") as TextureRect).texture = load(Res.background_fish_tut if _tab == TAB["Tutorial"] else Res.background_fish_lib) as Texture2D


func activeTab(tab: int = TAB["FishLib"]) -> void:
	_onActiveTab(tab)


func getActiveTab() -> int:
	return _tab


func getFishLibTab() -> FishLibTab: return _fishLibTab
func getTutorialTab() -> TutorialTab: return _tutorialTab


## the title and the tab board fall in, the screen fades in
func _show() -> void:
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)
	for pair in [[ui("_imgTitle"), 200.0, 0.4], [ui("_imgBoardBtn"), 220.0, 0.2]]:
		var n: Control = pair[0]
		var y := n.position.y
		n.position.y = y - pair[1]
		var t := n.create_tween()
		t.tween_interval(pair[2])
		t.tween_property(n, "position:y", y, 0.48).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_fishLibTab._showFishLib()


## FishLibTab: every fish of the config, 3 per row (left / centre / right of a 560 row), in a 580 x 800 list
class FishLibTab extends Control:
	const N_ITEMS_PER_ROW := 3
	const DY := 20.0
	const ROW_WIDTH := 560.0

	var _list: ScrollList = null
	var _cells: Array = []

	func build() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list = ScrollList.new()
		_list.size = Vector2(580, 800)
		_list.position = -_list.size * 0.5
		_list.item_align = ScrollList.ItemAlign.CENTER
		add_child(_list)
		_loadFishLib()

	func _loadFishLib() -> void:
		var configs: Array = FishConfigManager.getInstance().getListConfig()
		_cells = []
		var top := Control.new()
		top.custom_minimum_size = Vector2(400, 40)
		top.size = top.custom_minimum_size
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list.add_item(top)
		var extend = null  # TODO(GĐ4): FishConfigManager.getExtendInfo (fish extend infos)
		var row: Control = null
		for i in configs.size():
			var cfg = configs[i]
			if cfg == null:
				continue
			var cell := FishCell.new()
			cell.setInfo(cfg)
			if extend is Dictionary and extend.has(cfg.getID()):
				cell.setExtendInfo(extend[cfg.getID()])
			_cells.append(cell)
			var col := i % N_ITEMS_PER_ROW
			var cs: Vector2 = cell.getContentSize()
			if col == 0:
				row = Control.new()
				row.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.custom_minimum_size = Vector2(ROW_WIDTH, cs.y + DY)
				row.size = row.custom_minimum_size
				_list.add_item(row)
			row.add_child(cell)
			var x: float = [cs.x * 0.5, ROW_WIDTH * 0.5, ROW_WIDTH - cs.x * 0.5][col]
			cell.position = Vector2(x, row.size.y * 0.5)

	func _showFishLib() -> void:
		for c in _cells:
			c.modulate.a = 0
			c.create_tween().tween_property(c, "modulate:a", 1.0, 0.2)

	func getCells() -> Array:
		return _cells


## TutorialTab (layout Res.FISH_LIB_TUT_LAYER_CSS): 3 pages sliding in the clipped panel, page "n/3", the tip of the page
class TutorialTab extends BaseNode:
	const MARGIN_X_PAGE := 25.0
	const MAX_SHOW_ANIM_PERDAY := 2
	const N_PAGES := 3

	var _indexPage := 0
	var _nodePage: Control = null
	var _listPage: Array = []
	var _pageStep := 0.0

	func build() -> void:
		name = "TutorialTab"
		syncAllChild(Res.FISH_LIB_TUT_LAYER_CSS)
		_rootNode.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui("_imgPosTemp").visible = false
		(ui("_btnLeft") as BaseButton).pressed.connect(onBtnLeftClicked)
		(ui("_btnRight") as BaseButton).pressed.connect(onBtnRightClicked)
		_initPages.call_deferred()

	func _initPages() -> void:
		var temp: Control = ui("_imgPosTemp")
		var size_ := Vector2(temp.offset_right - temp.offset_left, temp.offset_bottom - temp.offset_top)
		_pageStep = size_.x + MARGIN_X_PAGE
		_nodePage = Control.new()
		_nodePage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nodePage.position = temp.position
		ui("_panelClipping").add_child(_nodePage)
		_listPage = []
		for i in range(1, N_PAGES + 1):
			var page := TutorialPage.create(i, size_)
			page.position = Vector2(_pageStep * (i - 1), 0)
			_nodePage.add_child(page)
			_listPage.append(page)
		ui("_txtPage").move_to_front()
		ui("_txtTutorial").move_to_front()
		_indexPage = 0
		_onActivePage(1)

	func _onActivePage(pageIndex: int) -> bool:
		if pageIndex < 1 or pageIndex > _listPage.size() or pageIndex == _indexPage:
			return false
		_indexPage = pageIndex
		(ui("_btnLeft") as BaseButton).disabled = pageIndex == 1
		(ui("_btnRight") as BaseButton).disabled = pageIndex == _listPage.size()
		(ui("_txtPage") as Label).text = "%d/%d" % [pageIndex, _listPage.size()]
		var txt := ui("_txtTutorial") as Label
		var t := txt.create_tween()
		t.tween_property(txt, "modulate:a", 0.0, 0.25)
		t.tween_callback(func(): txt.text = getTextTutorialByPage())
		t.tween_property(txt, "modulate:a", 1.0, 0.25)
		return true

	func getTextTutorialByPage() -> String:
		match _indexPage:
			1: return Localization.text("TUTORIAL_SHOOT")
			2: return Localization.text("TUTORIAL_GUN")
			3: return Localization.text("TUTORIAL_FISH")
		return ""

	func onBtnLeftClicked() -> void:
		if _onActivePage(_indexPage - 1):
			_nodePage.create_tween().tween_property(_nodePage, "position:x", _nodePage.position.x + _pageStep, 0.5)

	func onBtnRightClicked() -> void:
		if _onActivePage(_indexPage + 1):
			_nodePage.create_tween().tween_property(_nodePage, "position:x", _nodePage.position.x - _pageStep, 0.5)
			var b: Control = ui("_btnRight")
			if b.has_meta(&"_remind"):
				(b.get_meta(&"_remind") as Tween).kill()
				b.remove_meta(&"_remind")
			b.scale = Vector2.ONE

	func getPageIndex() -> int:
		return _indexPage

	## the right arrow bounces (twice a day at most)
	func _showTutorial() -> void:
		if _checkCanShowAnimRemind():
			_playAnimRemindChangePage()

	func _playAnimRemindChangePage() -> void:
		var b: Control = ui("_btnRight")
		b.pivot_offset = b.size * 0.5
		b.scale = Vector2.ONE
		var x := b.position.x
		var t := b.create_tween().set_loops()
		t.tween_interval(0.1)
		t.tween_property(b, "scale", Vector2(1.15, 0.85), 12 / 30.0)
		t.parallel().tween_property(b, "position:x", x, 12 / 30.0)
		t.tween_property(b, "scale", Vector2(0.85, 1.1), 8 / 30.0)
		t.parallel().tween_property(b, "position:x", x + 5, 8 / 30.0)
		t.tween_property(b, "scale", Vector2(1.05, 0.95), 8 / 30.0)
		t.parallel().tween_property(b, "position:x", x, 8 / 30.0)
		t.tween_property(b, "scale", Vector2.ONE, 6 / 30.0)
		b.set_meta(&"_remind", t)
		get_tree().create_timer(0.1).timeout.connect(func(): Sound.playSoundEffect(SoundEffects.bc_bet_btn_jump))

	func _checkCanShowAnimRemind() -> bool:
		var today := ShopModule.getCurrentNumOfDays()
		if int(UserData.getNumberFromKey("show_fish_tut_day", 0)) != today:
			UserData.setNumberFromKey("show_fish_tut_day", today)
			UserData.setNumberFromKey("show_fish_tut_count_in_day", 1)
			return true
		var count := int(UserData.getNumberFromKey("show_fish_tut_count_in_day", 0))
		if count < MAX_SHOW_ANIM_PERDAY:
			UserData.setNumberFromKey("show_fish_tut_count_in_day", count + 1)
			return true
		return false


## FishTutorialPage1..3 (layout Res.FISH_LIB_TUT_PAGE_CCS): a 468 x 566 page. Origin = its top-left.
class TutorialPage extends Control:
	var _index := 1
	var _clip: Control = null
	var _gunBase: Control = null
	var _gun: TextureRect = null
	var _target: Control = null

	static func create(index: int, s: Vector2) -> TutorialPage:
		var p := TutorialPage.new()
		p._index = index
		p.name = "FishTutorialPage"
		p.size = s
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p._build()
		return p

	func _img(frame: String, parent: Node, centre: Vector2, s: float = 1.0, rot: float = 0.0) -> TextureRect:
		var t := TextureRect.new()
		t.texture = ResMgr.getFrame(frame)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if t.texture:
			t.size = t.texture.get_size()
		t.pivot_offset = t.size * 0.5
		t.scale = Vector2.ONE * s
		t.rotation_degrees = rot
		t.position = centre - t.pivot_offset
		parent.add_child(t)
		return t

	func _build() -> void:
		var bg := TextureRect.new()
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.size = size
		bg.texture = ResMgr.getFrame("frame_tut_3.png") if _index == 3 else load(Res.background_freemode_01) as Texture2D
		add_child(bg)
		if _index == 3:
			_buildPage3()
			return
		_clip = Control.new()
		_clip.clip_contents = true
		_clip.size = size
		_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_clip)
		var glow := NinePatchRect.new()
		glow.texture = ResMgr.getFrame("frame_tut_glow.png")
		glow.patch_margin_left = 30
		glow.patch_margin_right = 30
		glow.patch_margin_top = 30
		glow.patch_margin_bottom = 30
		glow.size = Vector2(472, size.y + 6)
		glow.position = (size - glow.size) * 0.5
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(glow)
		_initFish()
		if _index == 1:
			_initGun()
			_initHint()
		else:
			_initChooseGun()

	## (y up from the clip's bottom-left, as the JS)
	func _p(fx: float, fy: float) -> Vector2:
		return Vector2(size.x * fx, size.y * (1 - fy))

	func _initFish() -> void:
		_img("cadenpin_0_icon.png", _clip, _p(0.93, 0.93), 1.0, 210)
		_img("caxanhdai_0_icon.png", _clip, _p(0.21, 0.81), 1.0, 150)
		_img("Starfish_00000.png", _clip, _p(0.83, 0.15))
		_img("cachim_0_icon.png", _clip, _p(0.85, 0.525), 1.0, 210)
		_target = _img("cathantai_00000.png", _clip, _p(0.52, 0.5), 1.0, 60)
		var frame := [0]
		var t := _target.create_tween().set_loops()
		t.tween_interval(2 / 30.0)
		t.tween_callback(func():
			frame[0] = (frame[0] + 2) % 32
			var tex := ResMgr.getFrame("cathantai_%05d.png" % frame[0])
			if tex:
				_target.texture = tex)

	## the gun at the bottom-left (0.8) shooting at the god-of-wealth fish every 0.4 s
	func _initGun() -> void:
		_gunBase = Control.new()
		_gunBase.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gunBase.scale = Vector2.ONE * 0.8
		_gunBase.position = Vector2(0, size.y)
		_clip.add_child(_gunBase)
		var base := _img("room_gun_base.png", _gunBase, Vector2.ZERO)
		base.position = Vector2(0, -base.size.y)  # anchor (0, 0)
		var av := ResMgr.getFrame("common_avatar.png")
		var avPos := Vector2(av.get_size().x * 0.45, -av.get_size().y * 0.45) if av else Vector2(45, -45)
		_gun = _img("new_gun_6.png", _gunBase, avPos)
		_gun.pivot_offset = Vector2(0, _gun.size.y * 0.5)  # anchor (0, 0.5)
		_gun.position = avPos - _gun.pivot_offset
		_gun.rotation_degrees = -45
		if av:
			_img("common_avatar.png", _gunBase, avPos)
		var timer := Timer.new()
		timer.wait_time = 0.4
		timer.autostart = true
		timer.timeout.connect(_spawnBullet)
		add_child(timer)

	func _spawnBullet() -> void:
		if _target == null or not is_visible_in_tree():
			return
		var from := _gun.position + _gun.pivot_offset
		var to := (_target.position + _target.pivot_offset - _gunBase.position) / _gunBase.scale + Vector2(-50, 60)
		var b := _img("new_bullet_6.png", _gunBase, from, 1.0, -45)
		var t := b.create_tween()
		t.tween_property(b, "position", to - b.pivot_offset, 0.3)
		t.tween_callback(func():
			var net := _img("new_net_11.png", _gunBase, to)
			var nt := net.create_tween()
			nt.tween_property(net, "scale", Vector2.ONE * 1.5, 0.1)
			nt.tween_property(net, "scale", Vector2.ONE, 0.1)
			nt.tween_property(net, "scale", Vector2.ONE * 1.2, 0.1)
			nt.parallel().tween_property(net, "modulate:a", 0.0, 0.4)
			nt.tween_callback(net.queue_free))
		t.tween_callback(b.queue_free)

	## the touch circle and the tapping hand at the top
	func _initHint() -> void:
		var c := _img("room_touch_circle.png", _clip, _p(0.5, 0.71), 0.8)
		c.modulate.a = 0
		var ct := c.create_tween().set_loops()
		ct.tween_property(c, "modulate:a", 120 / 255.0, 0.4)
		ct.tween_property(c, "modulate:a", 1.0, 0.27)
		ct.tween_property(c, "modulate:a", 40 / 255.0, 0.67)
		var hand := _img("hand_1.png", _clip, _p(0.46, 0.85), 0.6, 180)
		var y := hand.position.y
		var ht := hand.create_tween().set_loops()
		ht.tween_property(hand, "position:y", y + 40, 0.8)
		ht.tween_property(hand, "position:y", y, 0.8)

	## GuiChooseGun (layout Res.FISH_LIB_TUT_GUN_BASE_CSS) at the bottom-left, 0.85, its gun breathing
	func _initChooseGun() -> void:
		var g := BaseNode.new()
		g.syncAllChild(Res.FISH_LIB_TUT_GUN_BASE_CSS)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.scale = Vector2.ONE * 0.85
		g.position = Vector2(0, size.y)
		add_child(g)
		var gun: Control = g.ui("_imgGun")
		gun.pivot_offset = gun.size * 0.5
		var t := gun.create_tween().set_loops()
		t.tween_property(gun, "scale", Vector2(0.9, 1.05), 0.5)
		t.tween_property(gun, "scale", Vector2(1.05, 0.95), 0.5)

	## page 3: fish -> gold, 3 rows
	func _buildPage3() -> void:
		for row in [["canoc_0_icon.png", "daily_gold1.png", 0.8, 0.65, 0.25], ["caduoi_0_icon.png", "daily_gold3.png", 0.53, 1.2, 0.2],
				["cathantai_00004.png", "daily_gold6.png", 0.22, 0.8, 0.25]]:
			_img(row[0], self, _p(row[4], row[2]), row[3], 90)
			_img("icon_next.png", self, _p(0.5, row[2]))
			var gold := _img(row[1], self, _p(0.75, row[2]))
			gold.flip_h = true

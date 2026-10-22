## GuildLeagueGuide — ported from src/game/guild/view/guild-league/GuildLeagueGuide.js
## The league guide: "how to play" (3 steps) and "tiers" (the 7 tiers, shown one by one the first time) tabs,
## black background (220), a tap anywhere closes it ("tap to close" hint fading in and out).
class_name GuildLeagueGuide
extends PopupBehavior

const POPUP_NAME := "GuildLeagueGuide"
const TAB := {"NONE": 0, "TUTORIAL": 1, "TIER": 2}

var _defaultTab: int = TAB.TUTORIAL
var _inShow := false
var _stepNodes: Array = []
var _index: int = TAB.NONE
## the tiers' show animation ran already
var _showedTiers := false


static func showPopup(parent: Node = null, tab: int = 0) -> GuildLeagueGuide:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := parent.get_node_or_null(POPUP_NAME) as GuildLeagueGuide
	if popup == null:
		popup = GuildLeagueGuide.new(tab)
		popup.name = POPUP_NAME
		parent.add_child(popup)
		popup.show_popup()
	return popup


func _init(tab: int = 0) -> void:
	super()
	_defaultTab = tab if tab != 0 else TAB.TUTORIAL
	_initCCS()
	_initStates()
	_initBackground()
	_initData()
	_initEvent()
	_localize()


func _initCCS() -> void:
	syncAllChild(Ccs.GuildLeagueGuide)


## meow.cc.createBlackLayer(220) + the RootPopup listeners (a tap that no widget takes closes, back key)
func _initBackground() -> void:
	_initPopup(220)


func _initData() -> void:
	_inShow = false
	_stepNodes = [ui("_nodeStep_1"), ui("_nodeStep_2"), ui("_nodeStep_3")]
	_index = TAB.NONE
	_showedTiers = false


func _initStates() -> void:
	(ui("_imgBtnBar") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(true, true)
	ActionUtils.fadeIdle(ui("_txtHint"))


func _initEvent() -> void:
	(ui("_btnTier") as BaseButton).pressed.connect(_activeTab.bind(TAB.TIER))
	(ui("_btnTutorial") as BaseButton).pressed.connect(_activeTab.bind(TAB.TUTORIAL))


func _onBtnCloseClicked() -> void:
	if _inShow:
		return
	super()


func _localize() -> void:
	(ui("_txtTier") as Label).text = Localization.text("txt_guild_tier")
	(ui("_txtHint") as Label).text = Localization.text("TXT_TAP_TO_CLOSE")
	(ui("_txtTutorial") as Label).text = Localization.text("TXT_HOW_TO_PLAY")
	for i in range(1, 4):
		(ui("_txtStep_%d" % i) as Label).text = Localization.text("txt_guild_league_tut_%d" % i)
	for i in range(1, 8):
		(ui("_txtTier%d" % i) as Label).text = Localization.text("txt_guild_tier_%d" % i)
	(ui("_txtRibbonTier") as Label).text = Localization.text("txt_list").to_upper()
	Utility.reloadImageTexture(ui("_imgTitle"), "txt_huongdan.png")


func getActiveTab() -> int:
	return _index


func _activeTab(tab: int) -> void:
	if _index == tab:
		return
	_index = tab
	var btnTier: BaseButton = ui("_btnTier")
	var btnTutorial: BaseButton = ui("_btnTutorial")
	# reset state
	btnTier.modulate.a = 0
	btnTier.disabled = false
	btnTutorial.modulate.a = 0
	btnTutorial.disabled = false
	Utility.setTextColor(ui("_txtTier"), Color("#E9D9C2"))
	Utility.setTextColor(ui("_txtTutorial"), Color("#E9D9C2"))
	(ui("_pnlTut") as CanvasItem).visible = false
	(ui("_pnlTier") as CanvasItem).visible = false
	# active
	if tab == TAB.TIER:
		btnTier.modulate.a = 1
		btnTier.disabled = true
		(ui("_pnlTier") as CanvasItem).visible = true
		Utility.setTextColor(ui("_txtTier"), Color("#94422C"))
		showTiers()
	elif tab == TAB.TUTORIAL:
		btnTutorial.modulate.a = 1
		btnTutorial.disabled = true
		(ui("_pnlTut") as CanvasItem).visible = true
		Utility.setTextColor(ui("_txtTutorial"), Color("#94422C"))


func _hideNodes() -> void:
	for node in _stepNodes:
		(node as CanvasItem).modulate.a = 0


func _showNodes() -> void:
	var dt := 0.15
	var duration := 0.1
	for i in _stepNodes.size():
		var node: CanvasItem = _stepNodes[i]
		if is_instance_valid(node):
			var t := node.create_tween()
			t.tween_interval(i * (dt + duration))
			t.tween_property(node, "modulate:a", 1.0, duration)


## runActionShow: scale 0.1 -> 1.1 -> 1 with a fade, then the steps one by one (taps ignored meanwhile)
func runActionShow() -> void:
	_hideNodes()
	_inShow = true
	var root := getRootNode()
	root.pivot_offset = root.size * 0.5
	root.scale = Vector2.ONE * 0.1
	root.modulate.a = 100 / 255.0
	var t := root.create_tween()
	t.tween_property(root, "scale", Vector2.ONE * 1.1, 0.15)
	t.tween_property(root, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		_inShow = false
		_showNodes())
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.4)


## the 7 tiers fade in one by one, each medal drops into place, its name pops
func showTiers() -> void:
	if _showedTiers:
		return
	_showedTiers = true
	var delay := 0.15
	for i in range(7):
		var container: Control = ui("_tier%d" % (i + 1))
		var tier: Control = ui("_imgTier%d" % (i + 1))
		var txt: Control = ui("_txtTier%d" % (i + 1))
		var y := tier.position.y
		container.modulate.a = 0
		var tc := container.create_tween()
		tc.tween_interval(delay * i)
		tc.tween_property(container, "modulate:a", 1.0, delay + 0.05)
		# tier.y = 0 (Cocos: the container's bottom), then moveTo its y
		tier.position.y = container.size.y - tier.pivot_offset.y
		var tt := tier.create_tween()
		tt.tween_interval(delay * i)
		tt.tween_property(tier, "position:y", y, delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		txt.pivot_offset = txt.size * 0.5
		ProphecyWidgets.scalePopup(txt, 0, 1.2, delay * i)


func setDefaultTab(tab: int) -> void:
	_defaultTab = tab


## onEnter
func _ready() -> void:
	super()
	_activeTab(_defaultTab)

## BingoScene — ported from src/game/mini-game/menu/bingo/view/BingoScene.js (BingoLayer, layout Res.BINGO_SCENE_CSS)
## Screen of Bingo / hotpot (ScreenMgr SCREEN_ID.BINGO): bet gold for a ticket of 3 numbers; the mermaid calls
## numbers one by one (each dish hops along the plates and flies to the tickets that have it), "wait" with 2 of 3,
## the tickets with all 3 share the pot (coins fly to the winners, crown, "Thắng +N").
## Children of _imgLayer use Cocos points of _imgLayer (y up) through _lp().
## TODO(GĐ4): GuiConfirmAction (quit / cannot quit / cannot bet use the common confirm / inform popups)
class_name BingoScene
extends BaseNode

const Z_ORDER := {MERMAID = 1, BET_TABLE = 2, NUMBER_BOX = 3, GOLD_WIN_EFFECT = 4, BUTTON = 5, BLACK_LAYER = 6,
	PLAYER = 7, TIMER = 8, USER = 9, GOLD_BET = 10, TUTORIAL = 11, CHAT = 12, HUD = 13, INTERACT_MENU = 14,
	NOC_DEALER = 15, ANIM_WAITING = 16}
const PLAYER_POS := [
	{pX = 20, pY = 32, isLeft = true}, {pX = 80, pY = 32, isLeft = false},
	{pX = 18, pY = 42, isLeft = true}, {pX = 82, pY = 42, isLeft = false},
	{pX = 18, pY = 52, isLeft = true}, {pX = 82, pY = 52, isLeft = false},
	{pX = 20, pY = 62, isLeft = true}, {pX = 80, pY = 62, isLeft = false},
]
const MAX_GOLD_IN_TABLE := 200
const MAX_GOLD_IN_EFFECT_BET := 15
const TEXT_EFFECT_FIRST_POSX := -142.0
const TEXT_EFFECT_FIRST_SCALEX := 1.4
const TEXT_EFFECT_FIRST_SCALEY := 1.0
const TEXT_EFFECT_FIRST_OPACITY := 0.0
const RESULT_EVENT_ID := {SHOW_USER_NUMBER = 0, GET_NUMBER = 1, DETECT_NUMBER = 2, EFFECT_WIN_FINISH = 3}
const POS_NUMBER_APPEAR := Vector2(0.10, 0.65)
const TIME_GET_NUMBER := 1.0
const TIME_DETECT_NUMBER := 1.0
const TIME_EACH_NUMBER := 2.0
const TOTAL_TIME_SHOW_NUMBER := 1.0
const TIME_SHOW_WIN := 4.5
const MAX_SHOW_DISHES := 5
const STATUS := BingoNetworkHandler.STATUS

static var instance: BingoScene = null
## packets that came before the scene (replayed in onEnter)
static var queueCallback: Array = []
static var enteredCallback: Callable = Callable()

var guiUser: BingoUserUI = null
var _listGuiPlayer: Array = []
var _guiMermaid: BingoMermaid = null
var _chatBox: MiniGameChatBox = null
var _guiChat: BingoChatUI = null
var guiTimer: BingoTimerUI = null
var _highLightLayer: ColorRect = null
var _tutorialLayer: Control = null
var _tutoriaBlacklLayer: ColorRect = null
var _guide: BingoGuideUI = null
var _haveBetOnTable := false
var _listBetGold: Array = []
var _listNumber: Array = []
var _listNumberPos: Array = []
var _currGold := 0.0
var _isPaused := false
var _isResumed := false
var _pausedTimeReal := 0.0
var _pausedTimeBingo := 0.0
var _statusOnPaused = null
var numGoldWin = null
var numGoldWinMove := 0
var numPlayersWin := 0
var resultEffect := false
var calloutBet: GuiCallOut = null
var calloutRemainTimeFinish: GuiCallOut = null
var _mermaidNofify := false
var _remainTimeMermaidNotify := 0
var _actionTween: Tween = null  # this.runAction / stopAllActions of the layer
var _goldLabelTimer: Timer = null
var _mermaidTimer: Timer = null
var _remainTimer: Timer = null


func _init() -> void:
	super()
	syncAllChild(Res.BINGO_SCENE_CSS)
	offTouchSound()
	_initCCS()
	_localize()
	_initData()
	_initGUI()
	_initZOrder()
	_reset()


func _layer() -> Control:
	return ui("_imgLayer")


## Cocos point in _imgLayer -> Godot local
func _lp(p: Vector2) -> Vector2:
	return Vector2(p.x, _layer().size.y - p.y)


func _initCCS() -> void:
	for i in range(2, 6):
		_listNumberPos.append((ui("_pos%d" % i) as Control).position)
	Utility._settings(ui("_labelGoldWin")).font = Utility.getNumberFont()
	var bg := _layer() as TextureRect
	bg.texture = load(Res.background_hotpot)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	# the gold bar is a sprite: its label sits at (50 %, 44 %) of it
	var lbl: Control = ui("_labelGoldWin")
	lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lbl.size = Vector2(91, 44)
	lbl.position = Vector2(0, 74 * (0.5 - 0.44)) - lbl.size * 0.5
	# setImageTexture("rating.png", forceLocal): the loose file in particular/, not the login.plist frame
	if hasUi("_imgRating"):
		(ui("_imgRating") as TextureRect).texture = ResMgr.getTexture(Res.rating_png)


func _localize() -> void:
	var waiting: Label = ui("_labelWaitingOther")
	waiting.text = Localization.text("txt_waiting_other_player")
	TextUtils.fitTextWidth(waiting, (ui("_imgTable") as Control).size.x - 20)
	Utility.reloadImageTexture(ui("_imgStart"), "txt_dat_de_vn.png")
	Utility.reloadImageTexture(ui("_imgResult"), "BocSoNha.png")
	Utility.reloadImageTexture(ui("_imgWaiting"), "ChotiNha.png")
	Utility.reloadImageTexture(ui("_imgHint"), "ChamdedatHighlight.png")


func _initData() -> void:
	_haveBetOnTable = false
	_listBetGold = []
	_listNumber = []
	_currGold = 0
	_isPaused = false
	_isResumed = false


func _initGUI() -> void:
	var L := _layer()
	guiUser = BingoUserUI.new()
	guiUser.name = "bingo_gui_user"
	L.add_child(guiUser)
	_listGuiPlayer = []
	_listGuiPlayer.resize(BingoConstant.MAX_PLAYERS)
	for i in range(BingoConstant.MAX_PLAYERS - 1, -1, -1):
		var p := BingoPlayerUI.new()
		L.add_child(p)
		p.visible = true
		p._setSide(BingoPlayerUI.DIRECT.LEFT if PLAYER_POS[i].isLeft else BingoPlayerUI.DIRECT.RIGHT)
		_listGuiPlayer[i] = p
	_guiMermaid = BingoMermaid.new()
	_guiMermaid.name = "bingo_gui_mermaid"
	L.add_child(_guiMermaid)
	_guiMermaid.playActionNormal()
	_chatBox = MiniGameChatBox.new()
	_chatBox.z_index = 30  # a sibling of the whole layout in the JS (drawn over it)
	add_child(_chatBox)
	_guiChat = BingoChatUI.new()
	L.add_child(_guiChat)
	_guiChat.setChatPanelVisible(false)
	guiTimer = BingoTimerUI.new()
	L.add_child(guiTimer)
	guiTimer.visible = false
	_highLightLayer = ColorRect.new()
	_highLightLayer.color = Color(0, 0, 0, 127.0 / 255)
	_highLightLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highLightLayer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_highLightLayer.z_index = Z_ORDER.BLACK_LAYER
	L.add_child(_highLightLayer)
	_highLightLayer.visible = false


func _initZOrder() -> void:
	_guiMermaid.z_index = Z_ORDER.MERMAID
	(ui("_imgTable") as Control).z_index = Z_ORDER.BET_TABLE
	if hasUi("_imgRating"):
		(ui("_imgRating") as Control).z_index = Z_ORDER.BET_TABLE
	guiUser.z_index = Z_ORDER.USER
	# inside the table (Godot z adds up): number box / bet light above the bet button, all under the players
	for n in ["_imgNumberBox", "_imgBtnBet", "_imgLightBet"]:
		(ui(n) as Control).z_index = 1
	(ui("_labelWaitingOther") as Control).z_index = 1
	(ui("_imgHint") as Control).z_index = Z_ORDER.NUMBER_BOX
	(ui("_btnChat") as Control).z_index = Z_ORDER.BUTTON
	(ui("_btnExit") as Control).z_index = Z_ORDER.BUTTON
	guiTimer.z_index = Z_ORDER.TIMER
	(ui("_imgWaiting") as Control).z_index = Z_ORDER.GOLD_BET + 1
	(ui("_labelRound") as Control).z_index = Z_ORDER.GOLD_BET + 1
	for p in _listGuiPlayer:
		p.z_index = Z_ORDER.PLAYER
	_guiChat.z_index = Z_ORDER.CHAT


## positions that need the real layer size
func _layout() -> void:
	var L := _layer()
	var w := L.size.x * L.scale.x
	var h := L.size.y * L.scale.y
	guiUser.position = _lp(Vector2(w * 0.5, 120))
	var deltaHeight := GameUtils.getWinSize(self).y - 1136
	for i in BingoConstant.MAX_PLAYERS:
		var x: float = PLAYER_POS[i].pX * w * 0.01
		var y: float = PLAYER_POS[i].pY * h * 0.01 - deltaHeight * 0.25
		_listGuiPlayer[i].position = _lp(Vector2(x, y))
	var table: Control = ui("_imgTable")
	_guiMermaid.position = _lp(Vector2(w * 0.5, UIUtils.getCocosY(table) + table.size.y * 0.5 + 70))
	_chatBox.setBoxSize(Vector2(160, 130))
	_chatBox.position = Vector2(10, 100)  # centre (90, H - 100 - 65)
	_guiChat.position = _lp(Vector2(L.size.x * 0.5, L.size.y * 0.2641))
	guiTimer.position = _lp(Vector2(w * 0.5, h * 0.7))
	(ui("_imgBarGold") as Node2D).position = _lp(Vector2(L.size.x * 0.5, L.size.y * 0.6001))


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null
	Sound.stopMusic()


func _ready() -> void:
	_layout()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_layout()
	_initSchedule()
	UnlockFeatureData.getInstance().saveCurrentLevel()


## onEnter: music, the enter callback, the queued packets
func onEnter() -> void:
	instance = self
	Sound.playMusic(SoundEffects.soundMusic_bingo_bgm, true)
	PegasusBroadcast.broadcast()
	if enteredCallback.is_valid():
		var cb := enteredCallback
		enteredCallback = Callable()
		cb.call()
	processQueueCallback()


func processQueueCallback() -> void:
	while not queueCallback.is_empty():
		var cb: Callable = queueCallback.pop_front()
		if cb.is_valid():
			cb.call()


## the mermaid asks for bets after 2 s and every 7 s
func _initSchedule() -> void:
	get_tree().create_timer(2).timeout.connect(func():
		if not is_instance_valid(self):
			return
		var status = BingoManager.getInstance().getStatus()
		if not (_haveBetOnTable or status == STATUS.RESULT or status == STATUS.FINISHED) and instance != null:
			mermaidChatBet())
	_mermaidTimer = Timer.new()
	_mermaidTimer.wait_time = 7
	add_child(_mermaidTimer)
	_mermaidTimer.timeout.connect(mermaidChatBet)
	_mermaidTimer.start()


func stopAllActions() -> void:
	if _actionTween:
		_actionTween.kill()
		_actionTween = null


## this.runAction(sequence): one layer action at a time
func _runAction() -> Tween:
	stopAllActions()
	_actionTween = create_tween()
	return _actionTween


# ──────────────────────── Tutorial ────────────────────────

func _addTutorial() -> void:
	if _tutorialLayer:
		return
	var L := _layer()
	_tutoriaBlacklLayer = ColorRect.new()
	_tutoriaBlacklLayer.color = Color(0, 0, 0, 150.0 / 255)
	_tutoriaBlacklLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutoriaBlacklLayer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tutoriaBlacklLayer.z_index = Z_ORDER.TUTORIAL - 1
	L.add_child(_tutoriaBlacklLayer)
	_tutorialLayer = Control.new()
	_tutorialLayer.name = "tutorialLayer"
	_tutorialLayer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tutorialLayer.z_index = Z_ORDER.TUTORIAL + 1
	_tutorialLayer.mouse_filter = Control.MOUSE_FILTER_STOP  # swallows every touch while shown, closes on release
	_tutorialLayer.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_hideTutorial())
	L.add_child(_tutorialLayer)
	# _btnBet.getPosition() is a point of the table, used as a layer point (as in the JS)
	var bet: Control = ui("_btnBet")
	var pos := Vector2(UIUtils.getCocosX(bet), UIUtils.getCocosY(bet))
	addCallOutTutorial(Localization.text("txt_Bingo_tutorial_1"), pos + Vector2(0, 50), GuiCallOut.TYPE_TOP_LEFT, true)
	addCallOutTutorial(Localization.text("txt_Bingo_tutorial_2"), guiUser.getTutorialBetButtonPosition(), GuiCallOut.TYPE_TOP_LEFT, true)
	_tutorialLayer.visible = false
	_tutoriaBlacklLayer.visible = false
	var textBg := LatCaScene.BCChat_slot(Localization.text("txt_Bingo_tutorial_3"))
	textBg.position = _lp(pos + Vector2(0, -50)) - textBg.size * 0.5
	_tutorialLayer.add_child(textBg)
	var imageTutorial := BaseNode.new()
	imageTutorial.syncAllChild(Res.BINGO_TUTORIAL_ELEMENT)
	_tutorialLayer.add_child(imageTutorial)
	imageTutorial.position = _lp(pos + Vector2(0, -130))


func _showTutorial() -> void:
	if not _tutorialLayer:
		_addTutorial()
	_tutorialLayer.visible = true
	_tutoriaBlacklLayer.visible = true
	guiUser.z_index = Z_ORDER.TUTORIAL
	_hideGuide()


func _hideTutorial() -> void:
	if not _tutorialLayer:
		return
	_tutorialLayer.visible = false
	_tutoriaBlacklLayer.visible = false
	guiTimer.z_index = Z_ORDER.TIMER
	guiUser.z_index = Z_ORDER.USER
	var b := _tutorialLayer.get_node_or_null("btnBet")
	if b:
		b.queue_free()
	if guiTimer.visible:
		_showGuide()


func addCallOutTutorial(content: String, cocosPos: Vector2, type: int, v: bool) -> void:
	var c := GuiCallOut.create(content, type)
	c.z_index = Z_ORDER.HUD
	_tutorialLayer.add_child(c)
	c.position = _lp(cocosPos)
	c.visible = v


# ──────────────────────── Timer ────────────────────────

func updateRemainingBetTime(time: float) -> void:
	if not is_instance_valid(guiTimer):
		return
	if time > 0:
		(ui("_labelWaitingOther") as Control).visible = false
		guiTimer.visible = true
		guiTimer.updateRemainingBetTime(time)


func setCanBet(_canBet: bool) -> void:
	pass


func updateLabelWaiting() -> void:
	(ui("_labelWaitingOther") as Control).visible = \
		BingoManager.getInstance().getStatus() == STATUS.READY and _haveBetOnTable


# ──────────────────────── Guide ────────────────────────

func _addGuide() -> void:
	if _guide:
		return
	_guide = BingoGuideUI.new()
	_guide.position = GameUtils.toLocal(_layer(), GameUtils.getWorldPosition(ui("_btnBet")))
	_guide.visible = false
	_guide.z_index = Z_ORDER.TUTORIAL
	_layer().add_child(_guide)


func _showGuide() -> void:
	if _tutorialLayer and _tutorialLayer.visible:
		return
	if not is_instance_valid(_guide):
		return
	var currDay := DailyModule.getCurrentNumOfDays()
	_guide.showGuide(UserData.getNumberFromKey("guide_bet_bingo", 0) != currDay)
	_guide.visible = true
	(ui("_imgHint") as Control).modulate.a = 1.0


func _hideGuide(remove: bool = false) -> void:
	(ui("_imgHint") as Control).modulate.a = 127.0 / 255
	if not is_instance_valid(_guide):
		return
	if remove:
		_guide.queue_free()
		_guide = null
	else:
		_guide.visible = false


# ──────────────────────── Start / result texts ────────────────────────

## getActionTextMove / Scale / Fade: the text slides in from the left (anchor x = 1), squashes, waits, slides out
func _textEffect(img: Control, waitAfter: float, onDone: Callable) -> void:
	var win := GameUtils.getWinSize(self)
	img.visible = true
	img.pivot_offset = Vector2(img.size.x, img.size.y * 0.5)
	var sx := img.scale.x
	var sy := img.scale.y
	img.position.x = TEXT_EFFECT_FIRST_POSX - img.pivot_offset.x
	img.modulate.a = TEXT_EFFECT_FIRST_OPACITY
	var x1 := win.x * 0.5 + img.size.x * 0.5 * sx - img.pivot_offset.x
	var x2 := win.x + img.size.x - img.pivot_offset.x
	var m := img.create_tween()
	m.tween_property(img, "position:x", x1, 0.2)
	m.tween_interval(1)
	m.tween_property(img, "position:x", x2, 0.15)
	var s := img.create_tween()
	s.tween_property(img, "scale", Vector2(0.2 * sx, sy), 0.2)
	s.tween_property(img, "scale", Vector2(1.2 * sx, sy), 0.1)
	s.tween_property(img, "scale", Vector2(0.8 * sx, sy), 0.1)
	s.tween_property(img, "scale", Vector2(sx, sy), 0.06)
	var f := img.create_tween()
	f.tween_property(img, "modulate:a", 1.0, 0.2)
	f.tween_interval(1)
	f.tween_property(img, "modulate:a", 0.0, 0.15)
	var d := img.create_tween()
	d.tween_interval(1.35 + waitAfter)
	d.tween_callback(onDone)


func doActionStart() -> void:
	(ui("_labelRound") as Control).visible = false
	guiUser.setAutoBetEnabled(false)
	(ui("_btnBet") as Control).visible = false
	var img: Control = ui("_imgStart")
	img.z_index = Z_ORDER.GOLD_BET + 1
	_textEffect(img, 0.4, doStart)
	_guiMermaid.playActionNormal()


func doStart() -> void:
	guiUser.setAutoBetEnabled(true)
	(ui("_imgStart") as Control).visible = false
	(ui("_btnBet") as Control).visible = true
	BingoManager.getInstance().updateFlagCanBet(true)
	BingoManager.getInstance().checkUserAutoBet()
	var status = BingoManager.getInstance().getStatus()
	if status != null and status != STATUS.RESULT:
		_addGuide()
		_showGuide()
		Sound.playSoundEffect(SoundEffects.bingo_buy_ticket)


func doActionResult() -> void:
	Sound.playSoundEffect(SoundEffects.bc_dat_de)
	var img: Control = ui("_imgResult")
	if not is_instance_valid(img):
		return
	img.z_index = Z_ORDER.GOLD_BET + 1
	if _guide:
		_hideGuide(false)
	_textEffect(img, 0.0, result)


func result() -> void:
	numGoldWin = calGoldWin()


# ──────────────────────── Rings (gifts) ────────────────────────

func getInteractMenu() -> BingoInteractUI:
	return _layer().get_node_or_null("interact_menu_layer") as BingoInteractUI


func _showInteractMenu(id: int, userName: String, avatar: String, _hud = null) -> void:
	if getInteractMenu():
		return
	var m := BingoInteractUI.new()
	m.name = "interact_menu_layer"
	m.z_index = Z_ORDER.INTERACT_MENU
	_layer().add_child(m)
	m.position = _lp(_layer().size * 0.5)
	m.setId(id)
	m.setUserName(userName)
	m.setAvatar(avatar)
	m.runActionAppear()


func _hideInteractMenu() -> void:
	var m := getInteractMenu()
	if m:
		m.name = "interact_menu_closing"
		m.runActionDisappear()


func doActionUserSendRing(toId: int) -> void:
	var p := getGUIPlayer(toId)
	if p and guiUser:
		Sound.playSoundEffect(SoundEffects.tang_nhan)
		var m := getInteractMenu()
		if m:
			m.refreshRings()
		doActionRingFly(guiUser.getGoldPosition(), p.getGoldPosition())


func doActionUserTakeRing(fromId: int) -> void:
	var p := getGUIPlayer(fromId)
	if p and guiUser:
		Sound.playSoundEffect(SoundEffects.tang_nhan)
		doActionRingFly(p.getGoldPosition(), guiUser.getGoldPosition())


func doActionPlayerSendRing(fromId: int, toId: int) -> void:
	var a := getGUIPlayer(fromId)
	var b := getGUIPlayer(toId)
	if a and b:
		Sound.playSoundEffect(SoundEffects.tang_nhan)
		doActionRingFly(a.getGoldPosition(), b.getGoldPosition())


## a ring hops up and flies between two seats (Cocos world points)
func doActionRingFly(fromWorld: Vector2, toWorld: Vector2) -> void:
	var ring := Sprite2D.new()
	ring.texture = ResMgr.getTexture("common_small_ring.png")
	ring.z_index = Z_ORDER.GOLD_BET
	_layer().add_child(ring)
	ring.position = GameUtils.toLocal(_layer(), fromWorld)
	var t := ring.create_tween()
	t.tween_property(ring, "position", Vector2(10, -30), 8 / 30.0).as_relative()
	t.tween_property(ring, "rotation_degrees", 0.0, 8 / 30.0)
	t.parallel().tween_property(ring, "position", GameUtils.toLocal(_layer(), toWorld), 9 / 30.0)
	t.parallel().tween_property(ring, "scale", Vector2.ONE, 8 / 30.0)
	t.tween_property(ring, "modulate:a", 0.0, 0.01)
	t.tween_callback(ring.queue_free)


func updateRing() -> void:
	var m := getInteractMenu()
	if m:
		m.refreshRings()


# ──────────────────────── Reset ────────────────────────

func _reset() -> void:
	stopAllActions()
	_resetData()
	_highLightLayer.visible = false
	for n in ["_imgStart", "_imgResult", "_imgWaiting", "_labelRound", "_labelWaitingOther"]:
		(ui(n) as Control).visible = false
	(ui("_imgBarGold") as Node2D).visible = false
	_clearGoldBetting()
	_clearListBingoNumber()


func _resetData() -> void:
	_currGold = 0
	_haveBetOnTable = false


func _clearGoldBetting() -> void:
	for g in _listBetGold:
		if is_instance_valid(g):
			g.queue_free()
	_listBetGold = []


func _clearListBingoNumber() -> void:
	for n in _listNumber:
		if is_instance_valid(n):
			n.queue_free()
	_listNumber = []


# ──────────────────────── Buttons / popups ────────────────────────

func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnExit"):
		_onEventLeaveRoom()
	elif sender == ui("_btnChat"):
		_guiChat.setChatPanelVisible(not _guiChat.isChatPanelVisible())
	elif sender == ui("_btnHelp"):
		if _tutorialLayer and _tutorialLayer.visible:
			_hideTutorial()
		else:
			_showTutorial()
	elif sender == ui("_btnBet"):
		_onBtnBetClicked()


func onTouchBeganEvent(_sender: Control) -> void:
	Sound.playSoundEffect(SoundEffects.button_click)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_onEventLeaveRoom()


func _canQuit() -> bool:
	var status = BingoManager.getInstance().getStatus()
	return status != STATUS.RESULT or not BingoData.getInstance().user.haveBet()


func _onEventLeaveRoom() -> void:
	if _canQuit():
		showPopupQuit()
	else:
		showPopupCannotQuit()


func showPopupQuit() -> void:
	PopupManager.showPopupConfirm("popup_quit", Localization.text("notice_confirm_leave_zone"), "emo_6.png", func():
		if _canQuit():
			queueCallback = []
			# called to a freemode room: that sends the leave request and goes to the room
			if not BingoManager.getInstance().checkBeingCallToFreemodeRoom(true):
				ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
				BingoNetworkHandler.getInstance().sendBingoLeaveRequest()
		else:
			showPopupCannotQuit())


func showPopupCannotQuit() -> void:
	PopupManager.showPopupInform("txt_cannot_leave_room", "emo_21.png", true, "popup_cannot_quit")


func showPopupCannotBet() -> void:
	PopupManager.showPopupInform("txt_cannot_bet", "emo_21.png", true, "popup_cannot_bet")


func showPopupKick(message: String) -> void:
	var parent := PopupManager.getParentForPopup()
	if not is_instance_valid(parent) or parent.has_node("popup_kick"):
		return
	var popup := PopupInformWithEmo.new()
	popup.name = "popup_kick"
	popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	popup.runActionAppear()
	popup.setEmo("emo_16.png")
	popup.setMessage(message)
	popup.setOkFunc(func():
		if not BingoManager.getInstance().checkBeingCallToFreemodeRoom(false):
			ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY))


func _onBtnBetClicked() -> void:
	var manager := BingoManager.getInstance()
	if manager.getStatus() == STATUS.RESULT and BingoData.getInstance().user.haveBet():
		return
	if not manager.getCanBet():
		showPopupCannotBet()
		return
	manager._onUserBet()


# ──────────────────────── Chat ────────────────────────

func userChat(content: String, isEmo: bool) -> void:
	var p := guiUser.getChatPosition()
	if isEmo:
		spawnEmo(content, p)
	else:
		spawnCallOut(content, p, GuiCallOut.TYPE_TOP_RIGHT)
		var user := BingoData.getInstance().user
		if user:
			_chatBox.addMessage(MeowUtils.sortenString(user.getDisplayName(), 12) + ": " + content)


func userShowTitle(id: int, level: int) -> void:
	showTitle(id, level, guiUser.getChatPosition(), false, null, UserData.currentUserId)


## Cocos point of a seat in the layer
func _playerPos(p: BingoPlayerUI) -> Vector2:
	return Vector2(p.position.x, _layer().size.y - p.position.y)


func playerChat(playerId: int, content: String, isEmo: bool) -> void:
	var player := getGUIPlayer(playerId)
	if not player:
		return
	var sp := _playerPos(player)
	if isEmo:
		spawnEmo(content, sp, true, player._side)
	else:
		var pos := sp + Vector2(100 if player._side == BingoPlayerUI.DIRECT.LEFT else -100, 0)
		var type := GuiCallOut.TYPE_TOP_LEFT if sp.x > _layer().size.x * 0.5 else GuiCallOut.TYPE_TOP_RIGHT
		spawnCallOut(content, pos, type)
		var d := BingoData.getInstance().getPlayer(playerId)
		if d:
			_chatBox.addMessage(MeowUtils.sortenString(d.getDisplayName(), 12) + ": " + content)


func playerShowTitle(playerId: int, id: int, level: int) -> void:
	var p := getGUIPlayer(playerId)
	if p:
		showTitle(id, level, _playerPos(p), true, p._side, playerId)


## a medal for 2 s (one per user): beside a seat (60 %, 130 px towards the table) or over me (110 %, 80 px up)
func showTitle(id: int, level: int, cocosPos: Vector2, isPlayer: bool, side, userId: int) -> void:
	var n := "IconTitle_" + str(userId)
	var old := _layer().get_node_or_null(n)
	if old:
		old.name = n + "_old"
		old.queue_free()
	var icon := PersonalRecordIcon.create()
	icon.setInfo(id, level)
	icon.showTitle()
	icon.name = n
	icon.z_index = Z_ORDER.HUD
	_layer().add_child(icon)
	if isPlayer:
		icon.scale = Vector2.ONE * 0.6
		cocosPos.x += 130 if side == BingoPlayerUI.DIRECT.LEFT else -130
	else:
		icon.scale = Vector2.ONE * 1.1
		cocosPos.y += 80
	icon.position = _lp(cocosPos)
	PersonalRecordUtils.runActionShow(icon)


## emoticon rising (mine) or sliding sideways (a seat, 75 %), bobbing, fading
func spawnEmo(fileName: String, cocosPos: Vector2, isPlayer: bool = false, side = null) -> void:
	var tex := ResMgr.getFrame(fileName)
	if tex == null:
		return
	var emo := Sprite2D.new()
	emo.texture = tex
	emo.z_index = Z_ORDER.HUD
	_layer().add_child(emo)
	emo.position = _lp(cocosPos)
	var move := Vector2(0, -80)
	if isPlayer:
		emo.scale = Vector2.ONE * 0.75
		move = Vector2(130 if side == BingoPlayerUI.DIRECT.LEFT else -130, 0)
	if BingoUtils.isMermaidEmo(fileName):
		emo.scale -= Vector2.ONE * 0.35
	var t := emo.create_tween()
	t.tween_property(emo, "position", move, 0.5).as_relative()
	var shake := move / 10.0
	for k in [1, -1, 1, -1]:
		t.tween_property(emo, "position", shake * k, 0.5).as_relative()
	t.tween_property(emo, "modulate:a", 0.0, 0.5)
	t.tween_callback(emo.queue_free)


## callout fading in 1 s, staying 1 s, fading out 1 s
func spawnCallOut(content: String, cocosPos: Vector2, type: int) -> GuiCallOut:
	var c := GuiCallOut.create(content, type)
	c.z_index = Z_ORDER.HUD * 2
	_layer().add_child(c)
	c.position = _lp(cocosPos)
	c.modulate.a = 0
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 1.0, 1.0)
	t.tween_interval(1)
	t.tween_property(c, "modulate:a", 0.0, 1.0)
	t.tween_callback(c.queue_free)
	return c


func onPlayerLeaveRoom(playerId: int) -> void:
	var p := getGUIPlayer(playerId)
	if p:
		p.playEffectHasNotTicket()
		p._setNoneStatus()
		p.hideCrown()
		p._playerId = -1
		p._isBet = false
		p._isShowedNumber = false
		var status = BingoManager.getInstance().getStatus()
		if status == STATUS.STARTED or status == STATUS.READY:
			calGoldWin()


# ──────────────────────── Bets ────────────────────────

func doActionUserBet(amount: float, numPlayer: int) -> void:
	if not is_instance_valid(guiUser):
		return
	if not (ui("_imgBarGold") as Node2D).visible:
		showBarGoldWin()
	_haveBetOnTable = true
	guiUser.betGold(amount)
	doEffectBet(amount, guiUser.getPositionUserGoldIcon())
	calGoldWin(numPlayer)
	Sound.playSoundEffect(SoundEffects.latca_bet)
	if _guide:
		UserData.setNumberFromKey("guide_bet_bingo", DailyModule.getCurrentNumOfDays())
		_hideGuide(true)


func doActionPlayerBet(playerId: int, amount: float) -> void:
	var p := getGUIPlayer(playerId)
	if p:
		doEffectBet(amount, p.getGoldPosition())
		p._onBetAction()
	calGoldWin()


## coins (1 per 1000, max 15) fly from the bettor to the middle of the table
func doEffectBet(amount: float, fromWorld: Vector2) -> void:
	var L := _layer()
	var n := 0
	if amount == 0:
		n = int(roundf(randf_range(5, MAX_GOLD_IN_EFFECT_BET)))
	else:
		n = mini(ceili(amount / 1000.0), MAX_GOLD_IN_EFFECT_BET)
	var center := Vector2(L.size.x * 0.5 + randf_range(-17, 17), L.size.y * 0.47 + randf_range(-60, 60))
	var from := GameUtils.toLocal(L, fromWorld)
	for i in n:
		var g := Sprite2D.new()
		g.texture = ResMgr.getTexture("common_gold.png")
		g.scale = Vector2.ONE * 0.5
		g.z_index = Z_ORDER.GOLD_BET
		L.add_child(g)
		g.position = from
		var to := _lp(center + Vector2(randf_range(-60, 60), randf_range(-60, 60)))
		var deg := randf_range(0, 360)
		var t := g.create_tween()
		t.tween_property(g, "position", to, 0.2)
		t.parallel().tween_property(g, "rotation_degrees", deg, 0.2)
		if i == n - 1:
			t.tween_callback(optGoldEffect)
		_listBetGold.append(g)


func optGoldEffect() -> void:
	var need := _listBetGold.size() - MAX_GOLD_IN_TABLE
	if need > 0:
		for i in need:
			if is_instance_valid(_listBetGold[i]):
				_listBetGold[i].queue_free()
		_listBetGold = _listBetGold.slice(need)


func showBarGoldWin() -> void:
	var bar: Node2D = ui("_imgBarGold")
	bar.visible = true
	bar.z_index = Z_ORDER.GOLD_BET
	bar.scale = Vector2.ONE * 0.4
	if bar.has_meta(&"tw"):
		(bar.get_meta(&"tw") as Tween).kill()
	var t := bar.create_tween()
	bar.set_meta(&"tw", t)
	t.tween_property(bar, "scale", Vector2(1.2, 1.15), 0.5)


func hideBarGoldWin() -> void:
	var bar: Node2D = ui("_imgBarGold")
	if bar.has_meta(&"tw"):
		(bar.get_meta(&"tw") as Tween).kill()
	bar.visible = false


## the pot label counts up in 0.8 s (0.03 s steps)
func effectUpdateGoldBet(gold: float) -> void:
	var dGold := gold - _currGold
	var goldInEffect := _currGold
	_currGold = gold
	if _goldLabelTimer:
		_goldLabelTimer.queue_free()
		_goldLabelTimer = null
	if dGold > 0:
		var nRepeat := 0.8 / 0.03
		var step := dGold / nRepeat
		var timer := Timer.new()
		timer.wait_time = 0.8 / nRepeat
		add_child(timer)
		_goldLabelTimer = timer
		timer.timeout.connect(func():
			goldInEffect += step
			if goldInEffect >= _currGold:
				goldInEffect = _currGold
				timer.queue_free()
				if _goldLabelTimer == timer:
					_goldLabelTimer = null
			_setLabelGoldWin(goldInEffect))
		timer.start()
	else:
		_setLabelGoldWin(gold)


func _setLabelGoldWin(v: float) -> void:
	var l: Label = ui("_labelGoldWin")
	if v >= 1000000000:
		l.text = MeowUtils.formatNumber(v, 5, true)
	else:
		l.text = MeowUtils.numberToStringWithComma(ceilf(v))


## pot = bettors x 95 % of my bet (all of it when I am alone)
func calGoldWin(numPlayer: int = -1) -> float:
	var count := 0
	if numPlayer > 0:
		count = numPlayer
	else:
		if guiUser._goldBetting > 0:
			count = 1
		for p in _listGuiPlayer:
			if is_instance_valid(p) and p.visible and p._isBet:
				count += 1
	var gold := ceilf(count * 0.95 * guiUser._goldBetting)
	if count == 1 and guiUser._goldBetting > 0:
		gold = guiUser._goldBetting
	gold = ceilf(gold)
	effectUpdateGoldBet(gold)
	return gold


## joined while bets were on the table: 10 coins already there
func addFakeGoldOnTable() -> void:
	var L := _layer()
	var center := Vector2(L.size.x * 0.5 + randf_range(-30, 30), L.size.y * 0.42 + randf_range(-50, 50))
	for i in 10:
		var g := Sprite2D.new()
		g.texture = ResMgr.getTexture("common_gold.png")
		g.position = _lp(center + Vector2(randf_range(-60, 60), randf_range(-60, 60)))
		g.scale = Vector2.ONE * 0.5
		g.rotation_degrees = randf_range(0, 360)
		g.z_index = Z_ORDER.GOLD_BET
		L.add_child(g)
		_listBetGold.append(g)


# ──────────────────────── Update ────────────────────────

func updateUserData(info: Dictionary) -> void:
	if guiUser:
		guiUser.updateUserData(info)


func updateUserGold(gold: float) -> void:
	if guiUser:
		guiUser.updateUserGold(gold)


func updateListBetAmounts(l: Array) -> void:
	if guiUser:
		guiUser.updateListBetAmounts(l)


func updateBetButton(index: int) -> void:
	if guiUser:
		guiUser._onActiveButtonBet(index)


func _onActiveButtonBet(index: int) -> void:
	if guiUser:
		guiUser._onActiveButtonBet(index)


func updateListPlayers(listPlayers: Array) -> void:
	for i in listPlayers.size():
		if i >= _listGuiPlayer.size() or not is_instance_valid(_listGuiPlayer[i]):
			continue
		var gp: BingoPlayerUI = _listGuiPlayer[i]
		var d = listPlayers[i]
		if d.userId > 0:
			gp.visible = true
			gp.setPlayerId(d.userId)
			gp._setAvatar(d.getAvatar())
			gp.setCountry(d.getCountry())
			gp.setLabelLevel(d.level)
			gp.setReady(true)
			gp._setReadyStatus()
			if d.isBet:
				gp.setIsBet()
		else:
			gp.setReady(false)
			gp._setNoneStatus()


func getGUIPlayer(playerId: int) -> BingoPlayerUI:
	for p in _listGuiPlayer:
		if p and p._playerId == playerId:
			return p
	return null


# ──────────────────────── Result ────────────────────────

func eventCallback(eventID: int, index: int = 0) -> void:
	var cmdResult := BingoManager.getInstance().getCmdResult()
	var data := BingoData.getInstance()
	match eventID:
		RESULT_EVENT_ID.SHOW_USER_NUMBER:
			stopAllActions()
			_hideGuide(false)
			for g in _listBetGold:
				if is_instance_valid(g):
					g.modulate = Color8(200, 200, 200, int(g.modulate.a * 255))
			var t := _runAction()
			t.tween_interval(TOTAL_TIME_SHOW_NUMBER)
			t.tween_callback(eventCallback.bind(RESULT_EVENT_ID.GET_NUMBER, 0))
		RESULT_EVENT_ID.GET_NUMBER:
			stopAllActions()
			if not cmdResult or index >= cmdResult.result.size():
				return
			var number: int = cmdResult.result[index]
			if index >= 0:
				(ui("_labelRound") as Control).visible = true
			for n in _listNumber:
				if is_instance_valid(n):
					n.moveToNextPos()
			var nb := BingoNumber.create(number)
			_listNumber.append(nb)
			ui("_imgNumberBox").add_child(nb)
			nb.setListPos(_listNumberPos)
			nb.position = (ui("_pos1") as Control).position
			nb.appear()
			_guiMermaid.playActionCall(number)
			(ui("_labelRound") as Label).text = Localization.text("txt_round") + " " + str(index + 1)
			var t := _runAction()
			t.tween_interval(TIME_GET_NUMBER)
			t.tween_callback(eventCallback.bind(RESULT_EVENT_ID.DETECT_NUMBER, index))
		RESULT_EVENT_ID.DETECT_NUMBER:
			stopAllActions()
			var number: int = cmdResult.result[index]
			data.user.detectNumber(number)
			var t := _runAction()
			t.tween_interval(TIME_DETECT_NUMBER * 0.6)
			t.tween_callback(func():
				guiUser.showActionDetectNumber(number)
				for player in data.getListPlayer():
					var gp := getGUIPlayer(player.userId)
					if gp and player.userId > 0 and player.haveBet():
						player.detectNumber(number)
						gp.showActionDetectNumber(number))
			t.tween_interval(TIME_DETECT_NUMBER * 0.4)
			if index == cmdResult.result.size() - 1:
				t.tween_callback(onBingoAnimResult)
			else:
				t.tween_callback(eventCallback.bind(RESULT_EVENT_ID.GET_NUMBER, index + 1))
		RESULT_EVENT_ID.EFFECT_WIN_FINISH:
			stopAllActions()
			guiUser.onResultEffect()
			(ui("_btnBet") as Control).visible = false
			numPlayersWin = cmdResult.playersWin.size()
			if data.isMe(cmdResult.myWinId):
				numPlayersWin += 1
			var t := _runAction()
			t.tween_callback(doEffectHighLightNumber)
			t.tween_interval(1)
			t.tween_callback(doEffectShowWin)


func onBingoAnimResult() -> void:
	guiUser.hideCrown()
	for p in _listGuiPlayer:
		if p:
			p.hideCrown()
	resultEffect = true
	eventCallback(RESULT_EVENT_ID.EFFECT_WIN_FINISH)


func doEffectHighLightNumber() -> void:
	_highLightLayer.visible = true
	for n in _listNumber:
		if is_instance_valid(n):
			n.nodeNumber.modulate = Color.WHITE
			n.showParticle()
	for g in _listBetGold:
		if is_instance_valid(g):
			g.modulate = Color(1, 1, 1, g.modulate.a)


## the coins are shared between the winners (me first) and fly to them
func doEffectShowWin() -> void:
	for g in _listBetGold:
		if is_instance_valid(g):
			g.modulate.a = 1.0
	var index := 0
	var numPlayer := numPlayersWin if numPlayersWin else 1
	var cmdResult := BingoManager.getInstance().getCmdResult()
	var amount := floori(_listBetGold.size() / float(numPlayer))
	if BingoData.getInstance().isMe(cmdResult.myWinId):
		if guiUser:
			doEffectWin(0.1, guiUser.getPositionUserGoldIcon(), index, amount)
			_guiMermaid.playActionWin()
			guiUser.playEffectWin()
			index += amount
	else:
		_guiMermaid.playActionLose()
	for i in cmdResult.playersWin.size():
		var p := getGUIPlayer(cmdResult.playersWin[i].userId)
		if p:
			if i == cmdResult.playersWin.size() - 1:
				amount = _listBetGold.size() - index
			doEffectWin(0.1, p.getGoldPosition(), index, amount)
			p.playEffectWin()
			index += amount


func doEffectWin(timeWait: float, posToWorld: Vector2, index: int, amount: int) -> void:
	var moveTime := 0.35
	var step := (1.5 - moveTime) / maxf(_listBetGold.size(), 1)
	var dt := 0.0
	numGoldWinMove = _listBetGold.size()
	var to := GameUtils.toLocal(_layer(), posToWorld)
	for i in range(index, index + amount):
		if i < _listBetGold.size() and is_instance_valid(_listBetGold[i]):
			var g: Sprite2D = _listBetGold[i]
			var t := g.create_tween()
			t.tween_interval(timeWait + dt)
			t.tween_property(g, "position", to, moveTime)
			t.tween_callback(goldWinMoveFished)
			t.tween_property(g, "modulate:a", 0.0, 0.0)
			dt += step


func goldWinMoveFished() -> void:
	var cmdResult := BingoManager.getInstance().getCmdResult()
	numGoldWinMove = maxi(numGoldWinMove - 1, 0)
	if numGoldWin == null:
		numGoldWin = calGoldWin()
	var length := maxi(_listBetGold.size(), 1)
	var gold: float = numGoldWin * (numGoldWinMove / float(length))
	(ui("_labelGoldWin") as Label).text = MeowUtils.numberToStringWithComma(roundf(gold))
	if numGoldWinMove > 0:
		return
	_highLightLayer.visible = true
	if BingoData.getInstance().isMe(cmdResult.myWinId):
		if guiUser:
			guiUser.showCrown()
			guiUser.showEffectWin()
			guiUser.showWin(0.5, cmdResult.myGoldWin, cmdResult.myGold + cmdResult.myGoldWin)
	else:
		if guiUser:
			guiUser.updateExp()
		if guiUser._goldBetting > 0:
			guiUser.hideCrown()
			guiUser.showEffectLost()
			Sound.playSoundEffect(SoundEffects.latca_lose)
			Sound.playSoundEffect(SoundEffects.bingo_lose_sound)
	for r in cmdResult.playersResult:
		var p := getGUIPlayer(r.userId)
		if not p:
			continue
		if r.isWin:
			p.showCrown()
			p.showEffectWin()
		else:
			p.hideCrown()
			p.showEffectLost()
	BingoManager.getInstance()._updateListPlayers(BingoData.getInstance().getListPlayer())
	(ui("_imgBarGold") as Node2D).visible = false


## a copy of the last called dish flies to the ticket slot, wobbles, disappears
func doEffectNumberMoveToUser(user, num: int, s: float) -> void:
	if _listNumber.is_empty() or not is_instance_valid(_listNumber[-1]):
		return
	var number := BingoNumber.create(num)
	number.showOnlyDish()
	var L := _layer()
	number.z_index = Z_ORDER.USER + 1
	L.add_child(number)
	number.position = GameUtils.toLocal(L, GameUtils.getWorldPosition(_listNumber[-1]))
	var to := GameUtils.toLocal(L, user.getPositionUserBingoBoxIndex(num))
	var t := number.create_tween()
	t.tween_interval(0.1)
	t.tween_property(number, "position", to, 0.5)
	t.parallel().tween_property(number, "scale", Vector2.ONE * s, 0.5)
	for k in [-0.15, 0.15, -0.15, 0.15]:
		t.tween_property(number, "scale", Vector2.ONE * (s + k), 0.2)
	t.tween_callback(number.queue_free)


# ──────────────────────── Mermaid callouts ────────────────────────

func mermaidChatBet() -> void:
	var status = BingoManager.getInstance().getStatus()
	if _haveBetOnTable or status == STATUS.RESULT or status == STATUS.FINISHED:
		return
	var L := _layer()
	calloutBet = spawnCallOut(Localization.text("txt_mermaid_bet"), Vector2(L.size.x * 0.63, L.size.y * 0.89), GuiCallOut.TYPE_TOP_RIGHT)


func _remainText(n: int) -> String:
	return Localization.text("txt_time_restart_game", {"@ru_second_unit@": n}).replace("@num@", str(n))


## late joiner: "next game in N s" over the mermaid, counting down
func notifyTimeGameFinish(remainTime: int) -> void:
	if _mermaidNofify:
		return
	_mermaidNofify = true
	_remainTimeMermaidNotify = remainTime
	var L := _layer()
	var text := _remainText(remainTime)
	if is_instance_valid(calloutRemainTimeFinish):
		calloutRemainTimeFinish.visible = true
		calloutRemainTimeFinish.setString(text)
		return
	calloutRemainTimeFinish = GuiCallOut.create(text, GuiCallOut.TYPE_TOP_RIGHT, Color8(255, 230, 23))
	calloutRemainTimeFinish.name = "callout_remain_time_mermaid"
	calloutRemainTimeFinish.z_index = Z_ORDER.HUD * 2
	L.add_child(calloutRemainTimeFinish)
	calloutRemainTimeFinish.position = _lp(Vector2(L.size.x * 0.63, L.size.y * 0.87))
	if is_instance_valid(calloutBet):
		calloutBet.queue_free()
		calloutBet = null
	var c := calloutRemainTimeFinish
	c.modulate.a = 0
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 1.0, 1.0)
	t.tween_interval(remainTime)
	t.tween_property(c, "modulate:a", 0.0, 1.0)
	t.tween_callback(c.queue_free)
	if _remainTimer:
		_remainTimer.queue_free()
	_remainTimer = Timer.new()
	_remainTimer.wait_time = 1
	add_child(_remainTimer)
	_remainTimer.timeout.connect(updateTimeRemainMermaid)
	_remainTimer.start()
	# (the JS resets the flag after remainTime / 1000 s)
	get_tree().create_timer(remainTime / 1000.0).timeout.connect(func():
		if is_instance_valid(self):
			_mermaidNofify = false)


func updateTimeRemainMermaid() -> void:
	_remainTimeMermaidNotify -= 1
	if _remainTimeMermaidNotify < 0:
		return
	if is_instance_valid(calloutRemainTimeFinish):
		calloutRemainTimeFinish.setString(_remainText(_remainTimeMermaidNotify))


# ──────────────────────── Join / resume during a result ────────────────────────

func doActionUserJoinWhenResulting(cmd) -> void:
	var time: float = cmd.time
	var totalTimeGetNumber: float = (cmd.nResult - 1) * TIME_EACH_NUMBER
	if _guide:
		_hideGuide(false)
	var remainTime: float = (TOTAL_TIME_SHOW_NUMBER + TIME_SHOW_WIN + cmd.nResult * TIME_EACH_NUMBER) - time
	if not _haveBetOnTable and remainTime > 0:
		notifyTimeGameFinish(ceili(remainTime))
	if time > 0 and time <= TOTAL_TIME_SHOW_NUMBER:
		BingoManager.getInstance().setTokenForPlayers(cmd.playersResult)
		showImageWhenJoinResultingStatus(cmd)
		fastShowNumberBingoUser()
		var t := _runAction()
		t.tween_interval(TOTAL_TIME_SHOW_NUMBER - time)
		t.tween_callback(eventCallback.bind(RESULT_EVENT_ID.GET_NUMBER, 0))
	elif time > TOTAL_TIME_SHOW_NUMBER and time <= TOTAL_TIME_SHOW_NUMBER + totalTimeGetNumber:
		BingoManager.getInstance().setTokenForPlayers(cmd.playersResult)
		showImageWhenJoinResultingStatus(cmd)
		fastShowNumberBingoUser()
		var indexNumber := ceili((time - TOTAL_TIME_SHOW_NUMBER) / TIME_EACH_NUMBER)
		var timeDelay := indexNumber * TIME_EACH_NUMBER - (time - TOTAL_TIME_SHOW_NUMBER)
		fastDetectNumberBingo(indexNumber - 1)
		fastGetNumberBingo(indexNumber - 1)
		var t := _runAction()
		t.tween_interval(timeDelay)
		t.tween_callback(eventCallback.bind(RESULT_EVENT_ID.GET_NUMBER, indexNumber))
	else:
		_clearGoldBetting()
		(ui("_btnBet") as Control).visible = false
		for p in _listGuiPlayer:
			if p and p._playerId > 0:
				p.setReady(true)
				p._setReadyStatus()
				p.playEffectHasNotTicket()
		(ui("_imgWaiting") as Control).visible = true


## a viewer who entered near the end of the bet phase may miss the TOKEN of earlier bettors: show tickets from the result
func showMissingPlayerTickets(playersResult: Array) -> void:
	for r in playersResult:
		var tokens: Array = r.ticket.getValue() if r.ticket else []
		var gui := getGUIPlayer(r.userId)
		if not gui or tokens.size() <= 0 or gui._isShowedNumber:
			continue
		gui.setIsBet()
		gui._initListIndex(tokens.size())
		gui.fastShowAllNumber(tokens)


func showImageWhenJoinResultingStatus(cmd) -> void:
	addFakeGoldOnTable()
	for r in cmd.playersResult:
		var p := getGUIPlayer(r.userId)
		if p:
			p.setIsBet()


func fastShowNumberBingoUser() -> void:
	var list := BingoData.getInstance().getListPlayer()
	for index in 3:
		for d in list:
			if d.haveBet():
				var numbers: Array = d.getTicket().getValue()
				var p := getGUIPlayer(d.userId)
				if p and p._isShowedNumber == false and index < numbers.size():
					p.fastShowNumberBingo(numbers[index], index)
					p._isShowedNumber = true


## the last (up to 5) called numbers on the plates at once
func fastGetNumberBingo(last: int) -> void:
	var cmd := BingoManager.getInstance().getCmdResult()
	var start := maxi(last - 4, 0)
	for i in range(start, last + 1):
		for n in _listNumber:
			if is_instance_valid(n):
				n.moveToNextPos()
		var nb := BingoNumber.create(cmd.result[i])
		nb.setListPos(_listNumberPos)
		_listNumber.append(nb)
		ui("_imgNumberBox").add_child(nb)
		nb.position = (ui("_pos1") as Control).position
		nb.appear()


func fastDetectNumberBingo(last: int) -> void:
	var cmd := BingoManager.getInstance().getCmdResult()
	var data := BingoData.getInstance()
	for i in range(0, last + 1):
		var number: int = cmd.result[i]
		data.user.detectNumber(number)
		guiUser.showActionDetectNumber(number)
		for d in data.getListPlayer():
			var gp := getGUIPlayer(d.userId)
			if d.userId > 0 and d.haveBet() and gp:
				d.detectNumber(number)
				gp.fastDetectNumberBingo(number)


# ──────────────────────── App paused / resumed ────────────────────────

func onGamePaused() -> void:
	if ScreenMgr.getCurScreenId() != ScreenMgr.SCREEN_ID.BINGO or _isPaused:
		return
	_isResumed = false
	_isPaused = true
	_pausedTimeReal = Time.get_unix_time_from_system() * 1000.0
	# startTime is server time: subtract server now, not the device clock (a skewed clock made resume think the round was over)
	_pausedTimeBingo = BingoUtils.getServerNowSec() - BingoManager.getInstance().getStartTime()
	_statusOnPaused = BingoManager.getInstance().getStatus()
	if is_instance_valid(calloutRemainTimeFinish):
		calloutRemainTimeFinish.queue_free()
		calloutRemainTimeFinish = null
		if _remainTimer:
			_remainTimer.queue_free()
			_remainTimer = null


func onGameResumed() -> void:
	if ScreenMgr.getCurScreenId() != ScreenMgr.SCREEN_ID.BINGO or _isResumed:
		return
	_isResumed = true
	_isPaused = false
	var manager := BingoManager.getInstance()
	var amountTimePaused := (Time.get_unix_time_from_system() * 1000.0 - _pausedTimeReal) / 1000.0
	var realTimeInRoom := amountTimePaused + _pausedTimeBingo
	var betTime := manager.getBetTime()
	if _statusOnPaused == STATUS.READY:
		manager.setFlagInterruptInWaitingStatus(true)
		get_tree().create_timer(0.3).timeout.connect(manager.setFlagInterruptInWaitingStatus.bind(false))
		return
	if realTimeInRoom > 0 and realTimeInRoom < betTime:
		manager.updateFlagCanBet(true)
		manager.updateRemainingBetTime(betTime - realTimeInRoom)
		manager.setTimeCacheAfterResumed(-1)
	elif realTimeInRoom >= betTime:
		var timeAction := realTimeInRoom - betTime
		manager.setTimeCacheAfterResumed(timeAction)
		manager.onResumed(timeAction)


func useX2ExpItem(r: int, userId: int, expireTime: float) -> void:
	if userId == UserData.currentUserId:
		guiUser.useX2ExpItem(r, expireTime)


func deactivateX2ExpItem(userId: int) -> void:
	if userId == UserData.currentUserId:
		guiUser._levelBar.enableEffectUseItemX2Exp(false)

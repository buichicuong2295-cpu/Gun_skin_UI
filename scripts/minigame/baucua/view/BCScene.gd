## BCScene — ported from src/game/mini-game/menu/baucua/ui/BCScene.js (BCLayer, layout Res.BCuaScene)
## Screen of Bầu Cua / "Máy Gắp Thú" (ScreenMgr SCREEN_ID.BAUCUA): claw machine, bet table, timer, my panel, the
## 8 other players, result effect, chat, tutorial callouts, quit confirm. BCModule drives it (BCScene.instance).
## Children of imageBgr are placed with Cocos points of imageBgr (y up, origin bottom-left = the screen).
## Offers: the MG02 gold / gem offers' icons bottom right (OfferIconContainer, kept in sync with OFFER_INFO).
## TODO(GĐ4): share image (btnCamera, share hint), notification layer
## TODO(GĐ2): UnlockFeatureData.saveCurrentLevel hook in the lobby
class_name BCScene
extends BaseNode

const BC_MODE := BCUtils.BC_MODE
const Z_HUD := 100
const Z_WAITING_LAYER := 99
const Z_TUTORIAL := 98
const Z_BACKGROUND := 0
const Z_GUI_DEALER := 1
const Z_GUI_TIMER := 2
const Z_GUI_BET_TABLE := 3
const Z_GUI_USER := 4
const Z_GUI_PLAYER := 5
const Z_HIGHLIGHT := 6
const Z_RESULT_LAYER := 7
const RATING_MARGIN := Vector2(12, 8)
const Z_POPUP_OFFER := 200  # the offer popup over every z of the content (HUD, interact menu), under the reward layers
const BLACK_LAYER_COLOR := Color(0, 0, 0, 100.0 / 255)
const DELTA_Y_PLAYER_POS := 3.0
const PLAYERS_POS := [
	Vector2(14.57, 25.53 + DELTA_Y_PLAYER_POS), Vector2(85.75, 25.53 + DELTA_Y_PLAYER_POS),
	Vector2(9.48, 39.59 + DELTA_Y_PLAYER_POS), Vector2(89.51, 39.59 + DELTA_Y_PLAYER_POS),
	Vector2(9.48, 53.48 + DELTA_Y_PLAYER_POS), Vector2(89.51, 53.48 + DELTA_Y_PLAYER_POS),
	Vector2(14.57, 67.60 + DELTA_Y_PLAYER_POS), Vector2(85.75, 67.60 + DELTA_Y_PLAYER_POS),
]

static var instance: BCScene = null

var guiBCDealer: GuiGachanimalMachine = null
var guiBCTimer: GuiBCTimer = null
var guiBCUser: GuiBCUser = null
var guiBCBetTable: GuiBCBetTable = null
var listGuiBCPlayers: Array = []
var guiBCResultEffect: GuiBCResultEffect = null
var guiBCChat: GuiBCChat = null
var chatBox: MiniGameChatBox = null
var waitingLayer: Sprite2D = null
var dealer: Sprite2D = null
var highLightLayer: ColorRect = null
var tutorialLayer: Control = null
var tutoriaBlacklLayer: ColorRect = null
var btnExit: TextureButton = null
var imgRating: TextureRect = null
var _pausedAt := 0
var _laidOut := false
var _bgLights: Array = []  # [spine, Cocos y from the top before the scale] (addIdleAnimation)


func _init() -> void:
	super()
	syncAllChild(Res.BCuaScene)
	(ui("labelHint") as Label).text = Localization.text("txt_bc_hint")
	_initState()
	_addGuiBCDealer()
	_addGuiBCTimer()
	_addGuiBCUser()
	_addBetTable()
	_addPlayers()
	_addGuiBCResultEffect()
	_addWaitingLayer()
	_addGuiBCChat()
	_addTutorial()
	_addHighLightLayer()
	_addChatBox()
	_addBtnExit()
	_addRating()
	_addIdleAnimation()
	resetZOrders()
	updateUserData(LobbyModule.getInstance().getMyUserInfo())
	_initOffer()


func _bgr() -> Control:
	return ui("imageBgr")


## Cocos point in imageBgr -> Godot local
func _bp(p: Vector2) -> Vector2:
	return Vector2(p.x, _bgr().size.y - p.y)


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null
	OfferNetworkManager.getInstance().removeDelegate(self)
	Sound.stopMusic()


## onEnterTransitionDidFinish: positions that need the real layout, daily reward, music
func _ready() -> void:
	_layout()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_layout()
	PegasusBroadcast.broadcast()
	if guiBCBetTable:
		guiBCBetTable.addHighLightLayer()
	if guiBCResultEffect:
		guiBCResultEffect.setListCardsPositions(guiBCBetTable.getListBetBtnPositions())
	if BCModule.getInstance().getData().getGemDailyReward() > 0:
		showPopupBCDailyReward()
	ShopModule.getInstance().resetFlags()
	var eq = BCModule.getInstance().getListEquipment()
	if eq:
		updateEquipment(eq)
	OfferData.getInstance().setCurrType(_getOfferType())
	UnlockFeatureData.getInstance().saveCurrentLevel()
	Sound.playMusic(SoundEffects.soundMusic_gachanimal, true)


func _layout() -> void:
	_layoutWinSize()
	var bgr := _bgr()
	var w := bgr.size.x
	var h := bgr.size.y
	_placeAtWorld(guiBCDealer, GameUtils.getWorldPosition(ui("nodeMachine")))
	_placeAtWorld(guiBCBetTable, GameUtils.getWorldPosition(ui("nodeTable")))
	guiBCTimer.position = _bp(Vector2(w * 0.5, h * 0.625))
	guiBCUser.position = _bp(Vector2(w * 0.5, h * 0.15))
	guiBCChat.position = _bp(Vector2(w * 0.5, h * 0.2641))
	for i in listGuiBCPlayers.size():
		listGuiBCPlayers[i].position = _bp(Vector2(PLAYERS_POS[i].x * w * 0.01, PLAYERS_POS[i].y * h * 0.01))
	guiBCResultEffect.position = _bp(Vector2(w * 0.5, h * 0.8))
	if waitingLayer and waitingLayer.texture:
		var ts := waitingLayer.texture.get_size()
		waitingLayer.scale = Vector2(w / ts.x, h / ts.y)
		waitingLayer.position = Vector2(w * 0.5, h - ts.y * waitingLayer.scale.y * 0.5)  # anchor (0.5, 0) at (w / 2, 0)
	highLightLayer.size = bgr.size
	tutoriaBlacklLayer.size = bgr.size
	_layoutOffer()
	if not _laidOut:
		_laidOut = true
		_addTutorialCallouts()


func _placeAtWorld(n: Control, world: Vector2) -> void:
	n.position = GameUtils.toLocal(_bgr(), world)


func _initState() -> void:
	var full: Control = ui("imageFullBgr")
	if full is TextureRect:
		(full as TextureRect).texture = load(Res.background_bc)
		(full as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	setBtnCameraVisible(false)  # TODO(GĐ4): facebook account + ShareImageModule.canShareNormal + gc.SHARE_IN_MINIGAMES


func _addGuiBCDealer() -> void:
	guiBCDealer = GuiGachanimalMachine.new()
	_bgr().add_child(guiBCDealer)


func _addGuiBCTimer() -> void:
	guiBCTimer = GuiBCTimer.new()
	_bgr().add_child(guiBCTimer)
	guiBCTimer.visible = false


func _addGuiBCUser() -> void:
	guiBCUser = GuiBCUser.new()
	_bgr().add_child(guiBCUser)


func _addBetTable() -> void:
	guiBCBetTable = GuiBCBetTable.new()
	guiBCBetTable.z_index = Z_HIGHLIGHT
	_bgr().add_child(guiBCBetTable)


func _addPlayers() -> void:
	listGuiBCPlayers = []
	for i in BCModule.N_PLAYERS:
		var p := GuiBCPlayer.new()
		p.z_index = Z_GUI_PLAYER
		p.visible = false
		_bgr().add_child(p)
		listGuiBCPlayers.append(p)


func _addGuiBCResultEffect() -> void:
	guiBCResultEffect = GuiBCResultEffect.new()
	_bgr().add_child(guiBCResultEffect)


func _addHighLightLayer() -> void:
	highLightLayer = ColorRect.new()
	highLightLayer.color = BLACK_LAYER_COLOR
	highLightLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	highLightLayer.visible = false
	_bgr().add_child(highLightLayer)


## dark background_bc_black over the table + the "lắc" dealer of the old waiting screen (hidden)
func _addWaitingLayer() -> void:
	waitingLayer = Sprite2D.new()
	waitingLayer.texture = load(Res.background_bc_black)
	waitingLayer.visible = false
	_bgr().add_child(waitingLayer)
	dealer = Sprite2D.new()
	dealer.texture = ResMgr.getFrame("ca_noc_lak_00.png")
	dealer.visible = false
	add_child(dealer)


func _addGuiBCChat() -> void:
	guiBCChat = GuiBCChat.new()
	_bgr().add_child(guiBCChat)
	guiBCChat.setChatPanelVisible(false)


func _addTutorial() -> void:
	tutoriaBlacklLayer = ColorRect.new()
	tutoriaBlacklLayer.color = Color(0, 0, 0, 150.0 / 255)
	tutoriaBlacklLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutoriaBlacklLayer.z_index = Z_TUTORIAL - 1
	tutoriaBlacklLayer.visible = false
	_bgr().add_child(tutoriaBlacklLayer)
	tutorialLayer = Control.new()
	tutorialLayer.name = "tutorialLayer"
	tutorialLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorialLayer.z_index = Z_TUTORIAL + 1
	tutorialLayer.visible = false
	_bgr().add_child(tutorialLayer)


## the 4 callouts need the laid-out positions of the timer / table / my bet + reset buttons
func _addTutorialCallouts() -> void:
	addCallOutTutorial(Localization.text("txt_bc_tutorial_1"), guiBCTimer.getTutorialPosition(), GuiCallOut.TYPE_TOP_LEFT)
	addCallOutTutorial(Localization.text("txt_bc_tutorial_2"), guiBCBetTable.getTutorialPosition(), GuiCallOut.TYPE_BOT_RIGHT)
	addCallOutTutorial(Localization.text("txt_bc_tutorial_3"), guiBCUser.getTutorialBetButtonPosition(), GuiCallOut.TYPE_TOP_LEFT)
	var itemName := Localization.text("txt_item_gem" if DataBCModule.getInstance().getMode() == BC_MODE.GEM else "txt_gold")
	addCallOutTutorial(Localization.text("txt_bc_tutorial_4").replace("@item@", itemName),
		guiBCUser.getTutorialResetButtonPosition(), GuiCallOut.TYPE_TOP_RIGHT)


func addCallOutTutorial(content: String, worldPos: Vector2, type: int) -> void:
	var c := GuiCallOut.create(content, type)
	c.z_index = Z_HUD
	tutorialLayer.add_child(c)
	c.position = GameUtils.toLocal(tutorialLayer, worldPos)


func _addChatBox() -> void:
	chatBox = MiniGameChatBox.new()
	chatBox.z_index = Z_HUD  # JS: a scene child over imageBgr, so over the machine (Z_GUI_DEALER inside imageBgr)
	add_child(chatBox)
	chatBox.setBoxSize(Vector2(155, 120))
	chatBox.position = Vector2(10, 150)  # centre (10 + w / 2, H - 150 - h / 2)


## btn_exit_red, scale 0.8, at (winW * 0.07, btnH / 2 + 5)
func _addBtnExit() -> void:
	btnExit = TextureButton.new()
	btnExit.name = "btnExit"
	btnExit.texture_normal = ResMgr.getTexture("btn_exit_red.png")
	if btnExit.texture_normal:
		btnExit.size = btnExit.texture_normal.get_size()
	btnExit.pivot_offset = btnExit.size * 0.5
	btnExit.scale = Vector2.ONE * 0.8
	add_child(btnExit)
	btnExit.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var c := Vector2(BaseNode.DESIGN_SIZE.x * 0.07, btnExit.size.y * 0.5 + 5)
	btnExit.offset_left = c.x - btnExit.pivot_offset.x
	btnExit.offset_right = btnExit.offset_left + btnExit.size.x
	btnExit.offset_bottom = -(c.y - btnExit.pivot_offset.y)
	btnExit.offset_top = btnExit.offset_bottom - btnExit.size.y
	btnExit.button_down.connect(func():
		Sound.playSoundEffect(SoundEffects.button_click)
		btnExit.scale = Vector2.ONE * 0.8 * 0.9)
	btnExit.button_up.connect(func(): btnExit.scale = Vector2.ONE * 0.8)
	btnExit.pressed.connect(onBtnQuitClicked)


## the age rating badge (0+), bottom right (anchor (1, 0) at (winW - RATING_MARGIN.x, RATING_MARGIN.y)); "rating.png"
## is also a login.plist frame: the loose file in particular/ is loaded
func _addRating() -> void:
	imgRating = TextureRect.new()
	imgRating.name = "imgRating"
	imgRating.texture = ResMgr.getTexture(Res.rating_png)
	imgRating.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sz := imgRating.texture.get_size() if imgRating.texture else Vector2.ZERO
	add_child(imgRating)
	imgRating.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	imgRating.offset_right = -RATING_MARGIN.x
	imgRating.offset_left = imgRating.offset_right - sz.x
	imgRating.offset_bottom = -RATING_MARGIN.y
	imgRating.offset_top = imgRating.offset_bottom - sz.y
	imgRating.z_index = Z_HUD


func _addIdleAnimation() -> void:
	var machine: Control = ui("imageMachine")
	var led := SpineUtils.createFromAtlas(Res.spine_minigames_gachanimal_machine)
	if led:
		led.position = Vector2(machine.size.x * 0.5 + 2, machine.size.y - (machine.size.y * 0.6 - 1))
		led.get_animation_state().set_animation("machine_led", true, 0)
		machine.add_child(led)
	machine.z_index = 1
	var full: Control = ui("imageFullBgr")
	for pair in [[500, "light"], [350, "light_bulb"]]:
		var sp := SpineUtils.createFromAtlas(Res.spine_minigames_gachanimal_light)
		if sp:
			sp.get_animation_state().set_animation(pair[1], true, 0)
			full.add_child(sp)
			_bgLights.append([sp, float(pair[0])])
	_layoutWinSize()


## the parts placed from cc.winSize (known once in the tree): the background lights (scale winSize.width / 640 at
## (imageFullBgr.width / 2, winSize.height - y * scale)) and the exit button (winSize.width * 0.07)
func _layoutWinSize() -> void:
	var win := GameUtils.getWinSize(self)
	var s := win.x / 640.0
	var full: Control = ui("imageFullBgr")
	for l in _bgLights:
		l[0].scale = Vector2.ONE * s
		l[0].position = Vector2(full.size.x * 0.5, full.size.y - (win.y - l[1] * s))
	if btnExit:
		btnExit.offset_left = win.x * 0.07 - btnExit.pivot_offset.x
		btnExit.offset_right = btnExit.offset_left + btnExit.size.x


# ──────────────────────── Offers (BCScene._initOffer / _syncOfferData) ────────────────────────

var _offerIconContainer: OfferIconContainer = null


## _initOffer: the container (scale 0.8) anchored (0.5, 0) 10 above the bottom, 15 from the right edge; the offer
## popup (OfferIcon: setOfferLayerParent(this)) drawn and touched above the whole scene (Z_POPUP_OFFER)
func _initOffer() -> void:
	_offerIconContainer = OfferIconContainer.new()
	_offerIconContainer.scale = Vector2.ONE * 0.8
	_offerIconContainer.z_index = Z_HUD
	add_child(_offerIconContainer)
	OfferManager.keepOfferLayersAbove(self, Z_POPUP_OFFER)
	_syncOfferData()
	OfferNetworkManager.getInstance().addDelegate(self)


func _getOfferType() -> int:
	return OfferConstant.TYPE.MG02_GOLD if DataBCModule.getInstance().getMode() == BC_MODE.GOLD else OfferConstant.TYPE.MG02_GEM


func _syncOfferData() -> void:
	if _offerIconContainer == null:
		return
	_offerIconContainer.setIcons(OfferManager.getInstance().createIcons([_getOfferType()], false, 1.0, self))
	_layoutOffer()


## x = width - the container's half width * scale - 15 (centre), its bottom 10 above the screen's (Cocos y up);
## (port, asked for) above the age rating badge (imgRating, bottom right) when shown, not over it
func _layoutOffer() -> void:
	if _offerIconContainer == null:
		return
	_offerIconContainer.layoutBottomRight(GameUtils.getWinSize(self), 15, 10, imgRating)


func onOfferInfoResponse(r) -> void:
	if r and r.type == _getOfferType():
		_syncOfferData()


func resetZOrders() -> void:
	guiBCDealer.z_index = Z_GUI_DEALER
	guiBCTimer.z_index = Z_GUI_TIMER
	guiBCUser.z_index = Z_GUI_USER
	resetZOderPlayers()
	guiBCBetTable.z_index = Z_HIGHLIGHT
	guiBCResultEffect.z_index = Z_RESULT_LAYER
	for n in ["btnHelp", "btnChat", "btnCamera"]:
		(ui(n) as Control).z_index = Z_HUD
	guiBCChat.z_index = Z_HUD
	waitingLayer.z_index = Z_WAITING_LAYER


# ──────────────────────── Input ────────────────────────

## the scene-wide touch listener (no swallow): a tap no widget takes closes tutorial / interact menu / chat
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		onBtnQuitClicked()
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		hideTutorial()
		hideInteractMenu()
		hideChat()


func onTouchEndEvent(sender: Control) -> void:
	hideInteractMenu()
	BCModule.getInstance().getData().resetIdelTime()
	if sender == ui("btnHelp"):
		onBtnHelpClicked()
	elif sender == ui("btnChat"):
		guiBCChat.setChatPanelVisible(not guiBCChat.isChatPanelVisible())
	elif sender == ui("btnCamera"):
		setBtnCameraVisible(false)  # TODO(GĐ4): ShareImageModule.shareNormal


func onBtnQuitClicked() -> void:
	if tutorialLayer.visible:
		hideTutorial()
	else:
		showPopupQuit()


func onBtnHelpClicked() -> void:
	if tutorialLayer.visible:
		hideTutorial()
	else:
		showTutorial()


func showPopupQuit() -> void:
	if has_node("popup_quit"):
		return
	var popup := PopupManager.showPopupConfirm("popup_quit", Localization.text("notice_confirm_leave_zone"), "emo_6.png",
		func():
			if not BCModule.getInstance().checkBeingCallToFreemodeRoom(true):
				BCModule.getInstance().leaveRoom(ScreenMgr.SCREEN_ID.LOBBY)
				BCModule.getInstance().sendMG2LeaveRequest())
	if popup and popup.has_method(&"setFontSize"):
		popup.setFontSize(30)


func showPopupBCDailyReward() -> void:
	var parent := PopupManager.getParentForPopup()
	if not is_instance_valid(parent) or parent.has_node("popup_bc_daily_reward"):
		return
	var popup := PopupInformWithEmo.new()
	popup.name = "popup_bc_daily_reward"
	popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	popup.setEmo("emo_2.png")
	popup.setMessage(Localization.text("txt_bc_daily_reward"))
	popup.setOkFunc(func():
		var data := BCModule.getInstance().getData()
		var reward := data.getGemDailyReward()
		if reward > 0:
			BCModule.getInstance().updateUserNumDiamonds(data.getUserDiamonds() + reward)
			data.setGemDailyReward(0))
	popup.runActionAppear()


# ──────────────────────── Getters ────────────────────────

func getPlayer(id: int) -> GuiBCPlayer:
	for p in listGuiBCPlayers:
		if p and p.playerId == id:
			return p
	return null


func getPositionUserDiamondIcon() -> Vector2:
	return guiBCUser.getPositionUserDiamondIcon() if guiBCUser else Vector2.ZERO


func getInteractMenu() -> GuiBCInteract:
	return _bgr().get_node_or_null("interact_menu_layer") as GuiBCInteract


# ──────────────────────── Setters ────────────────────────

func updateUserData(info: Dictionary) -> void:
	if guiBCUser:
		guiBCUser.updateUserData(info)


func activeBetButton(index: int) -> void:
	if guiBCUser:
		guiBCUser.activeBetButton(index)


func updateUserNumDiamonds(n: float) -> void:
	if guiBCUser:
		guiBCUser.updateUserNumDiamonds(n)


func updateListBetAmounts(l: Array) -> void:
	if guiBCUser:
		guiBCUser.updateListBetAmounts(l)


func updateListPlayers(listPlayers: Array) -> void:
	for i in listPlayers.size():
		if i >= listGuiBCPlayers.size() or not listPlayers[i] or not is_instance_valid(listGuiBCPlayers[i]):
			continue
		var g: GuiBCPlayer = listGuiBCPlayers[i]
		var p: DataBCPlayer = listPlayers[i]
		if p.userId > 0:
			g.visible = true
			g.updateNumDiamonds(p.nDiamonds)
			g.updatePlayerId(p.userId)
			g.setAvatar(p.getAvatar())
			g.setCountry(p.getCountry())
		else:
			g.visible = false
			g.reset()


func updateRemainingBetTime(time: float) -> void:
	if guiBCTimer and time > 0:
		guiBCTimer.updateRemainingBetTime(time)


func updateFlagCanBet(canBet: bool) -> void:
	if guiBCBetTable:
		guiBCBetTable.updateFlagCanBet(canBet)


func updatePlayerDiamonds(id: int, n: float) -> void:
	var p := getPlayer(id)
	if p:
		p.updateNumDiamonds(n)


func showNumWinGems(user: DataBCPlayer, listPlayers: Array, mostWinId: int, callbackOnDone: Callable) -> void:
	var gems := user.nDiamonds - user.getDiamondsBeforeWin()
	if not user.doesntBet():
		guiBCUser.showNumWinGems(gems, mostWinId == user.userId, callbackOnDone)
	for lp in listPlayers:
		if lp.userId > 0:
			var p := getPlayer(lp.userId)
			if p and not lp.doesntBet():
				p.showNumWinGems(lp.nDiamonds - lp.getDiamondsBeforeWin(), mostWinId == lp.userId)


# ──────────────────────── Actions ────────────────────────

## old waiting screen: dark layer + the dealer shaking (lak_00 / 01), flipped every round
func doActionWaiting() -> void:
	waitingLayer.visible = true
	dealer.visible = true
	dealer.position = size * 0.5
	dealer.flip_h = randf() < 0.5
	FrameAnim.play(dealer, ["ca_noc_lak_00.png", "ca_noc_lak_01.png", "ca_noc_lak_00.png"],
		GuiGachanimalMachine.SHAKE_TIME / GuiGachanimalMachine.SHAKE_FRAMES, 0)


## gift icon flying between two avatars (world positions)
func doActionDiamondFly(fromWorld: Vector2, toWorld: Vector2) -> void:
	var mode := DataBCModule.getInstance().getMode()
	var icon := Sprite2D.new()
	var base := ResMgr.getFrame("common_small_diamond.png")
	icon.texture = ResMgr.getFrame(BCUtils.getIconNameInteractByMode(mode))
	if base and icon.texture:
		var k := maxf(base.get_size().x / icon.texture.get_size().x, base.get_size().y / icon.texture.get_size().y)
		icon.scale = Vector2.ONE * k
	icon.z_index = Z_HUD
	_bgr().add_child(icon)
	icon.position = GameUtils.toLocal(_bgr(), fromWorld)
	var t := icon.create_tween()
	t.tween_property(icon, "position", Vector2(10, -30), 8.0 / 30).as_relative()
	t.tween_property(icon, "rotation_degrees", 0.0, 8.0 / 30)
	t.parallel().tween_property(icon, "position", GameUtils.toLocal(_bgr(), toWorld), 9.0 / 30)
	t.parallel().tween_property(icon, "scale", Vector2.ONE, 8.0 / 30)
	t.tween_property(icon, "modulate:a", 0.0, 0.01)
	t.tween_callback(icon.queue_free)


func doActionUserSendGift(toId: int) -> void:
	var p := getPlayer(toId)
	if p:
		doActionDiamondFly(guiBCUser.getDiamondPosition(), p.getDiamondPosition())


func doActionUserTakeGift(fromId: int) -> void:
	var p := getPlayer(fromId)
	if p:
		doActionDiamondFly(p.getDiamondPosition(), guiBCUser.getDiamondPosition())


func doActionPlayerSendGift(fromId: int, toId: int) -> void:
	var a := getPlayer(fromId)
	var b := getPlayer(toId)
	if a and b:
		doActionDiamondFly(a.getDiamondPosition(), b.getDiamondPosition())


func _canoc(f0: String, f1: String) -> void:
	var s := Sprite2D.new()
	s.texture = ResMgr.getFrame(f0)
	s.z_index = Z_HUD
	_bgr().add_child(s)
	s.position = _bp(Vector2(_bgr().size.x * 0.5, _bgr().size.y * 0.8))
	FrameAnim.play(s, [f0, f1, f0, f1], 0.25, 1, s.queue_free)


func doAcitonCanocLose() -> void:
	_canoc("trang_tay_00.png", "trang_tay_01.png")


func doAcitonCanocWin() -> void:
	_canoc("leu_leu_00.png", "leu_leu_01.png")


func doActionShake(_nTimes: int = 1) -> void:
	guiBCDealer.idle()


func doActionDatDe() -> void:
	if guiBCBetTable:
		guiBCBetTable.doActionDatDe()


func doActionKhuiNha() -> void:
	if guiBCBetTable:
		guiBCBetTable.doActionKhuiNha()


func doActionBetButtonsNhun() -> void:
	if guiBCBetTable:
		guiBCBetTable.doActionBetButtonsNhun()


func doActionShowTimer() -> void:
	if guiBCTimer and guiBCTimer.remainingBetTime > 0:
		guiBCTimer.doActionAppear()


func doActionOpenBox(_listResults: Array) -> void:
	if guiBCDealer:
		guiBCDealer.doActionOpenBox()


func doActionCloseBox(_listResults = null) -> void:
	var t := create_tween()
	t.tween_interval(2.0)
	t.tween_callback(func():
		if guiBCDealer:
			guiBCDealer.doActionCloseBox())


func doActionShowResults(listResults: Array, resultType: int, listIdPlayersWin: Array) -> void:
	var t := create_tween()
	t.tween_interval(18.0 / 30 + 1.3)
	t.tween_callback(func():
		if not guiBCResultEffect or not guiBCBetTable:
			return
		showHighlightResults(listResults, listIdPlayersWin)
		guiBCResultEffect.doActionShowResult(listResults, resultType))


func doActionBetButtonsTakeResults(result: int, resultType: int, isLastCard: bool) -> void:
	if guiBCBetTable:
		guiBCBetTable.doActionBetButtonsTakeResults(result, resultType, isLastCard)


func doActionUserBet(choose: int, amount: float, totalBetAmount: float) -> void:
	if guiBCBetTable:
		guiBCBetTable.doActionUserBet(getPositionUserDiamondIcon(), choose, amount, totalBetAmount)


func doActionPlayerBet(playerId: int, choose: int, amount: float, totalBetAmount: float) -> void:
	var p := getPlayer(playerId)
	if guiBCBetTable and p:
		guiBCBetTable.doActionPlayerBet(playerId, p.getSpawnDiamondPosition(), choose, amount, totalBetAmount)


func doActionClearLoseDiamonds(listResults: Array, listUserBets: Array) -> void:
	guiBCBetTable.doActionClearLoseDiamonds(listResults, listUserBets)


func doActionUpdateDiamondsOnBetTable(listResults: Array, listUserBets: Array) -> void:
	guiBCBetTable.doActionUpdateDiamonds(listResults, listUserBets)


func doActionUserTakeWinDiamonds(prev: float, next: float) -> void:
	if guiBCUser:
		guiBCUser.doActionUserTakeWinDiamonds(prev, next, 0.5)


func doActionPlayersTakeWinDiamonds() -> void:
	if guiBCBetTable:
		guiBCBetTable.doActionPlayersTakeWinDiamonds(0.5)


func updateUserExp() -> void:
	if guiBCUser:
		guiBCUser.updateExp()


# ──────────────────────── Show / hide ────────────────────────

func showTutorial() -> void:
	tutorialLayer.visible = true
	tutoriaBlacklLayer.visible = true
	for g in [guiBCDealer, guiBCTimer, guiBCBetTable, guiBCUser]:
		g.z_index = Z_TUTORIAL


func hideTutorial() -> void:
	tutorialLayer.visible = false
	tutoriaBlacklLayer.visible = false
	guiBCDealer.z_index = Z_GUI_DEALER
	guiBCTimer.z_index = Z_GUI_TIMER
	guiBCBetTable.z_index = Z_HIGHLIGHT
	guiBCUser.z_index = Z_GUI_USER


## the dark layer blows up (x2.5) and fades
func hideWaitingLayer() -> void:
	if not waitingLayer.visible:
		return
	dealer.visible = false
	var t := waitingLayer.create_tween()
	t.tween_property(waitingLayer, "modulate:a", 0.0, 0.65)
	t.parallel().tween_property(waitingLayer, "scale", waitingLayer.scale * 2.5, 0.65)
	t.tween_callback(func(): waitingLayer.visible = false)


func showHighlightResults(listResults: Array, listIdPlayersWin: Array) -> void:
	if not guiBCBetTable:
		return
	for p in listGuiBCPlayers:
		p.z_index = Z_GUI_BET_TABLE - 1
	guiBCBetTable.showHighlightResults(listResults)
	for id in listIdPlayersWin:
		if isMe(id):
			guiBCUser.z_index = Z_GUI_BET_TABLE + 1
		else:
			var p := getPlayer(id)
			if p:
				p.z_index = Z_GUI_BET_TABLE + 1


func hideHighlightResults() -> void:
	var t := create_tween()
	t.tween_interval(1.5)
	t.tween_callback(func():
		resetZOderPlayers()
		guiBCBetTable.hideHighlightResults()
		guiBCUser.z_index = Z_GUI_USER)


func showInteractMenu(id: int, userName: String, avatar: String, hud = null) -> void:
	if _bgr().has_node("interact_menu_layer"):
		return
	var m := GuiBCInteract.new()
	m.name = "interact_menu_layer"
	m.z_index = 101
	_bgr().add_child(m)
	m.position = _bp(_bgr().size * 0.5)
	m.setId(id)
	m.setUserName(userName)
	m.setHud(hud)
	m.setAvatar(avatar)
	m.runActionAppear()


func hideInteractMenu() -> void:
	var m := getInteractMenu()
	if m:
		m.name = "interact_menu_closing"
		m.runActionDisappear()


# ──────────────────────── Chat ────────────────────────

func userChat(content: String, isEmo: bool) -> void:
	var p := GameUtils.toLocal(_bgr(), guiBCUser.getChatPosition())
	if isEmo:
		spawnEmo(content, p)
	else:
		spawnCallOut(content, p, GuiCallOut.TYPE_TOP_RIGHT)
		var user := BCModule.getInstance().getData().user
		if user:
			chatBox.addMessage(MeowUtils.sortenString(user.getDisplayName(), 12) + ": " + content)


func userShowTitle(id: int, level: int) -> void:
	showTitle(id, level, GameUtils.toLocal(_bgr(), guiBCUser.getChatPosition()), false, UserData.currentUserId, 90, _bgr(), Z_HUD)


func playerChat(playerId: int, content: String, isEmo: bool) -> void:
	var gp := getPlayer(playerId)
	if not gp:
		return
	var p := gp.position
	if isEmo:
		spawnEmo(content, p)
	else:
		var type := GuiCallOut.TYPE_TOP_LEFT if p.x > _bgr().size.x * 0.5 else GuiCallOut.TYPE_TOP_RIGHT
		spawnCallOut(content, p, type)
		var data := BCModule.getInstance().getData().getPlayer(playerId)
		if data:
			chatBox.addMessage(MeowUtils.sortenString(data.getDisplayName(), 12) + ": " + content)


func playerShowTitle(playerId: int, id: int, level: int) -> void:
	var gp := getPlayer(playerId)
	if gp:
		showTitle(id, level, gp.position, true, playerId, 70, _bgr(), Z_HUD)

## a medal over the user / seat for 2 s (one per user: a new one replaces it); p: Godot local, dy: Cocos up
func showTitle(id: int, level: int, p: Vector2, isPlayer: bool, userId: int, dy: float, parent: Control, z: int) -> void:
	var n := "IconTitle_" + str(userId)
	var old := parent.get_node_or_null(n)
	if old:
		old.queue_free()
		old.name = n + "_old"
	var icon := PersonalRecordIcon.create()
	icon.setInfo(id, level)
	icon.showTitle()
	icon.scale = Vector2.ONE * (0.6 if isPlayer else 1.0)
	icon.position = p + Vector2(0, -dy)
	icon.name = n
	icon.z_index = z
	parent.add_child(icon)
	PersonalRecordUtils.runActionShow(icon)


## emoticon rising 70 px, bobbing, fading (p: Godot local of imageBgr)
func spawnEmo(fileName: String, p: Vector2) -> void:
	var tex := ResMgr.getFrame(fileName)
	if tex == null:
		return
	var emo := Sprite2D.new()
	emo.texture = tex
	emo.z_index = Z_HUD
	_bgr().add_child(emo)
	emo.position = p
	var t := emo.create_tween()
	t.tween_property(emo, "position:y", p.y - 70, 0.5)
	for dy in [-7, 7, -7, 7]:
		t.tween_property(emo, "position:y", float(dy), 0.5).as_relative()
	t.tween_property(emo, "modulate:a", 0.0, 0.5)
	t.tween_callback(emo.queue_free)


## speech bubble: fade in 1 s, stay 1 s, fade out 1 s
func spawnCallOut(content: String, p: Vector2, type: int) -> void:
	var c := GuiCallOut.create(content, type)
	c.z_index = Z_HUD
	_bgr().add_child(c)
	c.position = p
	c.modulate.a = 0
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 1.0, 1.0)
	t.tween_interval(1)
	t.tween_property(c, "modulate:a", 0.0, 1.0)
	t.tween_callback(c.queue_free)


func resetBetTable() -> void:
	if guiBCBetTable:
		guiBCBetTable.resetBetTable()


func userResetBet(n: float) -> void:
	if guiBCBetTable:
		guiBCBetTable.userResetBet()
	if guiBCUser:
		guiBCUser.userResetBet(n)


func resetZOderPlayers() -> void:
	for p in listGuiBCPlayers:
		p.z_index = Z_GUI_PLAYER


func isMe(id: int) -> bool:
	return guiBCUser != null and id == guiBCUser.userId


## setBtnCameraVisible: the chat button stays centred (camera hidden until sharing is ported)
func setBtnCameraVisible(v: bool) -> void:
	var cam: Control = ui("btnCamera")
	cam.visible = v
	var chat: Control = ui("btnChat")
	UIUtils.setCocosX(chat, _bgr().size.x * 0.5)
	if v:
		UIUtils.setCocosX(cam, UIUtils.getCocosX(chat) + chat.size.x * 0.5 + cam.size.x * 0.5 + 10)


func hideDiadem() -> void:
	guiBCUser.hideDiadem()
	for p in listGuiBCPlayers:
		p.hideDiadem()


## listEquip: [{userId, listItem}] (always empty: see BCModule.MG2EquipmentsResponse)
func updateEquipment(listEquip: Array) -> void:
	for e in listEquip:
		for itemId in e["listItem"]:
			if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.HUD):
				updateHud(e["userId"], itemId)


func updateHud(playerId: int, itemId: int) -> void:
	var p := getPlayer(playerId)
	if p:
		p.updateHud(itemId)


func checkVIPHUD(playerId: int) -> bool:
	var p := getPlayer(playerId)
	return p.haveVIP_HUD if p else false


func hideChat() -> void:
	if guiBCChat:
		guiBCChat.setChatPanelVisible(false)


func refreshRings() -> void:
	var m := getInteractMenu()
	if m:
		m.refreshRings()


## kick(): mini-game turned off by the server (GAME_FUNCTION refresh)
func kick() -> void:
	var parent := PopupManager.getParentForPopup()
	if not is_instance_valid(parent) or parent.has_node("popup_kich"):
		return
	var popup := PopupInformWithEmo.new()
	popup.name = "popup_kich"
	popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	popup.runActionAppear()
	popup.setEmo("emo_16.png")
	popup.setMessage(Localization.text("MINIGAME2_MAINTENANCE_KICK"))
	popup.setOkFunc(func(): BCModule.getInstance().leaveRoom(ScreenMgr.SCREEN_ID.LOBBY))


## app paused 20 s or more -> leave
func onGamePaused() -> void:
	_pausedAt = Time.get_ticks_msec()


func onGameResumed() -> void:
	if _pausedAt <= 0:
		return
	var dt := (Time.get_ticks_msec() - _pausedAt) / 1000.0
	_pausedAt = 0
	if dt >= 20 and not BCModule.getInstance().checkBeingCallToFreemodeRoom(true):
		BCModule.getInstance().leaveRoom(ScreenMgr.SCREEN_ID.LOBBY)
		BCModule.getInstance().sendMG2LeaveRequest()


func useX2ExpItem(result: int, userId: int, expireTime: float) -> void:
	if userId == UserData.currentUserId:
		guiBCUser.useX2ExpItem(result, expireTime)


func deactivateX2ExpItem(userId: int) -> void:
	if userId == UserData.currentUserId:
		guiBCUser.getLevelBar().enableEffectUseItemX2Exp(false)

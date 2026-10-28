## LatCaScene — ported from src/game/mini-game/menu/LatCa/ui/LatCaScene.js (LatCaLayer, layout Res.LCaScene)
## Screen of Lật Cá (ScreenMgr SCREEN_ID.LATCA): the dealer (spine "noc") deals a billiard ball to everyone in the
## room, "Đặt đế" opens betting (gold coins fly to the middle, the pot bar counts up), "Lật nhà" turns every ball,
## the highest fish number wins: its ball jumps, the coins fly to the winner, "Thắng +N" / diadem.
## Children of pnlRoot use Cocos points of pnlRoot (y up).
## Offers: the MG03 offers' icons bottom right (OfferIconContainer, kept in sync with OFFER_INFO).
## TODO(GĐ4): share image (btnCamera), notification layer
## TODO(GĐ2): fr.tracker.logDebugObj in _logNoWinner
class_name LatCaScene
extends BaseNode

const STATE := {WAITING = 1, DEAL_CARD = 2, BETTING = 3, RESULT = 4}
const Z_HUD := 101
const Z_GUI_BET_TABLE := 3
const Z_GUI_PLAYER := 4
const Z_GUI_USER := 5
const Z_GUI_TIMER := 6
const Z_GOLD_BET := 7
const Z_GOLD_WIN_EFFECT := 8
const Z_CHAT := 9
const Z_NOC_DEALER := 10
const Z_ANIM_WAITING := 100
const Z_INTERACT_MENU := 103
const Z_TUTORIAL := 102
const Z_POPUP_OFFER := 200  # the offer popup over every z of the content (HUD, tutorial, interact menu), under the reward layers
const OPACITY_BLOCK_CARD := 50
const MAX_GOLD_IN_EFFECT_BET := 15
const MAX_GOLD_IN_TABLE := 200
const TEXT_EFFECT_FIRST_POSX := -142.0
const TEXT_EFFECT_FIRST_OPACITY := 0.0
const DEAL_INTERVAL := 0.35

static var instance: LatCaScene = null

var state := -1
var _colors: Array = []
var guiLatCaTimer: GuiLatCaWidgets.BetTimer = null
var guiLatCaUser: GuiLatCaUser = null
var guiLatCaChat: GuiLatCaWidgets.Chat = null
var listGuiLatCaPlayers: Array = []
var chatBox: MiniGameChatBox = null
var guide: LatCaGuides.EffectGuide = null
var guideShowCard: LatCaGuides.OpenCard = null
var tutorialLayer: Control = null
var tutoriaBlacklLayer: ColorRect = null
var waitingLayer: Sprite2D = null
var animWaiting: Sprite2D = null
var textWaiting: Sprite2D = null
var btnExit: TextureButton = null
var _spineNpc: SpineSprite = null
var _spineGoldBar: SpineSprite = null
var cmdResult: LatCaModule.MG3ResultResponse = null
var listBetGold: Array = []
var numGoldWinMove := 0
var numGoldWin := 0.0
var numPlayer := 0
var resultEffect := false
var delayUpdateListPlayer := false
var curGoldWin := 0.0
var goldInEffect := 0.0
var stepGold := 0.0
var _labelGoldWinValue := 0.0
var indexDealCard := -1
var _playersOrderedByDeal: Array = []
var _goldWinTimer: Timer = null
var _pausedAt := 0


func _init() -> void:
	super()
	_initColors()
	syncAllChild(Res.LCaScene)
	_reloadRatingTexture()
	offTouchSound()
	_addGuiLatCaTimer()
	_addGuiLatCaUser()
	_addPlayers()
	_addWaitingLayer()
	_addGuiLatCaChat()
	_addChatBox()
	_addBtnExit()
	_initState()
	_localize()
	_initOffer()
	_initGoldBar()
	_initSpineNpc()


## "rating.png" is both a loose file in texture/particular/ and a frame of login.plist: the layout resolved the login
## frame (wrong picture), load the loose file
func _reloadRatingTexture() -> void:
	if hasUi("imgRating"):
		(ui("imgRating") as TextureRect).texture = ResMgr.getTexture(Res.rating_png)


func _initColors() -> void:
	_colors = []
	for i in 18:
		_colors.append(i + 1)


func _root() -> Control:
	return ui("pnlRoot")


## Cocos point in pnlRoot -> Godot local
func _rp(p: Vector2) -> Vector2:
	return Vector2(p.x, _root().size.y - p.y)


func _enter_tree() -> void:
	instance = self
	OfferData.getInstance().setCurrType(OfferConstant.TYPE.MG03)


func _exit_tree() -> void:
	if instance == self:
		instance = null
	OfferNetworkManager.getInstance().removeDelegate(self)


func _ready() -> void:
	_layout()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_layout()
	PegasusBroadcast.broadcast()
	if LatCaModule.getInstance().getData().getGemDailyReward() > 0:
		showPopupLatCaDailyReward()
	ShopModule.getInstance().resetFlags()
	var eq = LatCaModule.getInstance().getListEquipment()
	if eq:
		updateEquipment(eq)
	UnlockFeatureData.getInstance().saveCurrentLevel()


## handlePackageStuck: one queued bet answer per frame (schedule)
func _process(_dt: float) -> void:
	LatCaModule.getInstance().handlePackageStuck()


func _layout() -> void:
	if btnExit:  # cc.winSize.width * 0.07 (known once in the tree)
		btnExit.offset_left = GameUtils.getWinSize(self).x * 0.07 - btnExit.pivot_offset.x
		btnExit.offset_right = btnExit.offset_left + btnExit.size.x
	var r := _root()
	guiLatCaTimer.position = _rp(Vector2(r.size.x * 0.5, r.size.y * 0.37))
	var lp: Control = ui("layoutPlayers")
	guiLatCaUser.position = GameUtils.toLocal(lp, GameUtils.toWorld(r, Vector2(r.size.x * 0.5, r.size.y * 0.125)))
	guiLatCaChat.position = _rp(Vector2(r.size.x * 0.5, r.size.y * 0.2641))
	for i in listGuiLatCaPlayers.size():
		var posNode := ui("pos%d" % (i + 1)) as Control
		if posNode:
			listGuiLatCaPlayers[i].position = GameUtils.toLocal(lp, GameUtils.getWorldPosition(posNode))
	if _spineNpc:
		_spineNpc.position = _rp(Vector2(r.size.x * 0.5, r.size.y * 0.65))
	if waitingLayer and waitingLayer.texture:
		var win := GameUtils.getWinSize(self)
		var ts := waitingLayer.texture.get_size()
		waitingLayer.scale = Vector2(win.x / ts.x, win.y / ts.y)
		waitingLayer.position = Vector2(r.size.x * 0.5, r.size.y - ts.y * waitingLayer.scale.y * 0.5)
	if animWaiting:
		var win := GameUtils.getWinSize(self)
		animWaiting.position = GameUtils.toLocal(r, win * 0.5)
		textWaiting.position = animWaiting.position + Vector2(0, -180)
	chatBox.setBoxSize(Vector2(230, 130))
	chatBox.position = Vector2(220 - 115, 30)  # centre (220, H - 30 - 65)
	_layoutOffer()


# ──────────────────────── Offers (LatCaScene._initOffer / _syncOfferData) ────────────────────────

var _offerIconContainer: OfferIconContainer = null


## _initOffer: the MG03 offers' icons (scale 0.8) anchored (0.5, 0) 10 above the bottom, 15 from the right edge; the
## offer popup (OfferIcon: setOfferLayerParent(this)) drawn and touched above the whole scene (Z_POPUP_OFFER)
func _initOffer() -> void:
	_offerIconContainer = OfferIconContainer.new()
	_offerIconContainer.scale = Vector2.ONE * 0.8
	_offerIconContainer.z_index = Z_HUD
	add_child(_offerIconContainer)
	OfferManager.keepOfferLayersAbove(self, Z_POPUP_OFFER)
	_syncOfferData()
	OfferNetworkManager.getInstance().addDelegate(self)


func _syncOfferData() -> void:
	if _offerIconContainer == null:
		return
	_offerIconContainer.setIcons(OfferManager.getInstance().createIcons([OfferConstant.TYPE.MG03], false, 1.0, self))
	_layoutOffer()


## x = width - the container's half width * scale - 15 (centre), its bottom 10 above the screen's (Cocos y up);
## (port, asked for) above the age rating badge (imgRating) where they would overlap (here it sits top right)
func _layoutOffer() -> void:
	if _offerIconContainer == null:
		return
	_offerIconContainer.layoutBottomRight(GameUtils.getWinSize(self), 15, 10,
		ui("imgRating") if hasUi("imgRating") else null)


func onOfferInfoResponse(r) -> void:
	if r and r.type == OfferConstant.TYPE.MG03:
		_syncOfferData()


func _addGuiLatCaTimer() -> void:
	guiLatCaTimer = GuiLatCaWidgets.BetTimer.new()
	guiLatCaTimer.z_index = Z_GUI_TIMER
	_root().add_child(guiLatCaTimer)
	guiLatCaTimer.visible = false


func _addGuiLatCaUser() -> void:
	guiLatCaUser = GuiLatCaUser.new()
	guiLatCaUser.z_index = Z_GUI_USER
	(ui("layoutPlayers") as Control).add_child(guiLatCaUser)


func _addPlayers() -> void:
	listGuiLatCaPlayers = []
	for i in LatCaModule.N_PLAYERS:
		var p := GuiLatCaPlayer.new()
		p.z_index = Z_GUI_PLAYER
		p.visible = false
		(ui("layoutPlayers") as Control).add_child(p)
		listGuiLatCaPlayers.append(p)


func _addWaitingLayer() -> void:
	waitingLayer = Sprite2D.new()
	waitingLayer.name = "WaitingLayer"
	waitingLayer.texture = load(Res.background_bc_black)
	waitingLayer.z_index = Z_ANIM_WAITING
	_root().add_child(waitingLayer)
	animWaiting = Sprite2D.new()
	animWaiting.texture = ResMgr.getFrame("Xocbai_01.png")
	animWaiting.visible = false
	animWaiting.z_index = Z_ANIM_WAITING
	_root().add_child(animWaiting)
	textWaiting = Sprite2D.new()
	textWaiting.texture = ResMgr.getFrame("txt_waiting_vn.png")
	textWaiting.visible = false
	textWaiting.scale = Vector2.ONE * 0.8
	textWaiting.z_index = Z_ANIM_WAITING
	_root().add_child(textWaiting)


func _addGuiLatCaChat() -> void:
	guiLatCaChat = GuiLatCaWidgets.Chat.new()
	guiLatCaChat.z_index = Z_CHAT
	_root().add_child(guiLatCaChat)
	guiLatCaChat.setChatPanelVisible(false)


func _addChatBox() -> void:
	chatBox = MiniGameChatBox.new()
	_root().add_child(chatBox)


func _addBtnExit() -> void:
	btnExit = TextureButton.new()
	btnExit.name = "btnExit"
	btnExit.texture_normal = ResMgr.getTexture("btn_exit_red.png")
	if btnExit.texture_normal:
		btnExit.size = btnExit.texture_normal.get_size()
	btnExit.pivot_offset = btnExit.size * 0.5
	btnExit.scale = Vector2.ONE * 0.8
	_root().add_child(btnExit)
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


func _initState() -> void:
	var full: Control = ui("imageFullBgr")
	if full is TextureRect:
		(full as TextureRect).texture = load(Res.background_latca)
		(full as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	setBtnCameraVisible(false)  # TODO(GĐ4): share
	var start: Control = ui("imageStart")
	var res: Control = ui("imageResult")
	start.visible = false
	start.z_index = Z_ANIM_WAITING
	res.visible = false
	res.z_index = Z_NOC_DEALER
	(ui("btnBet") as Control).visible = false
	(ui("nodeGoldWin") as Control).visible = false
	for n in ["labelGoldWinTop", "labelGoldWinBottom"]:
		Utility._settings(ui(n)).font = Utility.getNumberFont()


func _localize() -> void:
	(ui("txtHint") as Label).text = Localization.text("TXT_LATCA_GUIDE_BET")
	GuiBCBetTable._reloadLimited(ui("imageStart"), "txt_dat_de_vn.png", BaseNode.DESIGN_SIZE.x * 0.85)
	GuiBCBetTable._reloadLimited(ui("imageResult"), "Latnha.png", BaseNode.DESIGN_SIZE.x * 0.85)


func _initGoldBar() -> void:
	_spineGoldBar = SpineUtils.createFromAtlas(Res.spine_minigames_latca_gold_bar)
	if _spineGoldBar:
		_spineGoldBar.get_animation_state().set_animation("animation", true, 0)
		(ui("nodeGoldBar") as Control).add_child(_spineGoldBar)


## the dealer: idle loop, "active" (deal) back to idle on complete; 0.2 s mixes
func _initSpineNpc() -> void:
	_spineNpc = SpineUtils.createFromAtlas(Res.spine_minigames_latca_npc_noc)
	if _spineNpc == null:
		return
	_spineNpc.name = "_spineNpc"
	_spineNpc.z_index = Z_NOC_DEALER
	_root().add_child(_spineNpc)
	_spineNpc.get_animation_state().set_animation("idle", true, 0)
	_spineNpc.animation_completed.connect(func(_s, _st, e):
		if e and e.get_animation() and e.get_animation().get_name() == "active":
			_spineNpc.get_animation_state().set_time_scale(1)
			_spineNpc.get_animation_state().set_animation("idle", true, 0).set_mix_duration(0.2))


# ──────────────────────── Tutorial / guides ────────────────────────

func addTutorial(firstTime: bool) -> void:
	if tutorialLayer:
		return
	var win := GameUtils.getWinSize(self)
	tutoriaBlacklLayer = ColorRect.new()
	tutoriaBlacklLayer.color = Color(0, 0, 0, 150.0 / 255)
	tutoriaBlacklLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutoriaBlacklLayer.size = win
	tutoriaBlacklLayer.position = Vector2((_root().size.x - win.x) / 2, _root().size.y - win.y)
	tutoriaBlacklLayer.z_index = Z_TUTORIAL - 1
	_root().add_child(tutoriaBlacklLayer)
	tutorialLayer = Control.new()
	tutorialLayer.name = "tutorialLayer"
	tutorialLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorialLayer.z_index = Z_TUTORIAL + 1
	tutorialLayer.size = _root().size
	_root().add_child(tutorialLayer)
	var bet: Control = ui("btnBet")
	var betPos := Vector2(UIUtils.getCocosX(bet), UIUtils.getCocosY(bet))
	addCallOutTutorial(Localization.text("txt_LatCa_tutorial_1"), _rp(betPos + Vector2(0, 50)), GuiCallOut.TYPE_TOP_LEFT)
	addCallOutTutorial(Localization.text("txt_LatCa_tutorial_2"),
		GameUtils.toLocal(tutorialLayer, guiLatCaUser.getTutorialBetButtonPosition()), GuiCallOut.TYPE_TOP_LEFT)
	tutorialLayer.visible = false
	tutoriaBlacklLayer.visible = false
	if firstTime:
		var bt := Sprite2D.new()
		bt.name = "btBet"
		bt.texture = ResMgr.getTexture("Chamdedat.png")
		bt.position = _rp(betPos + Vector2(0, -15))
		tutorialLayer.add_child(bt)
	var textBg := BCChat_slot(Localization.text("txt_LatCa_tutorial_3"))
	textBg.position = _rp(betPos + Vector2(0, -110)) - textBg.size * 0.5
	tutorialLayer.add_child(textBg)


## common_toast_bg 480 x 65 with a yellow 30 px text (tutorial line under the bet button)
static func BCChat_slot(text: String) -> Control:
	var bg := NinePatchRect.new()
	bg.texture = ResMgr.getTexture("common_toast_bg.png")
	if bg.texture:
		var ts := bg.texture.get_size()
		bg.patch_margin_left = int(ts.x / 3)
		bg.patch_margin_right = int(ts.x / 3)
		bg.patch_margin_top = int(ts.y / 3)
		bg.patch_margin_bottom = int(ts.y / 3)
	bg.size = Vector2(480, 65)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := Utility.createText(text, 30)
	Utility.setTextColor(t, Color8(255, 255, 0))
	bg.add_child(t)
	t.size = t.get_combined_minimum_size()
	t.position = bg.size * 0.5 - t.size * 0.5
	return bg


func addCallOutTutorial(content: String, p: Vector2, type: int) -> void:
	var c := GuiCallOut.create(content, type)
	c.z_index = Z_HUD
	tutorialLayer.add_child(c)
	c.position = p


func addGuide() -> void:
	var currDay := DailyModule.getCurrentNumOfDays()
	if UserData.getNumberFromKey("guide_bet", 0) != currDay and guide == null:
		guide = LatCaGuides.createEffectGuide(LatCaGuides.GuideBet)
		var bet: Control = ui("btnBet")
		guide.position = _rp(Vector2(UIUtils.getCocosX(bet), UIUtils.getCocosY(bet) + 10))
		guide.visible = false
		guide.z_index = Z_TUTORIAL
		_root().add_child(guide)
	if (UserData.getNumberFromKey("guide_open_card", 0) != currDay or GC.isLocal()) and guideShowCard == null:
		guideShowCard = LatCaGuides.createOpenCard()
		var p := GameUtils.toNodeSpace(_root(), guiLatCaUser.getWorldPosCard())
		guideShowCard.position = _rp(p + Vector2(0, 50))
		guideShowCard.visible = false
		guideShowCard.z_index = Z_TUTORIAL
		_root().add_child(guideShowCard)


func showGuide(type: int) -> void:
	if tutorialLayer and tutorialLayer.visible:
		return
	if type == LatCaGuides.GuideBet and guide:
		guide.show_guide()
		guide.visible = true
	elif type == LatCaGuides.GuideShowCard and guideShowCard:
		guideShowCard.show_guide()
		guideShowCard.visible = true


func hideGuide(type: int, remove: bool = false) -> void:
	if type == LatCaGuides.GuideBet:
		(ui("txtHint") as Control).visible = false
		if not guide:
			return
		if remove:
			guide.queue_free()
			guide = null
		else:
			guide.visible = false
	elif type == LatCaGuides.GuideShowCard:
		if not guideShowCard:
			return
		if remove:
			guideShowCard.queue_free()
			guideShowCard = null
		else:
			guideShowCard.visible = false


func showTutorial(firstTime: bool = false) -> void:
	if not tutorialLayer:
		addTutorial(firstTime)
	tutorialLayer.visible = true
	tutoriaBlacklLayer.visible = true
	guiLatCaUser.z_index = Z_TUTORIAL
	hideGuide(LatCaGuides.GuideBet)


func hideTutorial() -> void:
	if not tutorialLayer:
		return
	tutorialLayer.visible = false
	tutoriaBlacklLayer.visible = false
	guiLatCaTimer.z_index = Z_GUI_TIMER
	guiLatCaUser.z_index = Z_GUI_USER
	var bt := tutorialLayer.get_node_or_null("btBet")
	if bt:
		bt.queue_free()
	if guiLatCaTimer.visible:
		showGuide(LatCaGuides.GuideBet)


# ──────────────────────── Input ────────────────────────

## scene touch listener (no swallow) + the tutorial layer's swallowing listener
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
	LatCaModule.getInstance().getData().resetIdelTime()
	if sender == ui("btnHelp"):
		if tutorialLayer and tutorialLayer.visible:
			hideTutorial()
		else:
			showTutorial()
	elif sender == ui("btnChat"):
		guiLatCaChat.setChatPanelVisible(not guiLatCaChat.isChatPanelVisible())
	elif sender == ui("btnCamera"):
		setBtnCameraVisible(false)
	elif sender == ui("btnBet"):
		LatCaModule.getInstance().onLatCaUserBet()


func onBtnQuitClicked() -> void:
	if tutorialLayer and tutorialLayer.visible:
		hideTutorial()
	else:
		showPopupQuit()


func showPopupQuit() -> void:
	var popup := PopupManager.showPopupConfirm("popup_quit", Localization.text("notice_confirm_leave_zone"), "emo_6.png", _exit)
	if popup and popup.has_method(&"setFontSize"):
		popup.setFontSize(30)


func _exit() -> void:
	if not LatCaModule.getInstance().checkBeingCallToFreemodeRoom(true):
		LatCaModule.getInstance().sendMG3LeaveRequest()
		LatCaModule.getInstance().leaveRoom(ScreenMgr.SCREEN_ID.LOBBY)


func showPopupLatCaDailyReward() -> void:
	var parent := PopupManager.getParentForPopup()
	if not is_instance_valid(parent) or parent.has_node("popup_LatCa_daily_reward"):
		return
	var popup := PopupInformWithEmo.new()
	popup.name = "popup_LatCa_daily_reward"
	popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	popup.setEmo("emo_2.png")
	popup.setMessage(Localization.text("txt_LatCa_daily_reward"))
	popup.setOkFunc(func():
		var data := LatCaModule.getInstance().getData()
		var reward := data.getGemDailyReward()
		if reward > 0:
			data.updateUserNumDiamonds(data.getUserDiamonds() + reward)  # (JS calls a missing updateUserNumDiamonds)
			data.setGemDailyReward(0))
	popup.runActionAppear()


# ──────────────────────── Getters / setters ────────────────────────

func getPlayer(id: int) -> GuiLatCaPlayer:
	for p in listGuiLatCaPlayers:
		if p and p.playerId == id:
			return p
	return null


func getPositionUserDiamondIcon() -> Vector2:
	return guiLatCaUser.getPositionUserDiamondIcon() if guiLatCaUser else Vector2.ZERO


func getInteractMenu() -> GuiLatCaWidgets.Interact:
	return _root().get_node_or_null("interact_menu_layer") as GuiLatCaWidgets.Interact


func updateUserData(info: Dictionary) -> void:
	if guiLatCaUser:
		guiLatCaUser.updateUserData(info)


func activeBetButton(index: int) -> void:
	if guiLatCaUser:
		guiLatCaUser.activeBetButton(index)


func updateUserGold(n: float) -> void:
	if guiLatCaUser:
		guiLatCaUser.updateUserGold(n)


func updateListBetAmounts(l: Array) -> void:
	if guiLatCaUser:
		guiLatCaUser.updateListBetAmounts(l)


## updateListPlayers(list): deferred while the result plays (returns false then)
func updateListPlayers(listPlayers: Array) -> bool:
	if resultEffect:
		delayUpdateListPlayer = true
		return false
	for i in listPlayers.size():
		var d = listPlayers[i]
		if not d or i >= listGuiLatCaPlayers.size():
			continue
		var p: GuiLatCaPlayer = listGuiLatCaPlayers[i]
		if d.userId > 0:
			p.visible = true
			p.updatePlayerId(d.userId)
			p.setAvatar(d.getAvatar())
			p.setCountry(d.getCountry())
			p.setHasBet(d.isBet())
		else:
			p.visible = false
			p.reset()
			p.updatePlayerId(-1)  # getPlayer() must not return a hidden seat still holding the id of who left
	return true


func updateRemainingBetTime(time: float) -> void:
	if guiLatCaTimer and time > 0:
		guiLatCaTimer.updateRemainingBetTime(time + 0.5)


func setCanBet(canBet: bool) -> void:
	(ui("btnBet") as Control).visible = canBet


# ──────────────────────── Gifts ────────────────────────

## ring flying between two players (world positions)
func doActionDiamondFly(fromWorld: Vector2, toWorld: Vector2) -> void:
	var icon := Sprite2D.new()
	var base := ResMgr.getFrame("common_diamond.png")
	icon.texture = ResMgr.getFrame(DataLatCa.getIconNameInteractByMode(DataLatCa.MODE.GOLD))
	if base and icon.texture:
		var k := maxf(base.get_size().x / icon.texture.get_size().x, base.get_size().y / icon.texture.get_size().y)
		icon.scale = Vector2.ONE * k
	icon.z_index = Z_INTERACT_MENU
	_root().add_child(icon)
	icon.position = GameUtils.toLocal(_root(), fromWorld)
	var t := icon.create_tween()
	t.tween_property(icon, "position", Vector2(10, -30), 8.0 / 30).as_relative()
	t.tween_property(icon, "rotation_degrees", 0.0, 8.0 / 30)
	t.parallel().tween_property(icon, "position", GameUtils.toLocal(_root(), toWorld), 9.0 / 30)
	t.parallel().tween_property(icon, "scale", Vector2.ONE, 8.0 / 30)
	t.tween_property(icon, "modulate:a", 0.0, 0.01)
	t.tween_callback(icon.queue_free)


func doActionUserSendGift(toId: int) -> void:
	var p := getPlayer(toId)
	if p and guiLatCaUser:
		doActionDiamondFly(guiLatCaUser.getGoldPosition(), p.getGoldPosition())


func doActionUserTakeGift(fromId: int) -> void:
	var p := getPlayer(fromId)
	if p and guiLatCaUser:
		doActionDiamondFly(p.getGoldPosition(), guiLatCaUser.getGoldPosition())


func doActionPlayerSendGift(fromId: int, toId: int) -> void:
	var a := getPlayer(fromId)
	var b := getPlayer(toId)
	if a and b:
		doActionDiamondFly(a.getGoldPosition(), b.getGoldPosition())


func doActionShowTimer() -> void:
	if guiLatCaTimer and guiLatCaTimer.remainingBetTime > 0:
		guiLatCaTimer.doActionAppear()


## the dark layer blows up and fades (the waiting dealer / text hide)
func hideWaitingLayer() -> void:
	if not waitingLayer:
		return
	animWaiting.visible = false
	textWaiting.visible = false
	var win := GameUtils.getWinSize(self)
	var ts := waitingLayer.texture.get_size() if waitingLayer.texture else Vector2.ONE
	waitingLayer.scale = Vector2(win.x / ts.x, win.y / ts.y)
	var t := waitingLayer.create_tween()
	t.tween_property(waitingLayer, "modulate:a", 0.0, 0.65)
	t.parallel().tween_property(waitingLayer, "scale", waitingLayer.scale * 2.5 * waitingLayer.scale, 0.65)
	t.tween_callback(func(): waitingLayer.visible = false)


func shuffleColor() -> void:
	_colors.shuffle()


func getNextColorIndex() -> int:
	if _colors.is_empty():
		_initColors()
	return _colors.pop_back()


func showInteractMenu(id: int, userName: String, avatar: String, hud = null) -> void:
	if _root().has_node("interact_menu_layer"):
		return
	var m := GuiLatCaWidgets.Interact.new()
	m.name = "interact_menu_layer"
	m.z_index = Z_INTERACT_MENU
	_root().add_child(m)
	m.position = _rp(_root().size * 0.5)
	m.setId(id)
	m.setUserName(userName)
	m.setHud(hud)
	m.setAvatar(avatar)
	m.runActionAppear()


func updateRing() -> void:
	var m := getInteractMenu()
	if m:
		m.refreshRings()


func hideInteractMenu() -> void:
	var m := getInteractMenu()
	if m:
		m.name = "interact_menu_closing"
		m.runActionDisappear()


# ──────────────────────── Chat ────────────────────────

func userChat(content: String, isEmo: bool) -> void:
	var p := GameUtils.toLocal(_root(), guiLatCaUser.getChatPosition())
	if isEmo:
		spawnEmo(content, p)
	else:
		spawnCallOut(content, p, GuiCallOut.TYPE_TOP_RIGHT)
		var user := LatCaModule.getInstance().getData().user
		if user:
			chatBox.addMessage(MeowUtils.sortenString(user.getDisplayName(), 12) + ": " + content)


func _playerPos(p: GuiLatCaPlayer) -> Vector2:
	return GameUtils.toLocal(_root(), GameUtils.getWorldPosition(p))


func playerChat(playerId: int, content: String, isEmo: bool) -> void:
	var gp := getPlayer(playerId)
	if not gp:
		return
	var p := _playerPos(gp)
	if isEmo:
		spawnEmo(content, p)
	else:
		var type := GuiCallOut.TYPE_TOP_LEFT if p.x > _root().size.x * 0.5 else GuiCallOut.TYPE_TOP_RIGHT
		spawnCallOut(content, p, type)
		var d := LatCaModule.getInstance().getData().getPlayer(playerId)
		if d:
			chatBox.addMessage(MeowUtils.sortenString(d.getDisplayName(), 12) + ": " + content)


func userShowTitle(id: int, level: int) -> void:
	showTitle(id, level, GameUtils.toLocal(_root(), guiLatCaUser.getChatPosition()), false, UserData.currentUserId, 100, _root(), Z_HUD)


func playerShowTitle(playerId: int, id: int, level: int) -> void:
	var gp := getPlayer(playerId)
	if gp:
		showTitle(id, level, _playerPos(gp), true, playerId, 75, _root(), Z_HUD)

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


## Utility.random(0, 3, false) < 2 -> nothing (rounded: 0..3)
func randomHappy() -> void:
	if roundf(randf_range(0, 3)) < 2:
		return
	var p := getPlayer(cmdResult.winID)
	if p:
		spawnEmo(LatCaModule.getInstance().getEmoHappy(), _playerPos(p))


func randomSad() -> void:
	for p in listGuiLatCaPlayers:
		if p.visible and roundf(randf_range(0, 8)) <= 2:
			spawnEmo(LatCaModule.getInstance().getEmoSad(), _playerPos(p))


func spawnEmo(fileName: String, p: Vector2) -> void:
	var tex := ResMgr.getFrame(fileName)
	if tex == null:
		return
	var emo := Sprite2D.new()
	emo.texture = tex
	emo.scale = Vector2.ONE * 0.7
	emo.z_index = Z_HUD
	_root().add_child(emo)
	emo.position = p
	var t := emo.create_tween()
	t.tween_property(emo, "position:y", p.y - 70, 0.5)
	for dy in [-7, 7, -7, 7]:
		t.tween_property(emo, "position:y", float(dy), 0.5).as_relative()
	t.tween_property(emo, "modulate:a", 0.0, 0.5)
	t.tween_callback(emo.queue_free)


func spawnCallOut(content: String, p: Vector2, type: int) -> void:
	var c := GuiCallOut.create(content, type)
	c.z_index = Z_HUD
	_root().add_child(c)
	c.position = p
	c.modulate.a = 0
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 1.0, 1.0)
	t.tween_interval(1)
	t.tween_property(c, "modulate:a", 0.0, 1.0)
	t.tween_callback(c.queue_free)


func resetZOderPlayers() -> void:
	for p in listGuiLatCaPlayers:
		p.z_index = Z_GUI_PLAYER


func isMe(id: int) -> bool:
	return guiLatCaUser != null and id == guiLatCaUser.userId


func setBtnCameraVisible(v: bool) -> void:
	var cam: Control = ui("btnCamera")
	cam.visible = v
	var chat: Control = ui("btnChat")
	UIUtils.setCocosX(chat, _root().size.x * 0.5)
	if v:
		UIUtils.setCocosX(cam, UIUtils.getCocosX(chat) + chat.size.x * 0.5 + cam.size.x * 0.5 + 10)


func updateEquipment(listEquip: Array) -> void:
	for e in listEquip:
		for itemId in e["listItem"]:
			if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.HUD):
				var p := getPlayer(e["userId"])
				if p:
					p.updateHud(itemId)


func checkVIPHUD(playerId: int) -> bool:
	var p := getPlayer(playerId)
	return p.haveVIP_HUD if p else false


func hideChat() -> void:
	if guiLatCaChat:
		guiLatCaChat.setChatPanelVisible(false)


func refreshRings() -> void:
	updateRing()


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
	popup.setOkFunc(func():
		if not LatCaModule.getInstance().checkBeingCallToFreemodeRoom(false):
			LatCaModule.getInstance().leaveRoom(ScreenMgr.SCREEN_ID.LOBBY))


# ──────────────────────── Game flow ────────────────────────

func eventCallback(eventID: int, _d = null) -> void:
	match eventID:
		LatCaModule.EVENT_ID.OPEN_CARD_FINISH:
			numPlayer -= 1  # wait until every ball is open
			if numPlayer > 0:
				return
			var winnerId := cmdResult.winID
			if isMe(winnerId):
				if guiLatCaUser:
					guiLatCaUser.addEffectOpened()
					guiLatCaUser.playEffectWin()
			else:
				var p := getPlayer(winnerId)
				if p:
					p.playEffectWin()
		LatCaModule.EVENT_ID.TAP_OPEN_MY_CARD:
			if not guideShowCard:
				return
			UserData.setNumberFromKey("guide_open_card", DailyModule.getCurrentNumOfDays())
			hideGuide(LatCaGuides.GuideShowCard, true)
		LatCaModule.EVENT_ID.EFFECT_WIN_FINISH:
			var winnerId := cmdResult.winID
			if isMe(winnerId):
				if guiLatCaUser:
					doEffectWin(0.1, guiLatCaUser.getPositionUserDiamondIcon())
			else:
				var p := getPlayer(winnerId)
				if p:
					doEffectWin(0.1, p.getGoldPosition())


## "Đặt đế" text effect, then betting opens (doStart)
func doActionStart() -> void:
	LatCaModule.getInstance().updateAllInBetAmount()
	Sound.playSoundEffect(SoundEffects.bc_dat_de)
	_textEffect(ui("imageStart"), 0.2, 25.0 / 30, 0.15, 0.15, 0.83, 0.06, doStart)
	setSpineNpcVisible(false)


## the text slides in from the left (anchor x = 1), squashes, waits, slides out right, fading
func _textEffect(img: Control, inTime: float, wait: float, outTime: float, fadeIn: float, fadeWait: float,
		lastScale: float, onDone: Callable) -> void:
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
	m.tween_property(img, "position:x", x1, inTime)
	m.tween_interval(wait)
	m.tween_property(img, "position:x", x2, outTime)
	var s := img.create_tween()
	s.tween_property(img, "scale", Vector2(0.2 * sx, sy), 0.2)
	s.tween_property(img, "scale", Vector2(1.2 * sx, sy), 0.1)
	s.tween_property(img, "scale", Vector2(0.8 * sx, sy), 0.1)
	s.tween_property(img, "scale", Vector2(sx, sy), lastScale)
	var f := img.create_tween()
	f.tween_property(img, "modulate:a", 1.0, fadeIn)
	f.tween_interval(fadeWait)
	f.tween_property(img, "modulate:a", 0.0, 0.15)
	var total := maxf(inTime + wait + outTime, fadeIn + fadeWait + 0.15)
	var d := create_tween()
	d.tween_interval(total)
	d.tween_callback(onDone)


func setSpineNpcVisible(v: bool) -> void:
	if not _spineNpc:
		return
	if _spineNpc.has_meta(&"tw"):
		(_spineNpc.get_meta(&"tw") as Tween).kill()
	var t := _spineNpc.create_tween()
	_spineNpc.set_meta(&"tw", t)
	if not v:
		t.tween_interval(0.5)
		t.tween_property(_spineNpc, "modulate:a", 0.0, 0.3)
		t.tween_callback(func(): _spineNpc.visible = false)
	else:
		_spineNpc.visible = true
		_spineNpc.modulate.a = 0
		t.tween_property(_spineNpc, "modulate:a", 1.0, 0.2)


func doStart() -> void:
	state = STATE.BETTING
	(ui("imageStart") as Control).visible = false
	doActionShowTimer()
	(ui("btnBet") as Control).visible = true
	curGoldWin = 0
	LatCaModule.getInstance().updateFlagCanBet(true)
	LatCaModule.getInstance().checkUserAutoPlay()
	addGuide()
	showGuide(LatCaGuides.GuideBet)
	updateBetStatus()


## players who bet while I was not looking (joined mid-round) get their ball lit
func updateBetStatus() -> void:
	for d in LatCaModule.getInstance().getData().listPlayers:
		if not d:
			continue
		var p := getPlayer(d.getUserId())
		# not hasBet: updateListPlayers may have set it (a join / leave while dealing) without lighting the ball
		if p and d.isBet() and not p.isCardActive():
			doActionPlayerBetLatCa(d.getUserId())


## entered mid-round (bet phase nearly over, no startNewGame): whoever bet shows a lit ball at once
func syncBetPlayersCards() -> void:
	if isDealing():
		return
	for d in LatCaModule.getInstance().getData().listPlayers:
		if not d or d.userId <= 0 or not d.isBet():
			continue
		var p := getPlayer(d.userId)
		if p and p.visible and not p.isCardActive():
			p.forceActiveCard(getNextColorIndex())


func doActionResult() -> void:
	Sound.playSoundEffect(SoundEffects.bc_dat_de)
	_textEffect(ui("imageResult"), 0.15, 0.5, 0.15, 0.15, 0.5, 0.067, result)


func isDealing() -> bool:
	return state == STATE.DEAL_CARD


func startNewGame() -> void:
	state = STATE.DEAL_CARD
	if resultEffect:
		resultEffect = false
		resultOnlyUpdateGold()
	for p in listGuiLatCaPlayers:
		p.newGame()
	if guiLatCaUser:
		guiLatCaUser.newGame()
	hideBarGoldWin()
	(ui("btnBet") as Control).visible = false
	clearGoldBetting()
	dealCard()
	(ui("txtHint") as Control).visible = true


## deal to me first, then clockwise from my seat
func dealCard() -> void:
	indexDealCard = -1
	var p := listGuiLatCaPlayers
	_playersOrderedByDeal = [p[0], p[2], p[4], p[6], p[7], p[5], p[3], p[1]]
	setSpineNpcVisible(true)
	dealCardToUser()
	var t := create_tween()
	t.tween_interval(DEAL_INTERVAL)
	t.tween_callback(dealCardToNextPlayer)


func dealCardToNextPlayer() -> void:
	var i := indexDealCard + 1
	while i < _playersOrderedByDeal.size():
		if _playersOrderedByDeal[i].isReady():
			break
		i += 1
	if i >= _playersOrderedByDeal.size():
		onDealDone()
		return
	indexDealCard = i
	dealCardToPlayer(_playersOrderedByDeal[i])
	if i == _playersOrderedByDeal.size() - 1:
		onDealDone()
	else:
		var t := create_tween()
		t.tween_interval(DEAL_INTERVAL)
		t.tween_callback(dealCardToNextPlayer)


func onDealDone() -> void:
	doActionStart()


func latCaResult(cmd: LatCaModule.MG3ResultResponse) -> void:
	hideGuide(LatCaGuides.GuideBet)
	cmdResult = cmd
	resultEffect = true
	doActionResult()
	var winnerId := cmd.winID
	guiLatCaUser.hideDiadem()
	var iamWinner := winnerId == UserData.currentUserId
	var hasWinner := iamWinner
	guiLatCaUser.setIsWinner(iamWinner)
	for p in listGuiLatCaPlayers:
		p.hideDiadem()
		var w: bool = p.getPlayerId() == winnerId
		hasWinner = hasWinner or w
		p.setIsWinner(w)
	if not hasWinner and winnerId > 0:
		_logNoWinner(winnerId)


func resultOnlyUpdateGold() -> void:
	if cmdResult and isMe(cmdResult.winID) and guiLatCaUser:
		guiLatCaUser.curGold = cmdResult.gold
		guiLatCaUser.updateUserGold(guiLatCaUser.curGold)


func getWinID() -> int:
	return cmdResult.winID if cmdResult else -1


## "Lật nhà" done: every ball turns (mine can be peeked), the pot shown is what is left
func result() -> void:
	(ui("imageResult") as Control).visible = false
	numPlayer = 0
	numGoldWin = cmdResult.betWin
	if cmdResult.winID != UserData.currentUserId and _labelGoldWinValue:
		numGoldWin = _labelGoldWinValue
	for r in cmdResult.usersList:
		if isMe(r.userId):
			if r.card >= 0:
				numPlayer += 1
			guiLatCaUser.waitingOpenCard(2.0, r.card)
			guiLatCaUser.curGold = cmdResult.gold
			if r.card >= 0:
				showGuide(LatCaGuides.GuideShowCard)
		else:
			var p := getPlayer(r.userId)
			if p:
				# the result is the truth: a ball in it is shown and lit before opening, even when the client
				# missed the bet packet / the deal (entered while loading, mid-round...)
				if r.card >= 0:
					numPlayer += 1
					if not p.isCardActive():
						p.forceActiveCard(getNextColorIndex())
				p.toOpenCard(randf_range(0.3, 1.3), r.card)
	if numPlayer == 0:
		for p in listGuiLatCaPlayers:
			p.newGame()
		if guiLatCaUser:
			guiLatCaUser.hideCard()
		resultEffect = false


func showBarGoldWin() -> void:
	var n: Control = ui("nodeGoldWin")
	n.visible = true
	n.z_index = Z_GOLD_WIN_EFFECT
	n.scale = Vector2.ONE * 0.4
	if n.has_meta(&"tw"):
		(n.get_meta(&"tw") as Tween).kill()
	var t := n.create_tween()
	n.set_meta(&"tw", t)
	t.tween_property(n, "scale", Vector2.ONE * 1.4, 0.5)


func hideBarGoldWin() -> void:
	var n: Control = ui("nodeGoldWin")
	if n.has_meta(&"tw"):
		(n.get_meta(&"tw") as Tween).kill()
	n.visible = false


## the pot label counts up to gold in 0.8 s (0.03 s steps)
func effectUpdateGoldBet(gold: float) -> void:
	var dGold := gold - curGoldWin
	goldInEffect = curGoldWin
	curGoldWin = gold
	if _goldWinTimer:
		_goldWinTimer.queue_free()
		_goldWinTimer = null
	if dGold > 0:
		var nRepeat := 0.8 / 0.03
		stepGold = dGold / nRepeat
		_goldWinTimer = Timer.new()
		_goldWinTimer.wait_time = 0.8 / nRepeat
		add_child(_goldWinTimer)
		_goldWinTimer.timeout.connect(func():
			goldInEffect += stepGold
			if goldInEffect >= curGoldWin:
				goldInEffect = curGoldWin
				_setLabelGoldWin(ceilf(goldInEffect))
				_goldWinTimer.queue_free()
				_goldWinTimer = null
			else:
				_setLabelGoldWin(ceilf(goldInEffect)))
		_goldWinTimer.start()
	else:
		_setLabelGoldWin(gold)


func _setLabelGoldWin(n: float) -> void:
	_labelGoldWinValue = n
	var s := MeowUtils.numberToStringWithComma(n)
	(ui("labelGoldWinTop") as Label).text = s
	(ui("labelGoldWinBottom") as Label).text = s


func doActionUserBetLatCa(amount: float, nPlayer: int) -> void:
	if not guiLatCaUser:
		return
	if not (ui("nodeGoldWin") as Control).visible:
		showBarGoldWin()
	guiLatCaUser.betGold(amount)
	dealCardToUser(func(): guiLatCaUser.checkToActiveCard())
	doEffectBet(amount, guiLatCaUser.getPositionUserDiamondIcon())
	(ui("txtHint") as Control).visible = false
	calGoldWin(nPlayer)
	if guide:
		UserData.setNumberFromKey("guide_bet", DailyModule.getCurrentNumOfDays())
		hideGuide(LatCaGuides.GuideBet, true)


func dealCardToUser(callback: Callable = Callable()) -> void:
	if guiLatCaUser.hasBall():
		if callback.is_valid():
			callback.call()
		return
	playAnimNpcDealCard()
	guiLatCaUser.setColorId(getNextColorIndex())
	guiLatCaUser.animDealCard(0.2, GameUtils.getWinSize(self) * 0.5, callback)


func playAnimNpcDealCard() -> void:
	if _spineNpc:
		_spineNpc.get_animation_state().set_time_scale(2.5)
		_spineNpc.get_animation_state().set_animation("active", false, 0)


func doActionPlayerBetLatCa(playerId: int, amount: float = 0.0) -> void:
	var p := getPlayer(playerId)
	if p:
		doEffectBet(amount, p.getGoldPosition())
		p.setHasBet(true)
		dealCardToPlayer(p, func(): p.checkToActiveCard())
	calGoldWin()


func dealCardToPlayer(p: GuiLatCaPlayer, callback: Callable = Callable()) -> void:
	if not is_instance_valid(p):
		return
	if p.hasBall():
		if callback.is_valid():
			callback.call()
		return
	playAnimNpcDealCard()
	p.setColorId(getNextColorIndex())
	p.animDealCard(0.3, GameUtils.getWinSize(self) * 0.5, callback)


func playerLeaveRoom(playerId: int) -> void:
	if resultEffect:
		return
	var p := getPlayer(playerId)
	if p and p.hasBet():
		p.setHasBet(false)
		calGoldWin()


## pot = bettors x 95 % of my bet (all of it when I am alone)
func calGoldWin(nPlayer: int = -1) -> void:
	var count := 0
	if nPlayer > 0:
		count = nPlayer
	else:
		if guiLatCaUser.goldBetting > 0:
			count = 1
		for p in listGuiLatCaPlayers:
			if p.visible and p.hasBet():
				count += 1
	var gold := ceilf(count * 0.95 * guiLatCaUser.goldBetting)
	if count == 1 and guiLatCaUser.goldBetting > 0:
		gold = guiLatCaUser.goldBetting
	effectUpdateGoldBet(ceilf(gold))


## coins (coin_lie) fly from the bettor to the middle of the table (55 % of pnlRoot height, random spread)
func doEffectBet(amount: float, worldPos: Vector2) -> void:
	var n := 0
	if amount == 0:
		n = int(roundf(randf_range(1, MAX_GOLD_IN_EFFECT_BET)))
	else:
		n = mini(ceili(amount / 1000.0), MAX_GOLD_IN_EFFECT_BET)
	var layout: Control = ui("layoutGoldBet")
	var center := GameUtils.toLocal(layout, GameUtils.toWorld(_root(), Vector2(_root().size.x * 0.5, _root().size.y * 0.53)))
	center += Vector2(randf_range(-30, 30), -randf_range(-30, 30))
	var from := GameUtils.toLocal(layout, worldPos)
	for i in n:
		var g := Sprite2D.new()
		g.texture = ResMgr.getFrame("coin_lie.png")
		g.scale = Vector2.ONE * 0.85
		g.z_index = Z_GOLD_BET
		layout.add_child(g)
		g.position = from
		var t := g.create_tween()
		t.tween_property(g, "position", center + Vector2(randf_range(-70, 70), -randf_range(-50, 50)), 0.2)
		if i == n - 1:
			t.tween_callback(optGoldEffect)
		listBetGold.append(g)


func optGoldEffect() -> void:
	var need := listBetGold.size() - MAX_GOLD_IN_TABLE
	if need > 0:
		for i in need:
			if is_instance_valid(listBetGold[i]):
				listBetGold[i].queue_free()
		listBetGold = listBetGold.slice(need)


func clearGoldBetting() -> void:
	for g in listBetGold:
		if is_instance_valid(g):
			g.queue_free()
	listBetGold = []


## the coins fly one after another to the winner (1.5 s in all)
func doEffectWin(timeWait: float, posToWorld: Vector2) -> void:
	var moveTime := 0.35
	var step := (1.5 - moveTime) / maxf(listBetGold.size(), 1)
	var dt := 0.0
	numGoldWinMove = listBetGold.size()
	var layout: Control = ui("layoutGoldBet")
	var to := GameUtils.toLocal(layout, posToWorld)
	for g in listBetGold:
		if is_instance_valid(g):
			var t: Tween = g.create_tween()
			t.tween_interval(timeWait + dt)
			t.tween_property(g, "position", to, moveTime)
			t.tween_callback(goldWinMoveFinished)
			t.tween_property(g, "modulate:a", 0.0, 0.0)
			dt += step
	if listBetGold.is_empty():
		goldWinMoveFinished()


func goldWinMoveFinished() -> void:
	numGoldWinMove = maxi(numGoldWinMove - 1, 0)
	var per := numGoldWinMove / float(listBetGold.size()) if listBetGold.size() > 0 else 0.0
	_setLabelGoldWin(roundf(numGoldWin * per))
	if numGoldWinMove > 0:
		return
	if isMe(cmdResult.winID):
		if guiLatCaUser:
			guiLatCaUser.showWin(0.0, numGoldWin, onShowWinDone)
		randomSad()
	else:
		if guiLatCaUser:
			guiLatCaUser.updateExp()
		randomHappy()
		if guiLatCaUser.goldBetting > 0:
			Sound.playSoundEffect(SoundEffects.latca_lose)
		var nBet := 0
		for r in cmdResult.usersList:
			if r and r.card >= 0:
				nBet += 1
		if nBet > 1:
			var p := getPlayer(cmdResult.winID)
			if p:
				p.showDiadem()
		onShowWinDone()
	hideBarGoldWin()
	resultEffect = false
	if delayUpdateListPlayer:
		delayUpdateListPlayer = false
		LatCaModule.getInstance().updateListPlayersDelay()


func onShowWinDone() -> void:
	LatCaModule.getInstance().checkBeingCallToFreemodeRoom(true)


func useX2ExpItem(r: int, userId: int, expireTime: float) -> void:
	if userId == UserData.currentUserId:
		guiLatCaUser.useX2ExpItem(r, expireTime)


func deactivateX2ExpItem(userId: int) -> void:
	if userId == UserData.currentUserId:
		guiLatCaUser.getLevelBar().enableEffectUseItemX2Exp(false)


## app paused 20 s or more -> leave
func onGamePaused() -> void:
	_pausedAt = Time.get_ticks_msec()


func onGameResumed() -> void:
	if _pausedAt <= 0:
		return
	var dt := (Time.get_ticks_msec() - _pausedAt) / 1000.0
	_pausedAt = 0
	if dt >= 20 and not LatCaModule.getInstance().checkBeingCallToFreemodeRoom(true):
		LatCaModule.getInstance().leaveRoom(ScreenMgr.SCREEN_ID.LOBBY)
		LatCaModule.getInstance().sendMG3LeaveRequest()


func _logNoWinner(winnerId: int) -> void:
	push_warning("LATCA_TRACKING: Winner Not Found. winnerId=%d data=%s" % [winnerId, LatCaModule.getInstance().getData().getUserIds()])

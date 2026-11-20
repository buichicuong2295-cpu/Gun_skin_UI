## LobbyLayer — EARLY subset of src/game/menu/view/MenuLayer.js (LobbyLayer extends _ccs.MenuLayer), layout Ccs.MenuLayer
## Done: user name / id / level / gold from USER_INFO, background + mascot per map (_initBgr / _initMascot) and the
## map saga carousel (MenuMapSagaBehavior: drag / tap to rotate, Play joins the selected map).
## The rest of the lobby (events, offers, bottom-bar features, red dots, avatar...) is GĐ2.
class_name LobbyLayer
extends BaseNode

const ROOM_TYPE := RoomConstants.ROOM_TYPE

## LobbyLayer.resSexy / resNoSexy
static var resSexy := {
	"1": {"mascot": Res.spine_menu_NormalIslandSexy, "background": Res.background_menu_normal_island,
		"backgroundSpine": Res.spine_menu_NormalIslandSexyBackground, "backgroundMark": Res.background_menu_normal_mark},
	"2": {"mascot": Res.spine_menu_DongKyLan, "background": Res.background_menu_lion_cave,
		"backgroundMark": Res.background_menu_lion_cave_mark},
	"3": {"mascot": Res.spine_menu_DaoRua, "background": Res.background_menu_golden_turtle_island,
		"backgroundMark": Res.background_menu_golden_turtle_mark},
	"4": {"mascot": Res.spine_menu_HoThuySinh, "background": Res.background_menu_aquarium,
		"backgroundMark": Res.background_menu_aquarium_mark},
	"5": {"mascot": Res.spine_menu_LongCung, "background": Res.background_menu_dragon_palace,
		"backgroundMark": Res.background_menu_dragon_palace_mark},
}
static var resNoSexy := {
	"1": {"mascot": Res.spine_menu_NormalIsland, "background": Res.background_menu_normal_island},
	"2": {"mascot": Res.spine_menu_DongKyLanNoSexy, "background": Res.background_menu_lion_cave_no_sexy},
	"3": {"mascot": Res.spine_menu_DaoRuaNoSexy, "background": Res.background_menu_golden_turtle_island_no_sexy},
	"4": {"mascot": Res.spine_menu_HoThuySinhNoSexy, "background": Res.background_menu_aquarium_no_sexy},
	"5": {"mascot": Res.spine_menu_LongCungNoSexy, "background": Res.background_menu_dragon_palace_no_sexy},
}

# _initData
var _lockMainButtons := false
var _currentRoomType: int = ROOM_TYPE.NORMAL
var _mapBtns: Array = []  # MapSagaButton[]

# background (_initBgr)
var _background: TextureRect = null
var _backgroundAnim: TextureRect = null
var _backgroundSpine: Node2D = null
var _backgroundMark: TextureRect = null
var _mascot: Node2D = null

# MenuMapSagaBehavior
var _layoutMap: Control = null
var _mapIds: Array = []
var _mapPos: Array = []
var _mapAngleDistance := 0.0
var _mapXDistance := 0.0
var _firstAngle := 0.0
var _lastAngle := 0.0
var _currentMapId: int = -1  # JS undefined until _initMapSaga
var _isChangingMap := false
var _destinateRotation := 0.0
var _mapTween: Tween = null
var _trackingTouchId = null
var _beganTouchTime := 0.0
var _startTouchPos := Vector2.ZERO
var _beganTouchPos := Vector2.ZERO
var _endTouchPos := Vector2.ZERO
var _beganRotation := 0.0
var _beganMapId := 0
var _deltaMoveX := 0.0
var _cacheMapId := 0
var _touchEnabled := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.MenuLayer)
	name = "LobbyLayer"
	_localize()
	LobbyModule.getInstance().addDelegate(self)
	_initBgr()
	_initMapSaga()
	_initAvatar()
	_initWheel()
	_initStreakIcon()
	_initExtendInfo()
	_initAssistant()
	_initMedalTip()
	_checkPlayingTime()
	refresh()
	_addBroadcastLayer()
	EventBus.addListenerToNode(self, MailConstants.EVENT_REFRESH_RED_DOT, func(_v): refreshReddotInbox())
	refreshReddotInbox()
	EventBus.addListenerToNode(self, QuestConstants.EVENT_UPDATE_REDDOT, func(_v): refreshRedDotQuest())
	refreshRedDotQuest()
	refreshReddotInventory()
	EventBus.addListenerToNode(self, MedalShopModule.EVENT_INFO_UPDATED, func(_v):
		refreshRedDotMedalShop()
		checkAndAddIconMedalShopSale())
	EventBus.addListenerToNode(self, DailyModule.EVENT_REFRESH_RED_DOT, func(_v): refreshRedDotMedalShop())
	refreshRedDotMedalShop()
	EventBus.addListenerToNode(self, AvatarModule.EVENT_MY_AVATAR_CHANGED, func(url): setAvatar(url))
	EventBus.addListenerToNode(self, FriendModule.EVENT_REFRESH_RED_DOT, func(_v): refreshReddotFriend())
	refreshReddotFriend()
	_checkAndAddFriendMenu()  # onEnter (invite friend session)
	# MenuLayer.checkMascotClamReminder: a clam left unopened for 10 min
	get_tree().create_timer(0.3).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			MascotClamReminder.check(self))
	EventBus.addListenerToNode(self, CustomEvent.REBORN_UPDATE_INFO, func(_v): _onRebornResponse())
	EventBus.addListenerToNode(self, CustomEvent.ACHIEVEMENT_UPDATE_INFO, func(_v): refreshRedDotAvatar())
	EventBus.addListenerToNode(self, PersonalRecordNetworkHandler.EVENT_INFO_UPDATED, func(_v): refreshRedDotAvatar())
	EventBus.addListenerToNode(self, PersonalRecordNetworkHandler.EVENT_INFO_UPDATED + "_SEEN", func(_v): refreshRedDotAvatar())
	refreshRedDotAvatar()
	# EndlessBossNetworkHandler general info -> LobbyScene.refreshRedDotMiniGame
	EventBus.addListenerToNode(self, EndlessBossManager.EV_INFO, func(_v): refreshRedDotMiniGame())
	_initEventMenu()  # event session: lobby event / feature menus (MenuLayer._initEventMenu / _initFeatureMenu)
	_initFeatureMenu()
	_initGuildButton()  # guild session: the bottom bar's guild button (re-tried when the guild connects)
	EventBus.addListenerToNode(self, GuildConstants.EVENT_KEY.GUILD_CONNECTED, func(_v): onGuildConnected())
	_onEnterTransitionDidFinishEvents.call_deferred()


func _localize() -> void:
	Utility.reloadImageTexture(ui("_titleWheel"), "title_may_quay.png")
	Utility.reloadImageTexture(ui("_titleMinigame"), "title_minigame.png")


func _exit_tree() -> void:
	LobbyModule.getInstance().removeDelegate(self)
	_rankingCommonInfoListener = false
	OfferNetworkManager.getInstance().removeDelegate(self)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnPlay"):
		_onBtnPlayClicked()
	elif sender == ui("_btnSetting"):
		onBtnSettingClicked()
	elif sender == ui("_btnMail"):
		onBtnMailboxClicked()
	elif sender == ui("_btnQuest"):
		onBtnQuestClicked()
	elif sender == ui("_btnInventory"):
		onBtnInventoryClicked()
	elif sender == ui("_btnMedalShop"):
		onBtnMedalShopClicked()
	elif sender == ui("_btnInfo") or sender == ui("_btnInfo1"):
		onBtnInfoClicked()
	elif sender == ui("_btnFriend"):
		checkBtnFriendClicked()
	elif sender == ui("_btnMinigame"):
		MiniGameManager.getInstance().onBtnMiniGameClicked()
		refreshRedDotMiniGame()
	elif sender == ui("_btnWheel"):
		onBtnWheelClicked()
	elif sender == ui("_btnEarnGold") or sender == ui("_btnEarnGoldHide"):
		onBtnBuyGoldClicked()
	elif sender == ui("_btnEarnDiamond") or sender == ui("_btnEarnDiamondHide"):
		onBtnBuyGemClicked()
	elif sender is BaseButton and not _isMapSagaButton(sender):
		PopupManager.showPopupUnavailable()


## onBtnWheelClicked: the pinball (opens on the enter answer), or maintenance
func onBtnWheelClicked() -> void:
	if SystemModule.isOn("USE_WHEEL"):
		WheelNetworkHandler.getInstance().sendWheelEnterRequest()
		removeTips(ui("_btnWheel"))
	else:
		PopupManager.inform(Localization.text("noti_maintaining"), "emo_16.png")  # showPopupMaintaining


# ──────────────────────── Wheel / pinball (MenuLayer) ────────────────────────

var _txtWheelX: Label = null
var _tip: NotificationItem = null
var _arrow: Node2D = null


## _initEventListeners: the wheel image opens the pinball too
func _initWheel() -> void:
	GameUtils.initPressableWidget(ui("_imgWheel"), onBtnWheelClicked, false)


## checkUnlockFeature: the wheel / mini-game panels show once their feature is unlocked
func checkUnlockFeature() -> void:
	var d := UnlockFeatureData.getInstance()
	ui("_imgWheel").visible = d.isFeatureUnlocked(UnlockFeatureData.FEATURE_ID.WHEEL)
	ui("_imgMinigame").visible = d.isFeatureUnlocked(UnlockFeatureData.FEATURE_ID.MINIGAME)


## _syncWheelX: "X<gems per shot>" on the wheel when the pinball plays several at once and I can afford a shot
func _syncWheelX() -> void:
	var data := LobbyModule.getInstance().getData()
	var me := LobbyModule.getInstance().getMyUserInfo()
	var x := int(data.get("evtWheelTicket", 0))
	var show := x > 1 and float(me.get("ticket", 0)) >= float(data.get("WheelTicket", 0)) 		and float(me.get("gold", 0)) >= float(data.get("WheelGold", 0))
	if not show:
		if _txtWheelX and is_instance_valid(_txtWheelX):
			_txtWheelX.queue_free()
		_txtWheelX = null
		return
	var img: Control = ui("_imgWheel")
	if _txtWheelX == null or not is_instance_valid(_txtWheelX):
		_txtWheelX = Utility.createText("", 40)  # Utility.createUTLabel (default font)
		_txtWheelX.name = "textWheelX"
		var ls := Utility._settings(_txtWheelX)
		ls.font_color = Color8(245, 240, 150)
		ls.outline_color = Color("#D85F17")
		ls.outline_size = 8
		CCZOrder.addChild(img, _txtWheelX, 1)  # sibling order, not z_index (z_index would rise over scenes / popups)
	_txtWheelX.text = "X" + str(x)
	_txtWheelX.reset_size()
	# setPosition(width * 0.8, height * 0.6), anchor (0.5, 0.5), Cocos y up
	_txtWheelX.position = Vector2(img.size.x * 0.8, img.size.y * 0.4) - _txtWheelX.size * 0.5


## checkPlayTipsPinball: once per user, a tip + a hand on the wheel when gold is low (<= 1000) and I have gems
func checkPlayTipsPinball() -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	if not UnlockFeatureData.getInstance().isFeatureUnlocked(UnlockFeatureData.FEATURE_ID.WHEEL) 			or float(me.get("gold", 0)) > 1000 or float(me.get("ticket", 0)) <= 0:
		return
	var key := str(me.get("userId", 0)) + "_tips_pinball"  # UserInfo.createKeyForSaveData
	if UserData.getBoolFromKey(key, false):
		return
	_addFuncToQueue(func():
		UserData.setBoolFromKey(key, true)
		playTipsPinball(), true)


func playTipsPinball() -> void:
	if _tip == null or not is_instance_valid(_tip):
		addTip()
		addArrow(ui("_btnWheel"), Vector2(50, 50), -50)
	showTip()


## addTip: a message-only toast "play <pinball> to get gold", 15 s
func addTip() -> void:
	_tip = NotificationItem.new()
	_tip.setContentSize(Vector2(360, 70))
	_tip.setMessageFontSize(25)
	_tip.setNameFontSize(20)
	_tip.setMargin(15)
	_tip.setLifeTime(15)
	_tip.visible = false
	_tip.setType(NotificationItem.TYPE_MESSAGE_ONLY)
	var featureName := Localization.text("txt_title_diamond_slot")  # FeatureConfig[WHEEL].name
	_tip.setMessage(Localization.text("TXT_TIPS_PLAY_PINBALL").replace("%s", featureName))
	_tip.adjustSize()
	_tip.name = "tip"
	_tip.z_index = 100
	add_child(_tip)


func showTip() -> void:
	_tip.position = size * 0.5 - _tip.pivot_offset
	_tip.visible = true
	_tip.modulate.a = 0
	_tip.scale = Vector2.ONE * 0.75
	var t := _tip.create_tween()
	t.tween_property(_tip, "modulate:a", 1.0, 0.1)
	t.parallel().tween_property(_tip, "scale", Vector2.ONE * 1.1, 0.2)
	t.tween_property(_tip, "scale", Vector2.ONE, 0.2)
	t.tween_interval(_tip.getLifeTime())
	t.tween_property(_tip, "modulate:a", 0.0, 0.2)
	t.parallel().tween_property(_tip, "scale", Vector2.ONE * 1.1, 0.2)
	t.tween_callback(func():
		if _arrow and is_instance_valid(_arrow):
			removeTips())


## addArrow(desNode, dpos, rotation): AnimationUtils.createHandTips("room_guideline.png", "tut_high_light.png") on the node,
## the hand at 0.8, anchor (0.25, 0.5), rotated
func addArrow(desNode: Control, dpos: Vector2, rot: float) -> void:
	if _arrow and is_instance_valid(_arrow):
		_arrow.queue_free()
	var n := Node2D.new()
	n.name = "_arrow"
	n.z_index = 100
	add_child(n)
	n.position = get_global_transform_with_canvas().affine_inverse() * (desNode.get_global_transform_with_canvas() * (desNode.size * 0.5))
	n.set_meta(&"desNode", desNode)
	var glow := Sprite2D.new()
	glow.texture = ResMgr.getFrame("tut_high_light.png")
	glow.scale = Vector2.ZERO
	n.add_child(glow)
	var gt := glow.create_tween().set_loops()
	gt.tween_interval(0.5)
	gt.tween_callback(func():
		glow.scale = Vector2.ZERO
		glow.modulate.a = 1.0)
	gt.tween_property(glow, "scale", Vector2.ONE, 0.5)
	gt.parallel().tween_property(glow, "modulate:a", 0.0, 0.5)
	var hand := Sprite2D.new()
	hand.name = "hand"
	hand.texture = ResMgr.getFrame("room_guideline.png")
	hand.centered = false
	if hand.texture:
		var sz := hand.texture.get_size()
		hand.offset = Vector2(-0.25 * sz.x, -0.5 * sz.y)
	hand.scale = Vector2.ONE * 0.8
	hand.rotation_degrees = rot
	var d := Vector2(dpos.x, -dpos.y)
	hand.position = d
	n.add_child(hand)
	var ht := hand.create_tween().set_loops()
	ht.tween_property(hand, "position", Vector2.ZERO, 0.5)
	ht.tween_property(hand, "position", d, 0.5)
	n.scale = Vector2.ZERO
	n.create_tween().tween_property(n, "scale", Vector2.ONE, 0.15)
	_arrow = n


## removeTips(fromDesNode): only the arrow of that node (any when null)
func removeTips(fromDesNode: Control = null) -> void:
	if fromDesNode and _arrow and is_instance_valid(_arrow) and (_arrow.get_meta(&"desNode") if _arrow.has_meta(&"desNode") else null) != fromDesNode:
		return
	if _tip and is_instance_valid(_tip):
		_tip.queue_free()
	_tip = null
	if _arrow and is_instance_valid(_arrow):
		_arrow.queue_free()
	_arrow = null


# ──────────────────────── Streak icon, medal shop sale stamp, music (MenuLayer) ────────────────────────

var _streakIcon: StreakFireIcon = null


## _initExtendInfo: the membership / VIP tags under my name (0.9, at (68, 0.87 h) of _layoutUserExtendInfo, y up)
var _extendInfo: UserNodeInfo = null
var _medalTip: GuiCallOut = null


## _initMedalTip: hold the shell counter = what shells are for (a callout under it)
func _initMedalTip() -> void:
	var icon: Control = ui("_imgIconShell")
	_medalTip = GuiCallOut.create(Localization.text("txt_medal_tip"), GuiCallOut.TYPE_BOT_LEFT)
	_medalTip.setFontSize(18)
	_medalTip.setFrameOpacity(255)
	_medalTip.visible = false
	_medalTip.name = "_medalTip"
	_medalTip.z_index = 20
	add_child(_medalTip)
	var frame: Control = ui("_imgFrameShell")
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.gui_input.connect(func(e: InputEvent):
		if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			return
		if e.pressed:
			_medalTip.position = get_global_transform_with_canvas().affine_inverse() * (icon.get_global_transform_with_canvas() * (icon.size * 0.5))
			showMedalTip()
			Sound.playSoundEffect(SoundEffects.button_click)
		else:
			hideMedalTip())


func showMedalTip() -> void:
	_medalTip.show_callout()


func hideMedalTip() -> void:
	if _medalTip.visible:
		_medalTip.hide_callout()


## _checkPlayingTime: over today's allowed playing time (PROFILE_DAILY_ONLINE) -> the limit popup, OK ends the game
func _checkPlayingTime() -> void:
	var d := LobbyModule.getInstance().getData()
	var limit := float(d.get("limitTime", 0))
	if limit <= 0:
		return
	var dmin := (Time.get_ticks_msec() - float(d.get("timeServerResponse", 0))) / 60000.0
	if dmin + float(d.get("onlineTime", 0)) >= limit:
		showPopupLimitPlayingTime()


func showPopupLimitPlayingTime() -> void:
	var popup := PopupManager.inform(Localization.text("TXT_LIMIT_PLAYING_TIME"), "emo_2.png", func(): get_tree().quit())
	if popup:
		popup.name = "popup_limit_playingTime"


func _initExtendInfo() -> void:
	var layout: Control = ui("_layoutUserExtendInfo")
	_extendInfo = UserNodeInfo.create()
	_extendInfo.scale = Vector2.ONE * 0.9
	layout.add_child(_extendInfo)  # last child: above the user panel (no z_index: popups must cover it)
	var h := layout.offset_bottom - layout.offset_top
	_extendInfo.position = Vector2(68, h * (1 - 0.87))


func getExtendInfo() -> UserNodeInfo:
	return _extendInfo


## _initAssistant: the helper pet (level <= 100, not reborn) at (0.75, 0.5) of the screen; tap = the fish guide
var _assistant: Assistant = null


func _initAssistant() -> void:
	if _assistant:
		return
	var me := LobbyModule.getInstance().getMyUserInfo()
	if int(me.get("level", 0)) > 100 or int(me.get("levelReborn", 0)) > 0:
		return
	_assistant = Assistant.create()
	add_child(_assistant)
	_assistant.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var win := get_viewport_rect().size if is_inside_tree() else Vector2(640, 1136)
	_assistant.position = Vector2(win.x * 0.75, win.y * 0.5)


func getAssistant() -> Assistant:
	return _assistant


## the layout's _streakIcon is a bare StreakFireIcon.tscn: a real StreakFireIcon takes its place; tap = the streak calendar
func _initStreakIcon() -> void:
	var holder := ui("_streakIcon") as Control
	if holder == null:
		return
	holder.visible = false
	_streakIcon = StreakFireIcon.create()
	_streakIcon.name = "streakFireIcon"
	holder.get_parent().add_child(_streakIcon)
	for k in ["anchor_left", "anchor_right", "anchor_top", "anchor_bottom", "offset_left", "offset_right", "offset_top",
			"offset_bottom", "scale"]:
		_streakIcon.set(k, holder.get(k))
	_streakIcon.setPressedCallback(func(_icon): onStreakIconClicked())
	EventBus.addListenerToNode(_streakIcon, CustomEvent.STREAK_UPDATE_DAY, func(day = null): _streakIcon.setNumber(int(day if day != null else 0)))


## _initStreak: my streak day count on the fire
func _initStreak() -> void:
	if _streakIcon:
		_streakIcon.setNumber(StreakManager.getInstance().getData().getCurrentStreak())


func onStreakIconClicked() -> void:
	StreakManager.getInstance().showView(self)


func playMusic() -> void:
	Sound.playMusic(SoundEffects.soundMusic_bgm_lobby_1, true)


func clearMedalShopHotDeal() -> void:
	var img := ui("_btnMedalShop").get_node_or_null("imgHotDealMedalShop")
	if img:
		img.queue_free()
		img.name = "imgHotDealMedalShop_old"


## checkAndAddIconMedalShopSale: a red "-x%" stamp bouncing on the medal shop button while a hot deal runs
func checkAndAddIconMedalShopSale() -> void:
	clearMedalShopHotDeal()
	var bestDeal := MedalShopData.getInstance().getBestHotDeal()
	if bestDeal == null:
		return
	var btn: Control = ui("_btnMedalShop")
	var img := TextureRect.new()
	img.name = "imgHotDealMedalShop"
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.texture = ResMgr.getFrame("stamp_red.png")
	if img.texture:
		img.size = img.texture.get_size()
	img.pivot_offset = img.size * 0.5
	btn.add_child(img)
	# setPosition(width * 0.88, height * 0.85) Cocos y up, anchor (0.5, 0.5); rotated 7
	var base := Vector2(btn.size.x * 0.88, btn.size.y * 0.15) - img.pivot_offset
	img.position = base
	img.rotation_degrees = 7
	# LobbyAction.getActionButtonScale(0.04, 0.006) + getActionButtonMove(3)
	var ts := img.create_tween().set_loops()
	ts.tween_interval(17 / 30.0)
	ts.tween_property(img, "scale", Vector2(1.04, 0.96), 5 / 30.0)
	ts.tween_property(img, "scale", Vector2(0.994, 1.006), 13 / 30.0)
	ts.tween_property(img, "scale", Vector2.ONE, 15 / 30.0)
	var tm := img.create_tween().set_loops()
	tm.tween_property(img, "position:y", base.y - 3, 22 / 30.0)
	tm.tween_property(img, "position:y", base.y, 28 / 30.0)
	var txt := Utility.createText("-" + str(bestDeal.getDiscountPercent()) + "%", 25)
	txt.rotation_degrees = 2
	var ls := Utility._settings(txt)
	ls.outline_color = Color("#C1013E")
	ls.outline_size = 4
	img.add_child(txt)
	txt.reset_size()
	txt.pivot_offset = txt.size * 0.5
	txt.position = Vector2(img.size.x * 0.5, img.size.y * 0.45) - txt.size * 0.5
	var remainTime := bestDeal.getEndTime() - TimeUtil.now()
	if remainTime > 0 and remainTime < 60 * 5:
		get_tree().create_timer(remainTime).timeout.connect(func():
			if is_instance_valid(self) and is_inside_tree():
				checkAndAddIconMedalShopSale())


# ──────────────────────── Items / achievements back from the room (MenuLayer checkItemCollected / checkAchievedAchievement) ────────────────────────

## items: [{id, amount}] collected in the room: each (not gold, not card chests; exp / ranking points only > 10000)
## bursts from the play button and flies to its button, one after another
func checkItemCollected(items: Array) -> void:
	var delay := 0.0
	var fromPos := GameUtils.getWorldPosition(ui("_imgPlay"))
	for item in items:
		if item == null:
			continue
		var itemID := int(item.get("id", 0))
		var itemAmount := float(item.get("amount", 0))
		var IID := ItemConstants.ITEM_ID
		var canCollect := ItemsManager.getInstance().getItemCategory(itemID) != ItemConstants.CATEGORY.CARD_CHEST 			and itemID != IID.GOLD and itemAmount > 0
		if itemID in [IID.RANKING_POINT, IID.EXP, IID.EXP_BONUS]:
			canCollect = itemAmount > 10000
		if canCollect:
			var des := _getItemDesNode(itemID)
			if des:
				GameUtils.collectItem(itemID, itemAmount, fromPos, des, self, delay)
			delay += maxf(minf(itemAmount, 50) / 50.0 * 1.6, 0.5)


## _getItemDesNode: where an item flies (currencies, the event of a token, else the inventory)
func _getItemDesNode(itemID: int) -> CanvasItem:
	var IID := ItemConstants.ITEM_ID
	var EID := EventConstant.EVENT_ID
	var eventOf := {IID.EVT04_TOKEN: EID.EVENT_04, IID.EVENT_21_TOKEN: EID.EVENT_21,
		IID.EVENT_27_TOKEN: EID.EVENT_27, IID.EVENT_32_TOKEN: EID.EVENT_27, IID.EVENT_28_TOKEN: EID.EVENT_28,
		IID.EVENT_37_TOKEN: EID.EVENT_37, IID.EVENT_35_TOKEN: EID.EVENT_35, IID.EVENT_30_TOKEN: EID.EVENT_30, IID.EVENT_33_TOKEN: EID.EVENT_33,
		IID.EVENT_36_TOKEN: EID.EVENT_36}
	var inventory: CanvasItem = ui("_btnInventory")
	match itemID:
		IID.GOLD:
			return ui("_imgIconGold")
		IID.GEM:
			return ui("_imgIconDiamond")
		IID.MEDAL:
			return ui("_imgIconShell")
		IID.EXP, IID.RANKING_POINT, IID.EXP_BONUS:
			return _getRankingIcon()
		IID.EVENT16_FRUIT_BASKET:
			return ui("_btnMail")
		IID.ENDLESS_BOSS_FLAME, IID.ENDLESS_BOSS_PEARL, IID.ENDLESS_BOSS_ENERGY, IID.NOC_INDEX_CANDLE:
			return ui("_btnMinigame")
		IID.MEMBER_SHIP_TOKEN:
			var m = _extendInfo.get_node_or_null("MemberShipIcon") if _extendInfo else null
			return m.getIconNode() if m else inventory
		IID.GUILD_LEAGUE_SCORE:
			return _btnGuild if _btnGuild and is_instance_valid(_btnGuild) else inventory
	if eventOf.has(itemID):
		var n = _eventMenu.getEventItem(eventOf[itemID]) if _eventMenu else null
		return n if n else inventory
	return inventory


## checkExpMinigameGained: the ranking points won in the mini-games fly from the mini-game button
func checkExpMinigameGained() -> void:
	var em := ExpMinigameDataModule.getInstance()
	var M := MiniGameConstants.MINIGAME_ID
	var exp := 0.0
	for id in [M.DICE_GAME_GEM, M.DICE_GAME_GOLD, M.FLIP_FISH, M.BINGO, M.SLOT_THREE]:
		exp += em.getSessionExp(id, true)
	if exp > 0:
		var itemId := ItemConstants.ITEM_ID.RANKING_POINT
		var des := _getItemDesNode(itemId)
		if des:
			GameUtils.collectItem(itemId, exp, GameUtils.getWorldPosition(ui("_btnMinigame")), des, self, 0)


## achievements finished in the room: each icon rises from the play button then flies (shrinking) into my avatar,
## which pulses
func checkAchievedAchievement(achievements: Array) -> void:
	if achievements.is_empty():
		return
	var fromPos := _centreOf(ui("_imgPlay"))
	var nodeDes: Control = ui("_imgAvatar")
	var toPos := _centreOf(nodeDes)
	var currentScale := nodeDes.scale
	for i in achievements.size():
		var a := GuiResultEndGame.AchieveItem.new(achievements[i])
		a.onlyIcon()
		a.z_index = 50
		add_child(a)
		a.position = fromPos
		var t := a.create_tween()
		t.tween_interval(i * 0.1)
		t.tween_property(a, "position", fromPos - Vector2(0, 50), 0.3)
		t.tween_property(a, "position", toPos, 0.7)
		t.parallel().tween_property(a, "scale", Vector2.ONE * 0.5, 0.7)
		t.tween_callback(func():
			nodeDes.pivot_offset = nodeDes.size * 0.5
			var p := nodeDes.create_tween()
			p.tween_property(nodeDes, "scale", currentScale * 1.2, 0.2)
			p.tween_property(nodeDes, "scale", currentScale, 0.2))
		t.tween_callback(a.queue_free)


## a node's centre in this layer's coordinates
func _centreOf(n: Control) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * (n.get_global_transform_with_canvas() * (n.size * 0.5))


# ──────────────────────── Lobby popup queue (MenuLayer checkPopups / _addFuncToQueue / _checkFuncsQueue) ────────────────────────
# Each queued popup calls _checkFuncsQueue when it closes, so they come one after another. At most N_AUTO_POPUP counted
# entries (skipCnt ones are not counted). The first lobby enter after login runs the full list (checkPopups), later
# enters only the feature unlock / streak up / coupon / pinball tip ones (_processCheckPopups).

const N_AUTO_POPUP := 5  # GAME_CONFIG.N_AUTO_POPUP
const POPUP_ID := {OFFER = 1, EVT25 = 11, EVT_ZLP_1 = 15, EVT_ZLP_2 = 16, CHECKIN = 18, RECOMMEND_UPDATE = 19,
	OFFER_FIRST_PAY = 23, CHANGELOG = 25, POPUP_EVENT = "POPUP_EVENT",
	GUILD_INTRODUCTION = 20, GUILD_CHANGE_POSITION = 21, GUILD_CLAIM_REWARD = 22}  # CONSTANTS.POPUP_ID

var _funcsQueue: Array = []  # Callable
var _funcQueueCnt := 0


func _addFuncToQueue(f: Callable, skipCnt: bool = false) -> void:
	if skipCnt:
		_funcsQueue.append(f)
		return
	if f.is_valid() and _funcQueueCnt < N_AUTO_POPUP:
		_funcQueueCnt += 1
		_funcsQueue.append(f)


func _checkFuncsQueue() -> void:
	if not is_instance_valid(self) or not is_inside_tree() or _funcsQueue.is_empty():
		return
	var f: Callable = _funcsQueue.pop_front()
	if f.is_valid():
		f.call()


func getFuncsQueue() -> Array:
	return _funcsQueue


func _processCheckPopups() -> void:
	if int(LobbyModule.getInstance().getData().get("timesEnterMenu", 0)) <= 0:  # isFirstTimeEnterMenu
		var key := str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)) + "_playFeatureUnlockForNewUser"
		if int(UserData.getNumberFromKey(key, 0)) != 1:
			checkPopups()
			return
	_checkFeatureUnlocked()
	_checkStreakUpPopup()
	checkPopupClaimCoupon()
	_checkSessionEndOfferPopup()
	checkPlayTipsPinball()
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			checkPopupSecondVN())


## checkPopups: the first enter after login (0.5 s after the lobby shows)
## TODO(GĐ4): offers /
## first pay offer (offer session)
func checkPopups() -> void:
	get_tree().create_timer(0.5).timeout.connect(func():
		if not is_instance_valid(self) or not is_inside_tree():
			return
		_checkRecommendUpdatePopup()
		_checkEventZLPPopup()
		_checkWarningPopup()
		_checkChangelogPopup()
		_checkShowReplaceItemsPopup()
		_checkLobbyPopups()  # (offer / first pay / events / event25 / guild introduction left the queue)
		_checkCheckInPopup()
		_checkGuildChangePositionPopup()
		_checkExpiredItems()
		_checkExpiredVipCoupon()
		_checkGuildClaimRewardPopup()
		_checkNotifyPersonalRecord()
		checkPopupClaimCoupon()
		_checkFeatureUnlocked()
		_checkFuncsQueue()
		ReplaceItemsManager.getInstance().showPendingExchange())  # LobbyModule.runListLazyFunc


## checkPopupSecondVN: the membership extend popup (end of the month, twice a day) comes first; as the JS it does
## not go on with the queue
func checkPopupSecondVN() -> void:
	if MemberShipModule.getInstance().canShowExtendPopup():
		MemberShipExtendPopup.showPopup()
		return
	_checkFuncsQueue()


## _checkEventZLPPopup: the ZLP sale banner (level 50+ or reborn, offer running, at most 2 a day)
func _checkEventZLPPopup() -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	if int(me.get("level", 0)) < 50 and int(me.get("levelReborn", 0)) < 1:
		return
	if ShopModule.getInstance().getZlpOfferExpiredTime() - TimeUtil.now() <= 0:
		return
	var isShow := int(UserData.getNumberFromKey("ZLP_Popup", 0)) == ShopModule.getCurrentNumOfDays()
	if isShow and int(UserData.getNumberFromKey("ZLP_Popup_Count", 0)) == 2:
		return
	if SystemModule.isOn("USE_EVENT_ZALOPAY"):
		_addFuncToQueue(_popupEventZLP)


func _popupEventZLP() -> void:
	var type := _ZLPOfferType()
	if type < 0:
		_checkFuncsQueue()
		return
	PopupManager.markPopup(POPUP_ID.EVT_ZLP_1 if type == EventZLPBanner.TYPE.SALE_90 else POPUP_ID.EVT_ZLP_2)
	if ShopModule.getInstance().showEventZLPBanner(_checkFuncsQueue, type) == null:
		_checkFuncsQueue()


## the ZLP sale running: first pay (-90%) before repay (-50%), -1 when none
func _ZLPOfferType() -> int:
	var sm := ShopModule.getInstance()
	if sm.getZLPPromoFirstPay().size() > 0 and SystemModule.isOn("USE_EVENT_ZALOPAY_1ST"):
		return EventZLPBanner.TYPE.SALE_90
	if sm.getZLPPromoRePay().size() > 0 and SystemModule.isOn("USE_EVENT_ZALOPAY_RE"):
		return EventZLPBanner.TYPE.SALE_50
	return -1


## refreshOfferZLP (ShopModule after ZLP_PROMOTION): the ZLP sale icon in the offer column 1
func refreshOfferZLP() -> void:
	var col: Control = ui("_layoutOffer1")
	for n in ["ZLPOfferFisrtPayIcon", "ZLPOfferRepayIcon"]:
		var old := col.get_node_or_null(n)
		if old:
			old.queue_free()
			old.name = n + "_old"
	_initOffersZLP()


func _initOffersZLP() -> void:
	if not SystemModule.isOn("USE_EVENT_ZALOPAY") or ShopModule.getInstance().getZlpOfferExpiredTime() - TimeUtil.now() <= 0:
		return
	var type := _ZLPOfferType()
	if type < 0:
		return
	var nodeName := "ZLPOfferFisrtPayIcon" if type == EventZLPBanner.TYPE.SALE_90 else "ZLPOfferRepayIcon"
	var col: Control = ui("_layoutOffer1")
	if col.get_node_or_null(nodeName):
		return
	var icon := EventZLPBanner.ZLPOfferIcon.create(type)
	icon.name = nodeName
	col.add_child(icon)
	_layoutZLPOfferIcon()


## the ZLP icon goes last in the offer column 1 (under the offer icons)
func _layoutZLPOfferIcon() -> void:
	var col: Control = ui("_layoutOffer1")
	var top := 10.0
	if col.get_node_or_null("_iconRanking"):
		top += RankingIcon.SIZE.y + 10
	if _offerIconContainer:
		top = _offerIconContainer.position.y + _offerIconContainer.getHeight() * _offerIconContainer.scale.y + 20
	var w := col.size.x if col.size.x > 0 else 100.0
	for n in ["ZLPOfferFisrtPayIcon", "ZLPOfferRepayIcon"]:
		var icon := col.get_node_or_null(n) as Control
		if icon:
			icon.position = Vector2(w * 0.5, top + EventZLPBanner.ZLPOfferIcon.SIZE.y * 0.5)


## _checkWarningPopup: the server's warning (REFUND_WARNING) once, titled "warning"
func _checkWarningPopup() -> void:
	if str(LobbyModule.getInstance().getData().get("warningMessage", "")) == "":
		return
	_addFuncToQueue(func():
		var data := LobbyModule.getInstance().getData()
		var message := str(data.get("warningMessage", ""))
		data["warningMessage"] = ""
		var popup := PopupInstruction.showPopup(message)
		if popup:
			popup.setTitle(Localization.text("txt_warning"))
			popup.setHideCallback(_checkFuncsQueue)
		else:
			_checkFuncsQueue())


## _checkShowReplaceItemsPopup: items the server replaced (old -> new), once
func _checkShowReplaceItemsPopup() -> void:
	if ReplaceItemsManager.getInstance().canPopup():
		_addFuncToQueue(func():
			if ReplaceItemsPopup.showPopup(self, _checkFuncsQueue) == null:
				_checkFuncsQueue())


func _checkChangelogPopup() -> void:
	if MailData.getInstance().hasChangelogReddot() and PopupManager.canPopup(POPUP_ID.CHANGELOG):
		_addFuncToQueue(func():
			PopupManager.markPopup(POPUP_ID.CHANGELOG)
			MailModule.getInstance().showChangelogPopup(_checkFuncsQueue))


## _checkLobbyPopups: the lobby popups are server-driven — PopupRuleManager's lobbyIds (priority order; VIP already
## filtered by the server) up to lobbyShowCnt; an id not available now (piggy bank event over) is skipped; "queued"
## = the queue grew. No ids (no answer yet) -> no lobby popup this session.
func _checkLobbyPopups() -> void:
	PopupRuleManager.resetLobbyPopupIndex()
	var ids := PopupRuleManager.getLobbyPopupIds()
	var maxCnt := PopupRuleManager.getLobbyShowCnt()
	var shownCnt := 0
	var LID := ProtoEnum.popup.LobbyPopupID
	for id in ids:
		if shownCnt >= maxCnt:
			break
		var before := _funcsQueue.size()
		match int(id):
			LID.LOBBY_PIGGY_BANK:
				_checkLobbyPiggyBank()
			LID.LOBBY_OFFER:
				_checkOfferPopup()
			LID.LOBBY_VIP:
				_checkLobbyVip()
		if _funcsQueue.size() > before:
			shownCnt += 1


## the piggy bank (Event15) after its shop info (SHOP_FISHY_BANK)
func _checkLobbyPiggyBank() -> void:
	if not Event15Data.getInstance().isAvailable():
		return
	_addFuncToQueue(func():
		OfferManager.getInstance().requestShopInfo(ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, func():
			if is_instance_valid(self) and is_inside_tree():
				Event15Manager.getInstance().showPopup(_checkFuncsQueue, ItemConstants.ITEM_ID.GOLD, -1,
					OfferManager.FROM_FLOW.LOBBY)))


## LOBBY_VIP is in lobbyIds only when the server resolved it: no VipData.isAvailable() check here (unlike bankrupt)
func _checkLobbyVip() -> void:
	_addFuncToQueue(func():
		VipManager.getInstance().showPopup(VipData.getInstance().getRecommendType(), _checkFuncsQueue,
			OfferManager.FROM_FLOW.LOBBY))


## _checkSessionEndOfferPopup: the prophecy's session end offer
func _checkSessionEndOfferPopup() -> void:
	if not ProphecyManager.getInstance().hasSessionEndOfferReady():
		return
	_addFuncToQueue(func(): ProphecyManager.getInstance().showSessionEndOfferPopup(self, _checkFuncsQueue))


## _checkOfferPopup: each main menu / wheel offer (not the inverse group) pops once, in turn
func _checkOfferPopup() -> void:
	if not PopupManager.canPopup(POPUP_ID.OFFER):
		return
	for offer in OfferData.getInstance().getOffersByTypes([OfferConstant.TYPE.MAIN_MENU, OfferConstant.TYPE.WHEEL]):
		if offer and offer.getGroup() != OfferConstant.GROUP.INVERSE:
			var id: int = offer.getID()
			_addFuncToQueue(func():
				PopupManager.markPopup(POPUP_ID.OFFER)
				OfferManager.getInstance().showOffer(id, self, _checkFuncsQueue, true, OfferManager.FROM_FLOW.LOBBY))


## _checkFirstPayOfferPopup: the first pay offer (a pay channel with gifts), once
## (removed from checkPopups: the first pay offer is icon-only in the lobby now)
func _checkFirstPayOfferPopup() -> void:
	if PopupManager.canPopup(POPUP_ID.OFFER_FIRST_PAY) and OfferFistPayData.getInstance().hasOffer():
		_addFuncToQueue(_popupFirstPayOffer)


## the channel shown now; OfferLayerPaymentChannel.showOffer calls _checkFuncsQueue once (close / hide / not shown)
func _popupFirstPayOffer() -> void:
	var channelInfo = OfferFistPayData.getInstance().getShowingChannel()
	if channelInfo == null:
		_checkFuncsQueue()
		return
	PopupManager.markPopup(POPUP_ID.OFFER_FIRST_PAY)
	OfferLayerPaymentChannel.showOffer(channelInfo["channel"], channelInfo["remainTime"], self, _checkFuncsQueue, true,
		OfferManager.FROM_FLOW.LOBBY)


## _checkEventsPopup: the running events' banners (a banner's "play" opens its event and ends the queue, as in JS)
## (removed from checkPopups: the event banner moved to the mailbox hot news; not in the auto queue any more)
func _checkEventsPopup() -> void:
	if EventPopupBanner.getListEventAvailable().size() > 0 and PopupManager.canPopup(POPUP_ID.POPUP_EVENT):
		_addFuncToQueue(func():
			PopupManager.markPopup(POPUP_ID.POPUP_EVENT)
			if EventPopupBanner.showPopup(_checkFuncsQueue, "lobby") == null:
				_checkFuncsQueue())


## (no longer in the auto queue: Event25's milestone shows as a reward item in the payment UI instead)
func _checkEvent25Popup() -> void:
	if Event25Data.getInstance().isAvailable() and PopupManager.canPopup(POPUP_ID.EVT25):
		_addFuncToQueue(func():
			PopupManager.markPopup(POPUP_ID.EVT25)
			if Event25Manager.getInstance().showLayer(_checkFuncsQueue, true) == null:
				_checkFuncsQueue())


## _checkCheckInPopup: the streak calendar when a gift waits
func _checkCheckInPopup() -> void:
	if StreakManager.getInstance().hasRedDot() and PopupManager.canPopup(POPUP_ID.CHECKIN):
		_addFuncToQueue(func():
			PopupManager.markPopup(POPUP_ID.CHECKIN)
			var layer = StreakManager.getInstance().showView()
			if layer == null:
				_checkFuncsQueue()
			else:
				layer.setHideCallback(_checkFuncsQueue))


## _checkStreakUpPopup: today's streak quest done in the room, not claimed (the streak-up animation once)
func _checkStreakUpPopup() -> void:
	var m := StreakManager.getInstance()
	if not m.hasPendingStreakUp() or m.getData().getLastShownStreak() >= m.getData().getCurrentStreak():
		return
	_addFuncToQueue(func():
		var layer := StreakUpPopup.check(self)
		if layer == null:
			_checkFuncsQueue()
		else:
			layer.setCloseCallback(_checkFuncsQueue))


## _checkFeatureUnlocked: the features unlocked since the level saved on entering a room / mini-game
## the new-user path first (key <userId>_playFeatureUnlockForNewUser == 1 -> the tutorial's popupUnlockFeature)
func _checkFeatureUnlocked() -> void:
	if TutorialManager.checkFeatureUnlockForNewUser(self):
		return
	var ids = UnlockFeatureData.getInstance().getUnlockedFeatures(false)
	if ids == null or ids.is_empty():
		return
	_addFuncToQueue(checkFeatureUnlocked)


## checkFeatureUnlocked: the popup; on close each icon lights up, rises and flies (shrinking) to its lobby button,
## which pulses and gets its red dot; the queue goes on 1 s later
func checkFeatureUnlocked() -> void:
	var ids = UnlockFeatureData.getInstance().getUnlockedFeatures(true)
	var parent := PopupManager.getParentForPopup()
	if ids == null or ids.is_empty() or parent == null:
		_checkFuncsQueue()
		return
	var popup := PopupUnlockFeature.new()
	parent.add_child(popup)
	popup.setListFeature(ids)
	popup.setCloseCallback(func():
		var icons: Array = popup.getListIconFeature()
		for index in icons.size():
			var icon: Control = icons[index]
			if not is_instance_valid(icon):
				continue
			var featureId: int = icon.getFeatureId()
			var nodeDes := getDestinationNodeOfFeature(featureId)
			var from := _centreOf(icon)
			icon.reparent(self, false)
			icon.position = from
			icon.z_index = 60
			if nodeDes == null or not is_instance_valid(nodeDes):
				icon.queue_free()
				continue
			icon.showLight()
			var des := _centreOf(nodeDes)
			var currentScale := nodeDes.scale
			var t := icon.create_tween()
			t.tween_interval(index * 0.1)
			t.tween_property(icon, "position", from - Vector2(0, 25), 0.3)
			t.tween_property(icon, "position", des, 0.4)
			t.parallel().tween_property(icon, "scale", Vector2.ONE * 0.3, 0.4)
			t.tween_callback(func():
				if is_instance_valid(nodeDes):
					nodeDes.pivot_offset = nodeDes.size * 0.5
					var p := nodeDes.create_tween()
					p.tween_property(nodeDes, "scale", currentScale * 1.2, 0.2)
					p.tween_property(nodeDes, "scale", currentScale, 0.2)
				UnlockFeatureData.getInstance().enableRedDotByFeatureId(featureId))
			t.tween_callback(icon.queue_free)
		get_tree().create_timer(1.0).timeout.connect(_checkFuncsQueue))


## getDestinationNodeOfFeature: the lobby button a feature's icon flies to (by its FeatureConfig group)
func getDestinationNodeOfFeature(featureId: int) -> Control:
	var F := UnlockFeatureData.FEATURE_ID
	if featureId == F.STREAK:
		return _featureMenu.getItem(EventConstant.EVENT_ID.STREAK) if _featureMenu else null
	if featureId == F.EVENT_23:
		return _eventMenu.getEventItem(EventConstant.EVENT_ID.EVENT_23) if _eventMenu else null
	match UnlockFeatureData.getInstance().getGroupById(featureId):
		F.SHOP:
			return ui("_btnMedalShop")
		F.COMMUNITY, F.INVITE:
			return ui("_btnFriend")
		F.INBOX:
			return ui("_btnMail")
		F.INVENTORY:
			return ui("_btnInventory")
		F.QUEST:
			return ui("_btnQuest")
		F.WHEEL:
			return ui("_btnWheel")
		F.SLOT3, F.MINIGAME:
			return ui("_btnMinigame")
		F.PEARL:
			return _featureMenu.getItem(EventConstant.EVENT_ID.STREAK) if _featureMenu else null
		F.EVENT:
			return _eventMenu
		F.RANKING:
			return _getRankingIcon()
		F.OFFER:
			return _offerIconContainer
		F.REBORN:
			return ui("_imgAvatar")
	return null


## UnlockFeatureData.enableRedDotByFeatureId -> the button of that group refreshes its dot
func refreshRedDotByFeature(groupId: int) -> void:
	var F := UnlockFeatureData.FEATURE_ID
	match groupId:
		F.SHOP:
			refreshRedDotMedalShop()
		F.COMMUNITY:
			refreshReddotFriend()
		F.INBOX:
			refreshReddotInbox()
		F.INVENTORY:
			refreshReddotInventory()
		F.QUEST:
			refreshRedDotQuest()


## _checkExpiredVipCoupon: a VIP coupon ending within 4 h (once per user)
func _checkExpiredVipCoupon() -> void:
	if not PopupNotiExpiredVipCoupon.canShow():
		return
	var now := TimeUtil.now()
	var near := ItemVipCoupon.getInstance().getNearestExpireCoupon(VipConstants.TYPE_GOLD) - now
	if near <= 0:
		near = ItemVipCoupon.getInstance().getNearestExpireCoupon(VipConstants.TYPE_NONE) - now
	_addFuncToQueue(func():
		var popup := PopupNotiExpiredVipCoupon.showPopup(_checkFuncsQueue)
		if popup:
			popup.setTime(near)
		else:
			_checkFuncsQueue())


## checkPopupClaimCoupon: a new gold VIP coupon (once per coupon expiry) -> the claim popup, then the gold VIP popup
func checkPopupClaimCoupon() -> void:
	var coupon = ItemVipCoupon.getInstance().getCouponById(ItemConstants.ITEM_ID.VIP_COUPON_GOLD)
	if coupon == null or coupon.getMinExpiredSec() <= 0:
		return
	var key := str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)) + "_popup_coupon_" + str(int(coupon.getMinExpiredSec()))
	if UserData.getBoolFromKey(key, false):
		return
	_addFuncToQueue(func():
		UserData.setBoolFromKey(key, true)
		var popup := VipClaimCouponPopup.show_(null, func():
			VipManager.getInstance().showPopup(VipConstants.TYPE_GOLD, _checkFuncsQueue))
		if popup:
			var tag = _extendInfo.getIconByTag(UserNodeInfo.Tag.TYPE.VIP_GOLD) if _extendInfo else null
			if tag:
				var n: Control = tag.getIconNode()
				popup.setPositionTo(n.get_global_transform_with_canvas() * (n.size * 0.5))
			popup.setGift(ItemGiftData.create(ItemConstants.ITEM_ID.VIP_COUPON_GOLD, 1))
		else:
			_checkFuncsQueue(), true)


## _checkExpiredItems: items / VIP packs ending soon or just ended
func _checkExpiredItems() -> void:
	_addFuncToQueue(func():
		if PopupNotiExpiredItems.checkAndShow(_checkFuncsQueue) == null:
			_checkFuncsQueue())


## _checkNotifyPersonalRecord: the login records that grew, then the next popup 5 s later
func _checkNotifyPersonalRecord() -> void:
	if not PersonalRecordNetworkHandler.getInstance().hasNotify1stLogin():
		return
	_addFuncToQueue(func():
		var dtime := 0.5
		var noti := PersonalRecordNetworkHandler.getInstance()
		if noti.hasNotify1stLogin():
			noti.notify1stLogin()
			dtime = 5.0
		get_tree().create_timer(dtime).timeout.connect(_checkFuncsQueue))


func onBtnBuyGoldClicked() -> void:
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)


func onBtnBuyGemClicked() -> void:
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_DIAMOND)


## onBtnMailboxClicked -> showInboxLayer
func onBtnMailboxClicked() -> void:
	MailModule.showPopup()


## refreshReddotInbox (MenuReddotBehavior): mail red dot || just unlocked
func refreshReddotInbox() -> void:
	if hasUi("_imgReddotMail"):
		ui("_imgReddotMail").visible = MailData.getInstance().hasReddot() 			or UnlockFeatureData.getInstance().checkRedDotFeature(UnlockFeatureData.FEATURE_ID.INBOX)


## onBtnInfoClicked: profile when achievements are on (on the achievement tab when it has a red dot), else the
## settings menu (ProfileLayer.showLayer asks for the profile and the personal records)
func onBtnInfoClicked() -> void:
	if SystemModule.isOn("USE_ACHIEVEMENT"):
		var hasDot := AchievementData.getInstance().hasRedDot()
		ProfileLayer.showLayer(ProfileLayer.INDEX.ACHIEVEMENT if hasDot else ProfileLayer.INDEX.RANKING)
	else:
		onBtnSettingClicked()


func onBtnMedalShopClicked() -> void:
	MedalShopModule.getInstance().sendMedalShopInfoRequest(MedalShopData.FROM_LOBBY)
	MedalShopModule.getInstance().showMedalShop()


## refreshRedDotMedalShop (MenuReddotBehavior): items / clam / free gift || just unlocked
func refreshRedDotMedalShop() -> void:
	if hasUi("_imgReddotMedalShop"):
		var daily := DailyModuleData.getInstance()
		var freeGift := daily.getDailyOnlineReward()
		ui("_imgReddotMedalShop").visible = MedalShopData.getInstance().haveRedDot(int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))) 			or daily.getClamReadyToClaim() != null or (freeGift != null and freeGift.canClaim()) 			or UnlockFeatureData.getInstance().checkRedDotFeature(UnlockFeatureData.FEATURE_ID.SHOP)


## onBtnInventoryClicked: refresh the inventory, open it, clear the red dot
func onBtnInventoryClicked() -> void:
	LobbyModule.getInstance().sendUpdateInventory()
	InventoryLayer.showInventoryUI()
	LobbyModule.getInstance().hideReddotInventory()


## refreshReddotInventory (MenuReddotBehavior): new items || just unlocked
func refreshReddotInventory() -> void:
	if hasUi("_imgReddotInventory"):
		ui("_imgReddotInventory").visible = UserData.getBoolFromKey("reddot_inventory", false) 			or UnlockFeatureData.getInstance().checkRedDotFeature(UnlockFeatureData.FEATURE_ID.INVENTORY)


func onBtnQuestClicked() -> void:
	QuestModule.getInstance().showQuestLayer()


func _onRebornResponse() -> void:
	refreshRedDotAvatar()
	refreshProfile()


## refreshRedDotAvatar (MenuReddotBehavior)
func refreshRedDotAvatar() -> void:
	if hasUi("_imgReddotAvatar"):
		ui("_imgReddotAvatar").visible = AchievementData.getInstance().hasRedDot() 			or (RebornData.getInstance().getRequireLevel() > 0 and RebornData.getInstance().hasRedDot()) 			or PersonalRecordData.getInstance().checkReddot()


## _initReborn: small badge of my reborn level by the avatar
func _initReborn() -> void:
	var node: Control = ui("_nodeReborn")
	var old := node.get_node_or_null("_iconReborn")
	if old:
		old.queue_free()
	var rank := int(LobbyModule.getInstance().getMyUserInfo().get("levelReborn", 0))
	if rank > 0:
		var icon := RebornArmorial.new(rank, RebornArmorial.TYPE_MINI, 0.8)
		icon.name = "_iconReborn"
		node.add_child(icon)
		CCZOrder.setLocalZOrder(node, 2)  # sibling order, not z_index


## _initRanking: the ranking icon at the top of the offer column (ranking open + level reached)
## (the JS returns at once now: RankingCommonIcon replaced it; kept until ranking-common is ported)
func _initRanking() -> void:
	if NotifyUtil.globalClass("RankingCommonModule") != null:
		return
	var m := RankingNewModule.getInstance()
	if not (m.rankingIsOpen() and m.isUnlocked()):
		return
	var col: Control = ui("_layoutOffer1")
	if col.get_node_or_null("_iconRanking"):
		return
	var icon := RankingIcon.new()
	col.add_child(icon)
	icon.position = Vector2(col.size.x * 0.5 if col.size.x > 0 else 50.0, 10 + RankingIcon.SIZE.y * 0.5)


var _iconRankingCommon: Control = null
var _rankingCommonInfoListener := false


## _loadRankingCommonIcon: RankingCommonModule's icon at the top of the offer column 1 (ranking-common is a new JS
## module: everything below is looked up at run time, a no-op until it is ported)
func _loadRankingCommonIcon() -> void:
	var module := _rankingCommonModule()
	if module == null:
		return
	_addRankingCommonInfoListener()
	_refreshRankingCommonIcon()
	if module.has_method("requestInfo"):
		module.call("requestInfo")


func _rankingCommonModule() -> Object:
	var c := NotifyUtil.globalClass("RankingCommonModule")
	return c.call(&"getInstance") if c else null


func _addRankingCommonInfoListener() -> void:
	if _rankingCommonInfoListener:
		return
	_rankingCommonInfoListener = true
	# RankingCommonConstants.Event.Info / DetailInfo / Reddot, the CUSTOM_EVENT ranking ones, NocIndexConstants.Event
	for eventName in ["RankingCommonInfo", "RankingCommonDetailInfo", "RankingCommonReddot",
			CustomEvent.UPDATE_RANKING_ICON_INFO, CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO,
			CustomEvent.ENDLESS_BOSS_RANKING_INFO, CustomEvent.ENDLESS_BOSS_RANKING_TABLE,
			CustomEvent.ENDLESS_BOSS_RANKING_CLAIM, "NocIndexRankingUpdated", "NocIndexInfoLoaded",
			"NocIndexDailyRankingClaimed"]:
		EventBus.addListenerToNode(self, eventName, func(_v): _refreshRankingCommonIcon())


## the icon of the available priority ranking type: removed when there is no info, re-created when its layout
## class changes, else updated
func _refreshRankingCommonIcon() -> void:
	var col := ui("_layoutOffer1") as Control
	var module := _rankingCommonModule()
	var iconClass := NotifyUtil.globalClass("RankingCommonIcon")
	if col == null or module == null or iconClass == null:
		return
	var hasInfo := bool(module.call("hasInfo"))
	var priorityType = module.call("getAvailablePriorityType")
	var eventT1Id = module.call("getCurrentEventT1RankingEventId")
	if not eventT1Id:
		eventT1Id = module.call("getCurrentEventT1EventId")
	if not hasInfo or priorityType == null:
		if _iconRankingCommon and is_instance_valid(_iconRankingCommon):
			_iconRankingCommon.queue_free()
			_iconRankingCommon = null
			_syncOfferData()  # the offer column takes the room back
		_iconRankingCommon = null
		return
	var ccsClassName = iconClass.call(&"getCCSClassName", priorityType, eventT1Id)
	if _iconRankingCommon and is_instance_valid(_iconRankingCommon):
		if _iconRankingCommon.get("_ccsClassName") == ccsClassName:
			var wasVisible := _iconRankingCommon.visible
			_iconRankingCommon.call("updateInfo")
			if _iconRankingCommon.visible != wasVisible:  # _setIconVisible: parent.forceDoLayout()
				_syncOfferData()
			return
		_iconRankingCommon.queue_free()
		_iconRankingCommon.name = "_iconRankingCommon_old"
	_iconRankingCommon = iconClass.call(&"create", ccsClassName)
	if _iconRankingCommon == null:
		return
	_iconRankingCommon.name = "_iconRankingCommon"
	col.add_child(_iconRankingCommon)
	var w := col.size.x if col.size.x > 0 else 100.0
	_iconRankingCommon.position = Vector2((w - _iconRankingCommon.size.x) * 0.5, 10)  # top-left origin, 100 x 90
	if _iconRankingCommon.has_method("syncLayoutVisibility"):
		_iconRankingCommon.call("syncLayoutVisibility")
	_syncOfferData()  # the icon came after RANKING_INFO: lay the offer column out around it


## _getRankingIcon: the ranking common icon, else the old ranking icon
func _getRankingIcon() -> Control:
	if _iconRankingCommon and is_instance_valid(_iconRankingCommon):
		return _iconRankingCommon
	return ui("_layoutOffer1").get_node_or_null("_iconRanking") as Control


## getBtnRankingPos: the ranking icon's world position (its centre on the canvas)
func getBtnRankingPos() -> Vector2:
	var icon := _getRankingIcon()
	return icon.get_global_transform_with_canvas() * (icon.size * 0.5) if icon else Vector2.ZERO


## _initOffersFirstPay: the first pay offer's icon (OfferIconPaymentChannel of the shown channel, scale 0.9) first in
## the offer column 2 (offer session)
func _initOffersFirstPay() -> void:
	if not OfferFistPayData.getInstance().hasOffer():
		return
	var col: Control = ui("_layoutOffer2")
	for c in col.get_children():
		if c is OfferIcon and c.getChannelInfo() and not c.is_queued_for_deletion():
			return
	var data = OfferFistPayData.getInstance().getShowingChannel()
	if data == null or data["channel"] == null or data["remainTime"] <= 0:
		return
	var channel: PaymentChannelInfo = data["channel"]
	var icon := OfferIcon.createPaymentChannel(channel, data["remainTime"])
	icon.setEXP(TimeUtil.now() + data["remainTime"])
	icon.setBaseScale(0.9)
	col.add_child(icon)
	col.move_child(icon, 0)
	relayoutOffer2()
	OfferFistPayData.getInstance().checkAndSendShowCntLog(channel.channel)


## _initSurveys: an icon per survey not expired (VIP, piggy bank voucher, world boss) in the offer column 2
func _initSurveys() -> void:
	for surveyId in [ProtoEnum.survey.SurveyID.VIP, ProtoEnum.survey.SurveyID.PIGGY_BANK_VOUCHER,
			ProtoEnum.survey.SurveyID.WORLD_BOSS]:
		_initSurveyIcon(surveyId)


func _initSurveyIcon(surveyId: int) -> void:
	var info := SurveyManager.getInstance().getSurveyData(surveyId)
	if info == null or info.isExpired():
		return
	var col: Control = ui("_layoutOffer2")
	for c in col.get_children():
		if c is SurveyIcon and c.getSurveyID() == surveyId:
			return
	var icon := SurveyIcon.new()
	icon.setEXP(info.getExpireTime())
	icon.setSurveyID(surveyId)
	col.add_child(icon)
	relayoutOffer2()


## relayoutOffer2: the offer column 2 is a vertical list (centred, 10 above and below each icon); icons are zero-size
## nodes centred on their origin with a SIZE
func relayoutOffer2() -> void:
	var col: Control = ui("_layoutOffer2")
	var y := 0.0
	for c in col.get_children():
		if not (c is Control) or c.is_queued_for_deletion() or not c.visible:
			continue
		var consts: Dictionary = c.get_script().get_script_constant_map() if c.get_script() else {}
		# the scaled box as the JS linear layout (an OfferIcon's base scale: it pops / pulses)
		var sz: Vector2 = consts.get("SIZE", Vector2(80, 80)) * (c._baseScale() if c is OfferIcon else 1.0)
		y += 10
		c.position = Vector2(col.size.x * 0.5, y + sz.y * 0.5)
		y += sz.y + 10


## checkBtnFriendClicked: the community submenu (friends / invite friend) once the invite info came, else the friends
## list
func checkBtnFriendClicked() -> void:
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.COMMUNITY, false)
	refreshReddotFriend()
	if _friendMenu:
		_friendMenu.showAndHide()
	else:
		onBtnFriendClicked()


func onBtnFriendClicked() -> void:
	FriendModule.getInstance().showFriendLayer(self)
	checkSuggestClearFriend()


# ──────────────────────── Friend submenu (invite friend session) ────────────────────────

var _friendMenu: SubFriendsMenu = null


## _checkAndAddFriendMenu: the invite info (asked once) makes the friend button a community submenu
func _checkAndAddFriendMenu() -> void:
	if InviteFriendModule.getInstance().getDataInfo() == null:
		InviteFriendModule.getInstance().cmdSendInviteFriendInfoRequest()
	else:
		_initFriendMenu()


## _initFriendMenu: the "community" button (Society_Button.png) with the submenu under it (VN: not br / spanish)
func _initFriendMenu() -> void:
	if _friendMenu or not hasUi("_btnFriend"):
		return
	var btn := ui("_btnFriend") as Control
	UIUtils.loadButtonTextures(btn, "Society_Button.png", "Society_Button.png", "Society_Button.png")
	btn.get_parent().move_child(btn, -1)  # setLocalZOrder(2)
	_friendMenu = SubFriendsMenu.new()
	btn.add_child(_friendMenu)
	_friendMenu.position = btn.size * 0.5
	_friendMenu.hideMenu()
	if hasUi("_txtFriend"):
		(ui("_txtFriend") as Label).text = Localization.text("TXT_COMMUNITY")
		TextUtils.fitTextWidth(ui("_txtFriend"), btn.size.x)


func hideMenuSub() -> void:
	if _friendMenu:
		_friendMenu.hideMenu()


func refreshRedDotFriendMenu() -> void:
	if _friendMenu:
		_friendMenu.updateReddot()


func getFriendMenu() -> SubFriendsMenu:
	return _friendMenu


func showGuiInviteFriend() -> void:
	InviteFriendModule.getInstance().showguiInviteFriend(self)


# ──────────────────────── Recommend update ────────────────────────

## _checkRecommendUpdatePopup: a newer client (or a forced update), once (not on the web, cc.sys.isNative)
func _checkRecommendUpdatePopup() -> void:
	if OS.has_feature("web"):
		return
	var data := RecommendUpdateData.getInstance()
	var hasPopup := data.hasNewVersion() or data.isForced()
	if hasPopup and PopupManager.canPopup(POPUP_ID.RECOMMEND_UPDATE):
		_addFuncToQueue(_popupRecommendUpdate)


func _popupRecommendUpdate() -> void:
	PopupManager.markPopup(POPUP_ID.RECOMMEND_UPDATE)
	if RecommendUpdatePopup.showPopup(_checkFuncsQueue) < 0:
		_checkFuncsQueue()


## checkSuggestClearFriend: the server suggests removing inactive friends (once)
func checkSuggestClearFriend() -> void:
	var d := FriendModule.getInstance().getData()
	if d == null or not d.haveSuggestClearFriend():
		return
	PopupManager.showPopupConfirm("popup_friend_clear_suggestion", d.getSuggestClearFriendMessage(), "emo_2.png",
		func(): FriendModule.getInstance().sendFriendClearRequest(), Callable())
	d.setSuggestClearFriendMessage("")


## refreshReddotFriend: gifts from friends + friend requests (count on the dot) || just unlocked
func refreshReddotFriend() -> void:
	refreshRedDotFriendMenu()
	if not hasUi("_imgReddotFriend"):
		return
	var d := FriendModule.getInstance().getData()
	var value := d.getTotalGift() + d.getNumberOfRequests()
	ui("_imgReddotFriend").visible = value > 0 		or UnlockFeatureData.getInstance().checkRedDotFeature(UnlockFeatureData.FEATURE_ID.COMMUNITY)
	if hasUi("_txtReddotFriend"):
		# setReddotFriendValue: no count when there is none (the unlock dot alone)
		(ui("_txtReddotFriend") as Label).visible = value > 0
		(ui("_txtReddotFriend") as Label).text = "99+" if value > 99 else str(value)


## refreshRedDotQuest (MenuReddotBehavior): quest red dot || just unlocked
func refreshRedDotQuest() -> void:
	if hasUi("_imgReddotQuest"):
		ui("_imgReddotQuest").visible = QuestModuleData.getInstance().hasRedDot() 			or UnlockFeatureData.getInstance().checkRedDotFeature(UnlockFeatureData.FEATURE_ID.QUEST)


## refreshRedDotMiniGame (MenuReddotBehavior): unlock red dot or a mini-game's own red dot
func refreshRedDotMiniGame() -> void:
	if MiniGameManager.getInstance().getMiniGameIds().is_empty() or not hasUi("_imgReddotMinigame"):
		return
	ui("_imgReddotMinigame").visible = MiniGameManager.getInstance().hasRedDotMiniGame()


## refreshReddots (MenuReddotBehavior; the wheel dot is not shown in the JS either)
func refreshReddots() -> void:
	refreshRedDotMiniGame()
	refreshReddotInbox()
	refreshRedDotQuest()
	refreshReddotFriend()
	refreshRedDotMedalShop()
	refreshReddotInventory()
	refreshRedDotAvatar()
	refreshRedDotFriendMenu()
	refreshRedDotGuild()


## LobbyModule delegate (USER_INFO_REQ)
func onUserInfo(_info: Dictionary) -> void:
	refreshProfile()


## _initAvatar: square avatar centred in _imgAvatar; default HUD -> _imgAvatar.y = 10, adaptWithSize(135, 135)
## TODO(GĐ2): HUD items (_adjustAvatar cases), avatar popup on tap
var _avatar: Avatar = null


func _initAvatar() -> void:
	var img: Control = ui("_imgAvatar")
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	_avatar.name = "_avatar"
	img.add_child(_avatar)
	_avatar.position = img.size * 0.5
	_avatar.updateAvatar(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")))
	CCZOrder.setLocalZOrder(ui("_nodeReborn"), 2)  # sibling order, not z_index
	UIUtils.setCocosY(img, 10)
	_avatar.adaptWithSize(135, 135)


func setAvatar(url: String) -> void:
	if _avatar:
		_avatar.updateAvatar(url)


func refresh() -> void:
	refreshReddots()
	refreshProfile()


func refreshProfile() -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	setId(me["userId"])
	setUserName(getDisplayName(me))
	setLevel(me["level"])
	setGold(me["gold"])
	setGem(me["ticket"])  # UserInfo.getGem
	setMedal(me["medal"])
	setAvatar(str(me.get("avatar", "")))
	_initReborn()
	_initRanking()  # MenuLayer._initRanking
	_loadRankingCommonIcon()
	_initOffersFirstPay()  # MenuLayer._initOffersFirstPay (offer session)
	_initSurveys()  # MenuLayer._initSurveys
	_initStreak()
	_syncWheelX()
	_initOffersZLP()
	_initFishyBank()  # MenuLayer._initFishyBank (Event15, session bb)
	_initOffer()  # MenuLayer._initOffer (offer session bb)
	checkName()


## UserInfo.getDisplayName
static func getDisplayName(info: Dictionary) -> String:
	if str(info.get("userName", "")) != "":
		return info["userName"]
	if str(info.get("snsName", "")) != "":
		return info["snsName"]
	return Localization.text("TXT_RANKING_TITLE_CHANNEL") + " " + str(info["userId"])


func setUserName(user_name: String) -> void:
	var t: Label = ui("_txtUserName")
	t.text = user_name
	Utility._settings(t).font_size = 24
	t.remove_meta(&"_defaultFontSize")
	MeowUtils.formatName(t, 200, 25)


func setId(id: int) -> void:
	_setText("_txtUserID", "<font color=#FFE86B>ID: </font><font color=#ffffff> {id} </font>".replace("{id}", str(id)))


## StrUtils.formatNumber(level, 13): a level always fits 13 characters -> comma grouping only
func setLevel(level: int) -> void:
	var format := "<font color=#78ff4e>Lv:</font><font color=#ffffff> {level} </font>"
	_setText("_txtUserLevel", format.replace("{level}", MeowUtils.numberToStringWithComma(level)))


## setGold: meow.utils.formatNumber(gold, 9, true), font 24, fit 110
func setGold(gold: float) -> void:
	if OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX:
		gold = load("res://scenes/event/skin_puzzle_demo/progress.gd").sandbox_gold(gold)
	var t: Label = ui("_txtAmountGold")
	t.text = MeowUtils.formatNumber(gold, 9, true)
	Utility._settings(t).font_size = 24
	t.remove_meta(&"_defaultFontSize")
	TextUtils.fitTextWidth(t, 110)


## effectUpdateGold(newGold, goldDelta): a gain counts up in 30 steps (0.03 s), then the text pulses (1.25)
var _goldTween: Tween = null
var _curGold := 0.0


func effectUpdateGold(newGold: float, goldDelta: float) -> void:
	if _goldTween and _goldTween.is_valid():
		_goldTween.kill()
	var t: Label = ui("_txtAmountGold")
	if goldDelta <= 0:
		setGold(newGold)
		return
	var stepGold := floorf(goldDelta / 30)
	_curGold = newGold - goldDelta
	t.pivot_offset = t.size * 0.5
	t.scale = Vector2.ONE
	setGold(_curGold)
	_goldTween = t.create_tween()
	for i in 30:
		_goldTween.tween_callback(func():
			_curGold = minf(_curGold + stepGold, float(LobbyModule.getInstance().getMyUserInfo()["gold"]))
			setGold(_curGold))
		_goldTween.tween_interval(0.03)
	_goldTween.tween_callback(func(): setGold(LobbyModule.getInstance().getMyUserInfo()["gold"]))
	_goldTween.tween_property(t, "scale", Vector2.ONE * 1.25, 0.4)
	_goldTween.tween_interval(0.5)
	_goldTween.tween_property(t, "scale", Vector2.ONE, 0.4)


func setGem(gem: float) -> void:
	_setText("_txtAmountDiamond", MeowUtils.formatNumber(gem, 9, true))


func setMedal(medal: float) -> void:
	_setText("_txtAmountShell", MeowUtils.formatNumber(medal, 9, true))


## game.userData.getName(): no user name yet -> red dot on the menu button
func checkName() -> void:
	ui("_imgReddotSetting").visible = str(LobbyModule.getInstance().getMyUserInfo().get("userName", "")) == ""


func _setText(node_name: String, t: String) -> void:
	var n = ui(node_name)
	if n is Label:
		(n as Label).text = t
	elif n is CustomRichText:
		(n as CustomRichText).setString(t)
	elif n is HtmlText:
		(n as HtmlText).setString(t)


func onBtnSettingClicked() -> void:
	showMenuSettingLayer()


## new PopupMenu().show(_btnSetting world position), added on top of the lobby
func showMenuSettingLayer() -> void:
	var btn: Control = ui("_btnSetting")
	var setting := PopupMenu_.new()
	add_child(setting)
	setting.showAt(btn.get_global_transform() * btn.pivot_offset)


static func isSexy() -> bool:
	return int(LobbyModule.getInstance().getMyUserInfo().get("levelReborn", 0)) >= 1


# ──────────────────────── Background (_initBgr / _initMascot) ────────────────────────

## the start map's background images + spines into the LOBBY loading (LoaderScene.loadForScreen): created at _initBgr,
## they are not in the resMg.json lobby group, so the mascot spine (atlas, skeleton, texture) loaded on the lobby's
## first frame (100-200 ms)
static func addStartMapResources(info: ResourceInfo) -> void:
	var module := MapSagaModule.getInstance()
	var isNewAccount := bool(LobbyModule.getInstance().getMyUserInfo().get("isRegister", false))
	var mapId := module.getActiveMapId()
	if module.hasTrialMapSagaToTry() and RoomModule.getInstance().sessionCount == 0 and not isNewAccount:
		mapId = module.getTrialMapId()
	var table := resSexy if isSexy() else resNoSexy
	var r: Dictionary = table.get(str(mapId) if mapId > 0 else "1", resNoSexy["1"])
	info.addResource(ResourceInfo.SPINE, [r.get("mascot", ""), r.get("backgroundSpine", "")])
	info.addResource(ResourceInfo.IMAGE, [r.get("background", ""), r.get("backgroundMark", "")])
	# scripts found at run time (NotifyUtil.globalClass): not compiled with the lobby, their first load compiles them
	# and the classes they use (RankingCommonIcon: 170 ms on the lobby's first frame)
	info.addResource(ResourceInfo.IMAGE, ["res://scripts/ranking_common/view/RankingCommonIcon.gd"])


func _getStartMapId() -> int:
	var module := MapSagaModule.getInstance()
	var isNewAccount := bool(LobbyModule.getInstance().getMyUserInfo().get("isRegister", false))
	if module.hasTrialMapSagaToTry() and RoomModule.getInstance().sessionCount == 0 and not isNewAccount:
		return module.getTrialMapId()
	return module.getActiveMapId()


func _initBgr() -> void:
	var menuRes := getBackgroundRes(_getStartMapId())
	_background = _createBackgroundImage("_background", menuRes["background"])
	_addChildZ(_background, -4)
	_backgroundAnim = _createBackgroundImage("_backgroundAnim", menuRes["background"])
	_addChildZ(_backgroundAnim, -4)
	_initMascot()
	_mascot.visible = false


func _initMascot(firstInit: bool = false) -> void:
	if _mascot:
		_mascot.queue_free()
		_mascot = null
	var resource := getBackgroundRes()
	var sexy := isSexy()
	var timeToAnim := 0.0 if firstInit else 0.1
	_mascot = _createSpine(resource["mascot"])
	_mascot.name = "_mascot"
	_addChildZ(_mascot, -3)
	_mascot.modulate.a = 0
	create_tween().tween_property(_mascot, "modulate:a", 1.0, timeToAnim)
	var w := size.x
	var h := size.y
	var p := Vector2(w * 0.5, h * 0.45)  # Cocos position (y up)
	match _currentMapId:
		ROOM_TYPE.VIP_GOLD:
			p = Vector2(w * 0.55 if sexy else w * 0.5, h * 0.5 if sexy else h * 0.35)
		ROOM_TYPE.VIP_PLATINUM:
			p.y = h * 0.5 if sexy else h * 0.38
		ROOM_TYPE.DRAGON_PALACE:
			p.y = h * 0.5 if sexy else h * 0.4
		ROOM_TYPE.AQUARIUM:
			if sexy:
				p.y = h * 0.5
				var s := maxf(w / 640, h / 1136)
				_mascot.scale = Vector2(s, s)
			else:
				p = Vector2(w * 0.5, 480)
				if w > 640:
					_mascot.scale = Vector2(w / 640, w / 640)
		ROOM_TYPE.NORMAL:
			p = Vector2(w * 0.5, h * 0.5 if sexy else h * 0.4)
		_:
			p.y = h * 0.45
	_mascot.position = Vector2(p.x, h - p.y)


func updateBackground(firstInit: bool = false) -> void:
	var resource := getBackgroundRes()
	var background: String = resource["background"]
	var timeToAnim := 0.0 if firstInit else 0.2
	_background.visible = true
	_background.modulate.a = 1
	var t := _background.create_tween()
	t.tween_property(_background, "modulate:a", 0.0, timeToAnim)
	t.tween_callback(func():
		_background.modulate.a = 1
		_background.texture = ResMgr.getTexture(background))
	_backgroundAnim.texture = ResMgr.getTexture(background)
	_backgroundAnim.visible = true
	_backgroundAnim.modulate.a = 0
	var t2 := _backgroundAnim.create_tween()
	t2.tween_property(_backgroundAnim, "modulate:a", 1.0, timeToAnim)
	t2.tween_callback(func(): _backgroundAnim.modulate.a = 0)
	checkAndInitBackgroundSpine(resource.get("backgroundSpine", ""))
	checkAndAddBackgroundMark(resource.get("backgroundMark", ""))
	var t3 := _mascot.create_tween()
	t3.tween_property(_mascot, "modulate:a", 0.0, timeToAnim / 2)
	t3.tween_callback(func(): _initMascot(firstInit))
	updateTrialMap()


func checkAndInitBackgroundSpine(file: String) -> void:
	if _backgroundSpine:
		_backgroundSpine.queue_free()
		_backgroundSpine = null
	if file != "":
		_backgroundSpine = _createSpine(file)
		_backgroundSpine.name = "_backgroundSpine"
		_addChildZ(_backgroundSpine, -4)
		var s := maxf(size.x / 640, size.y / 1136)
		_backgroundSpine.scale = Vector2(s, s)
		_backgroundSpine.position = size * 0.5
		_backgroundSpine.modulate.a = 0
		_backgroundSpine.create_tween().tween_property(_backgroundSpine, "modulate:a", 1.0, 0.2)


func checkAndAddBackgroundMark(file: String) -> void:
	if _backgroundMark:
		_backgroundMark.visible = false
	if file != "":
		if not _backgroundMark:
			_backgroundMark = _createBackgroundImage("_backgroundMark", "")
			_addChildZ(_backgroundMark, -2)
		_backgroundMark.texture = ResMgr.getTexture(file)
		_backgroundMark.visible = true
		_backgroundMark.modulate.a = 0
		_backgroundMark.create_tween().tween_property(_backgroundMark, "modulate:a", 1.0, 0.2)


func updateTrialMap() -> void:
	var trialMapId := MapSagaModule.getInstance().getTrialMapId()
	var mapData := MapSagaModule.getInstance().getMapData(trialMapId)
	var tip: Control = ui("_imgToolTipTrial")
	if _currentMapId == trialMapId and mapData and (not mapData.isUnlocked() or not mapData.canJoinByRoomType()):
		tip.visible = true
		_initTrialGlowEffect()
		var txt: Control = ui("_txtTrialMap")
		txt.modulate.a = 0
		txt.create_tween().tween_property(txt, "modulate:a", 1.0, 0.2)
	else:
		tip.visible = false


var _trialGlowEffect: EffectGlowRect = null


## _initTrialGlowEffect: the sparkles running around the trial map tooltip (EffectGlowRect.highlight3), once
func _initTrialGlowEffect() -> void:
	if _trialGlowEffect or not hasUi("_layoutTrialGlow"):
		return
	var layout: Control = ui("_layoutTrialGlow")
	_trialGlowEffect = EffectGlowRect.create(layout.size.x, layout.size.y)
	_trialGlowEffect.name = "_glowEffect"
	_trialGlowEffect.position = layout.size * 0.5
	layout.add_child(_trialGlowEffect)
	_trialGlowEffect.highlight3()


func getBackgroundRes(activeMapId: int = -1) -> Dictionary:
	var mapId := activeMapId if activeMapId > 0 else _currentMapId
	var key := str(mapId) if mapId > 0 else "1"
	var table := resSexy if isSexy() else resNoSexy
	return table.get(key, resNoSexy["1"])


# ──────────────────────── Map saga (MenuMapSagaBehavior) ────────────────────────

func _initMapSaga() -> void:
	_layoutMap = ui("_layoutMap")
	# _layoutMap.height = width; y = -(height * 0.5 - 275): top edge stays 275 above the bottom
	var w := _layoutMap.size.x
	_layoutMap.offset_top = -275
	_layoutMap.offset_bottom = w - 275
	_layoutMap.pivot_offset = Vector2(w, w) * 0.5
	var module := MapSagaModule.getInstance()
	var activeMapId := _getStartMapId()
	_mapIds = MapSagaUtils.getMapIds()
	# sort((id1 === active) - (id2 === active)): active map last, others keep their order
	var others := _mapIds.filter(func(id): return id != activeMapId)
	if others.size() != _mapIds.size():
		others.append(activeMapId)
	_mapIds = others
	var radius := w * 0.5
	var center := Vector2(w, w) * 0.5
	var nMap := _mapIds.size()
	var winW := get_viewport_rect().size.x
	var opposite := winW * 0.6 if nMap >= 5 else winW * 0.5
	var adjacent := radius
	var radians := atan2(opposite, adjacent)
	var maxShow := nMap
	var angle := (radians * 2) / (maxShow - 1) if maxShow > 1 else 0.0
	var beginRadians := -radians if maxShow > 1 else 0.0
	_mapAngleDistance = absf(angle)
	_mapXDistance = winW / (maxShow - 1) if maxShow > 1 else 0.0
	_mapPos = []
	for id in _mapIds:
		var p: Vector2
		if maxShow <= 1:
			p = Vector2(center.x, center.y + radius)
		else:
			p = Vector2(center.x + radius * cos(PI / 2 - beginRadians), center.y + radius * sin(PI / 2 - beginRadians))
			beginRadians += angle
		_mapPos.append(p)
		var button := MapSagaButton.create(id)
		_layoutMap.add_child(button)
		button.setUpForMenu()
		UIUtils.setCocosPosition(button, p)
		button.setBtnMapClickedFunc(_onBtnMapClicked)
		_mapBtns.append(button)
	_firstAngle = -radians
	_lastAngle = radians
	_currentMapId = _mapIds[floori(_mapIds.size() * 0.5)]
	get_tree().create_timer(0.01).timeout.connect(func():
		if not is_inside_tree():
			return
		if _mapIds.size() > 1:
			changeMap(activeMapId, 0.01)
		else:
			updateButtonState(_mapIds[0], 0.01)
		updateBackground(true))
	if _mapIds.size() > 1:
		_touchEnabled = true  # schedule(updateMapsRotate) + _initTouchEvent
		_beganTouchTime = _now()
		_trackingTouchId = null
	var text := Localization.text("txt_map_saga_free_today")
	_setText("_txtTrialMap", "<font size=20 color=#3FF73F> {txt} </font>".replace("{txt}", text))


func _onBtnPlayClicked() -> void:
	var map: MapSagaButton = _getMap(_currentMapId)
	if map:
		map.onJoinRoom()


func changeMap(mapId: int, duration: float = 0.1) -> void:
	if _isChangingMap:
		return
	if mapId == _currentMapId:
		updateButtonState(mapId, duration)
		return
	var index1 := _getMapIndex(_currentMapId)
	var index2 := _getMapIndex(mapId)
	var indexDistance := index2 - index1
	var angle := absf(rad_to_deg(_mapAngleDistance * indexDistance))
	var isMoveLeft := index2 > index1
	var heso := -1 if isMoveLeft else 1
	var diff := absi(indexDistance)
	var duration1 := duration * 0.5 / diff
	var duration2 := duration * (diff - 1) / diff
	var rotation1 := absf(angle * 0.5 / diff) * heso
	var rotation2 := absf(angle * (diff - 1) / diff) * heso
	var repeat2 := diff - 1
	# from the step the carousel rests on (a drag held now has moved it off): the rotations scaled so that it ends on
	# a step (JS added rotation1 once: the destination was half a rotation1 short)
	var target := (_beganRotation if _trackingTouchId != null else _layoutMap.rotation_degrees) + angle * heso
	var k := (target - _layoutMap.rotation_degrees) / (angle * heso) if angle > 0 else 1.0
	rotation1 *= k
	rotation2 *= k
	_isChangingMap = true
	_destinateRotation = target
	if _trackingTouchId != null:
		_beganRotation = target
		_deltaMoveX = 0
	var t := _newMapTween()
	_rotateBy(t, duration1, rotation1, true)
	t.tween_callback(updateMapPosition.bind(isMoveLeft))
	for i in repeat2:
		_rotateBy(t, duration2 / repeat2, rotation2 / repeat2, false)
		t.tween_callback(updateMapPosition.bind(isMoveLeft))
	_rotateBy(t, duration1, rotation1, true)
	t.tween_callback(func(): _isChangingMap = false)
	updateButtonState(mapId, duration)
	_currentMapId = mapId


func updateButtonState(mapId: int, duration: float) -> void:
	for button in _mapBtns:
		if button.getMapId() == mapId:
			button.select(duration)
		else:
			button.unselect(duration)


## Pegasus.broadcast: the Pegasus icon follows its map
func updatePegasus() -> void:
	for button in _mapBtns:
		if button:
			button._syncPegasusIconic()


func unselectAll() -> void:
	for button in _mapBtns:
		button.unselect(0.05)


func updateMapsRotate() -> void:
	for map in _mapBtns:
		map.rotation_degrees = -_layoutMap.rotation_degrees


func _process(_dt: float) -> void:
	if _touchEnabled:
		updateMapsRotate()


func updateMapPosition(isMoveLeft: bool) -> void:
	var w := _layoutMap.size.x
	var radius := w * 0.5
	var center := Vector2(w, w) * 0.5
	if isMoveLeft:
		_mapBtns.push_back(_mapBtns.pop_front())  # popFrontInsertLast
		var rightAngle := _lastAngle + _mapAngleDistance
		var lastMap: MapSagaButton = _mapBtns[_mapBtns.size() - 1]
		UIUtils.setCocosPosition(lastMap, Vector2(center.x + radius * cos(PI / 2 - rightAngle), center.y + radius * sin(PI / 2 - rightAngle)))
		_lastAngle = rightAngle
		_firstAngle += _mapAngleDistance
	else:
		_mapBtns.push_front(_mapBtns.pop_back())  # popBackInsertFront
		var leftAngle := _firstAngle - _mapAngleDistance
		var firstMap: MapSagaButton = _mapBtns[0]
		UIUtils.setCocosPosition(firstMap, Vector2(center.x + radius * cos(PI / 2 - leftAngle), center.y + radius * sin(PI / 2 - leftAngle)))
		_firstAngle = leftAngle
		_lastAngle -= _mapAngleDistance
	_mapIds = _mapBtns.map(func(m): return m.getMapId())


func _getMap(mapId: int) -> MapSagaButton:
	for map in _mapBtns:
		if map.getMapId() == mapId:
			return map
	return null


func _getMapIndex(mapId: int) -> int:
	return _mapIds.find(mapId)


func _getMapBefore() -> int:
	var index := _getMapIndex(_currentMapId)
	return _mapIds[_mapIds.size() - 1] if index == 0 else _mapIds[index - 1]


func _getMapAfter() -> int:
	var index := _getMapIndex(_currentMapId)
	return _mapIds[0] if index == _mapIds.size() - 1 else _mapIds[index + 1]


func _onBtnMapClicked(mapId: int) -> void:
	changeMap(mapId, 0.2)
	updateBackground()


# ──────────────────────── Touch (cc.EventListener.TOUCH_ONE_BY_ONE, swallow) ────────────────────────
# Touches that no widget took (buttons / touch-enabled images stop them) drive the carousel. Only x is used, so
# the Cocos y-up location does not matter.

func _unhandled_input(event: InputEvent) -> void:
	if not _touchEnabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if onTouchBegan(event.position):
			get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _trackingTouchId == null:
		return
	if event is InputEventMouseMotion:
		onTouchMoved(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		onTouchEnded(event.position)


func onTouchBegan(location: Vector2) -> bool:
	if _trackingTouchId != null:
		return false
	var now := _now()
	if now - _beganTouchTime < 0.2:
		return false
	_trackingTouchId = 0
	_beganTouchTime = now
	_startTouchPos = location
	_beganTouchPos = location
	# during a change the carousel is between two steps: its destination is where the drag starts from (the moves
	# wait for the change to end), else the release went from that mid rotation and the carousel stopped off a step
	_beganRotation = _destinateRotation if _isChangingMap else _layoutMap.rotation_degrees
	_beganMapId = _currentMapId
	_deltaMoveX = 0
	unselectAll()
	return true


func onTouchMoved(movePos: Vector2) -> void:
	if _isChangingMap:
		return
	var deltaX := movePos.x - _startTouchPos.x
	var newX := _deltaMoveX + deltaX
	if newX >= _mapXDistance:
		deltaX = _mapXDistance - _deltaMoveX
	elif newX <= -_mapXDistance:
		deltaX = -_mapXDistance - _deltaMoveX
	var percent := deltaX / _mapXDistance
	var angle := _mapAngleDistance * percent
	_layoutMap.rotation_degrees += rad_to_deg(angle)
	_deltaMoveX += deltaX
	if absf(_deltaMoveX) >= _mapXDistance:
		updateMapPosition(deltaX < 0)
		if _deltaMoveX > 0:
			_deltaMoveX -= _mapXDistance
		else:
			_deltaMoveX += _mapXDistance
		var mapId := _getMapAfter()
		if deltaX > 0:
			mapId = _getMapBefore()
		_cacheMapId = mapId
		_currentMapId = mapId
		_beganRotation = _layoutMap.rotation_degrees
		_beganTouchPos = movePos
	_startTouchPos = movePos


func onTouchEnded(location: Vector2) -> void:
	_trackingTouchId = null
	if _isChangingMap:
		return
	_endTouchPos = location
	var dx := _endTouchPos.x - _beganTouchPos.x
	if dx == 0:
		_snapBack()
		updateButtonState(_currentMapId, 0.05)
		return
	var isMoveLeft := _endTouchPos.x <= _beganTouchPos.x
	var heso := -1 if isMoveLeft else 1
	var duration := 0.1
	# one step from where the drag started (JS: the step - the dragged angle, off a step when the rotation went the
	# other way or some moves were skipped)
	var rot := _beganRotation + absf(rad_to_deg(_mapAngleDistance)) * heso - _layoutMap.rotation_degrees
	var mapId := _getMapAfter() if isMoveLeft else _getMapBefore()
	_isChangingMap = true
	_destinateRotation = _layoutMap.rotation_degrees + rot
	var t := _newMapTween()
	_rotateBy(t, duration * 0.5, rot * 0.5, true)
	t.tween_callback(updateMapPosition.bind(isMoveLeft))
	_rotateBy(t, duration * 0.5, rot * 0.5, true)
	t.tween_callback(func(): _isChangingMap = false)
	updateButtonState(mapId, duration)
	_currentMapId = mapId
	updateBackground()


func onTouchCancelled() -> void:
	_trackingTouchId = null
	_snapBack()
	updateButtonState(_currentMapId, 0.1)  # changeMap(_currentMapId): the same map, only its buttons
	updateBackground()


## a drag left between two steps (back where it started, cancelled): back to the step it started from
func _snapBack() -> void:
	if _isChangingMap or is_equal_approx(_layoutMap.rotation_degrees, _beganRotation):
		return
	_isChangingMap = true
	_destinateRotation = _beganRotation
	var t := _newMapTween()
	_rotateBy(t, 0.1, _beganRotation - _layoutMap.rotation_degrees, true)
	t.tween_callback(func(): _isChangingMap = false)


# ──────────────────────── Helpers ────────────────────────

## TimeUtil.now() (seconds)
static func _now() -> float:
	return Time.get_ticks_msec() * 0.001


func _isMapSagaButton(n: Node) -> bool:
	while n:
		if n is MapSagaButton:
			return true
		n = n.get_parent()
	return false


func _newMapTween() -> Tween:
	if _mapTween and _mapTween.is_valid():
		_mapTween.kill()
	_mapTween = _layoutMap.create_tween()
	return _mapTween


## cc.rotateBy(duration, deltaAngle) [.easing(cc.easeSineInOut())]
func _rotateBy(t: Tween, duration: float, delta: float, ease_sine: bool) -> void:
	var tw := t.tween_property(_layoutMap, "rotation_degrees", delta, duration).as_relative()
	if ease_sine:
		tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## addChild(node, zOrder) for the layers behind the layout (z < 0): keep them ordered by z, before the layout
func _addChildZ(node: Node, z: int) -> void:
	node.set_meta(&"_z", z)
	add_child(node)
	var idx := 0
	for c in get_children():
		if c == node:
			continue
		if c.has_meta(&"_z") and int(c.get_meta(&"_z")) <= z:
			idx = c.get_index() + 1
	move_child(node, idx)


## ImageView centred and scaled to cover the layer (setScale(max(w / bw, h / bh)))
func _createBackgroundImage(node_name: String, file: String) -> TextureRect:
	var img := TextureRect.new()
	img.name = node_name
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if file != "":
		img.texture = ResMgr.getTexture(file)
	return img


## UIUtils.createSpine(atlas) + setAnimation(0, "idle", true)
func _createSpine(atlas: String) -> Node2D:
	var sp := SpineUtils.createFromAtlas(atlas)
	if sp == null:
		return Node2D.new()
	sp.get_animation_state().set_animation("idle", true, 0)
	return sp


## LobbyScene._addBroadcastLayer: scrolling broadcast bar above everything (z 10000 in Cocos, under popups here)
func _addBroadcastLayer() -> void:
	var layer := BroadcastLayer.new()
	layer.z_index = 99
	add_child(layer)

# ──────────────────────── Event menus (MenuLayer.js, event session) ────────────────────────

var _eventMenu: EventMenu = null
var _featureMenu: EventMenu = null


func _initEventMenu() -> void:
	var layout: Control = ui("_layoutEvent")
	_eventMenu = EventMenu.new()
	_eventMenu.name = "_eventMenu"
	layout.add_child(_eventMenu)
	_eventMenu.setType(EventMenu.Type.Event)
	_eventMenu.position = Vector2(layout.size.x * 0.5, 0)  # (width * 0.5, height) Cocos: top centre


func _initFeatureMenu() -> void:
	var layout: Control = ui("_layoutFeature")
	_featureMenu = EventMenu.new()
	_featureMenu.name = "_featureMenu"
	layout.add_child(_featureMenu)
	_featureMenu.setType(EventMenu.Type.Feature)
	_featureMenu.position = Vector2(layout.size.x * 0.5, 0)
	UIUtils.setCocosX(layout, GameUtils.getWinSize(self).x - 120)


## onEnterTransitionDidFinish: loadEvents() + EventActiveListNetworkHandler.refreshOnLobbyEnter()
func _onEnterTransitionDidFinishEvents() -> void:
	checkUnlockFeature()
	playMusic()
	checkAndAddIconMedalShopSale()
	# back from the room: the achievements fly to my avatar, the collected items to their buttons; then the session is over
	var fd := FreemodeData.getInstance()
	checkExpMinigameGained()
	checkAchievedAchievement(fd.getAllAchievementFinished().duplicate())
	var collected := fd.getCollectedItems().duplicate(true)
	get_tree().create_timer(0.2).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			checkItemCollected(collected))
	fd.resetSessionData()
	loadEvents()
	EventActiveListNetworkHandler.getInstance().refreshOnLobbyEnter()
	# refreshCycleHintEventsOnLobbyEnter (Event15's part waits for its port)
	ProphecyManager.getInstance().refreshCycleHintIfNeeded()
	# isNewAccount / in the tutorial: no lobby popups, JS continues the tutorial instead (a room again)
	if not TutorialManager.getInstance().checkContinueInLobby(self):
		_processCheckPopups()
	reqFeaturesInfo()
	LobbyModule.getInstance().getData()["timesEnterMenu"] = int(LobbyModule.getInstance().getData().get("timesEnterMenu", 0)) + 1


## MenuLayer.reqFeaturesInfo, each lobby enter (the login-only requests of it are in LoginManager.requestAfterLogin):
## the EndlessBoss general info holds the tutorial state (ENDLESS_BOSS_ENTER doesn't), without it every enter replays
## the tutorial; the purchase info is for the "Chế Tạo" red dot (ENDLESS_BOSS_INFO doesn't carry it); not the first
## enter: the inventory again (back from a room: the items used / bought there, so the next room's bar is the server's)
func reqFeaturesInfo() -> void:
	if UnlockFeatureData.getInstance().isFeatureUnlocked(UnlockFeatureData.FEATURE_ID.ENDLESS_BOSS):
		EndlessBossManager.getInstance().getNetwork().sendInfoRequest()
		EndlessBossManager.getInstance().getNetwork().sendPaymentPurchaseInfoRequest(false)
	if int(LobbyModule.getInstance().getData().get("timesEnterMenu", 0)) > 0:  # not isFirstTimeEnterMenu
		LobbyModule.getInstance().sendUpdateInventory()


## MenuLayer.loadEvents: menus from EventManager, the all-events drop-down shrinks to stay above the mini-game panel
func loadEvents() -> void:
	_eventMenu.loadEvents(EventManager.getInstance().getIcons(EventMenu.Type.Event), true)
	_featureMenu.loadEvents(EventManager.getInstance().getIcons(EventMenu.Type.Feature), true)
	var eventIcon := _eventMenu.getItem(EventConstant.EVENT_ID.EVENT_ALL) as AllEventItem
	if eventIcon:
		eventIcon.loadEvents(EventManager.getInstance().getEvents(), true)
		var posEvent := GameUtils.getWorldPosition(eventIcon)
		var posMiniGame := GameUtils.getWorldPosition(ui("_panelMiniGame"))
		var eventHeight := eventIcon.getTotalHeight()
		var k := (posEvent.y - posMiniGame.y) / eventHeight if eventHeight > 0 else 1.0
		if k < 1.0:
			_eventMenu.scale = Vector2(k, k)


# ──────────────────────── Offers (MenuLayer._initOffer / _syncOfferData, session bb) ────────────────────────

const OFFER_MENU_TYPES := [OfferConstant.TYPE.MAIN_MENU, OfferConstant.TYPE.ZALO_PAY, OfferConstant.TYPE.WHEEL]
var _offerIconContainer: OfferIconContainer = null


## the offer icons (main menu / ZLP / wheel offers) in the offer column 1, under the ranking icon
func _initOffer() -> void:
	OfferData.getInstance().setCurrType(OfferConstant.TYPE.MAIN_MENU)  # MenuLayer.onEnter (back from a mini-game)
	if _offerIconContainer:
		return
	var col: Control = ui("_layoutOffer1")
	_offerIconContainer = OfferIconContainer.new()
	_offerIconContainer.scale = Vector2.ONE * 0.9
	col.add_child(_offerIconContainer)
	OfferNetworkManager.getInstance().addDelegate(self)
	_syncOfferData()


func _syncOfferData() -> void:
	if _offerIconContainer == null:
		return
	_offerIconContainer.setIcons(OfferManager.getInstance().createIcons(OFFER_MENU_TYPES, false, 1.1, self))
	var col: Control = ui("_layoutOffer1")
	# LINEAR_VERTICAL (_setLayoutParam): each icon's scaled box centred, 10 above and below it (20 between two icons);
	# `top` = the bottom of the icon above, its bottom margin included
	var top := 0.0
	var ranking := col.get_node_or_null("_iconRanking")
	if ranking:
		top += 10 + RankingIcon.SIZE.y + 10
	elif is_instance_valid(_iconRankingCommon) and _iconRankingCommon.visible:
		top += 10 + _iconRankingCommon.size.y + 10
	var w := (col.size.x if col.size.x > 0 else 100.0)
	if is_instance_valid(_iconFishyBank):  # the piggy bank under the ranking icon, the offers under it
		# (an EventItem: top-left origin, scaled around its centre pivot -> its centre is position + pivot)
		# its FULL / % frame sits on the button's top edge, 21 px (scaled) above its 100 x 75 box: with the JS box
		# alone it touched the ranking icon's time (that pokes under its own box); the frame counts in the slot here
		var h: float = _iconFishyBank.size.y * _iconFishyBank.scale.y
		var above: float = maxf(h * 0.5, _fishyBankTopOverhang())
		_iconFishyBank.position = Vector2(w * 0.5, top + 10 + above) - _iconFishyBank.pivot_offset
		top += 10 + above + h * 0.5 + 10
	_offerIconContainer.position = Vector2(w * 0.5 - OfferConstant.ICON_WIDTH * 0.9 * 0.5, top + 10)
	_layoutZLPOfferIcon()  # (lobby session: the ZLP sale icon stays under the offers)


## the piggy's drawn top (its FULL / % frame) above its centre, scaled; 0 when the frame is hidden
func _fishyBankTopOverhang() -> float:
	var icon := _iconFishyBank as Event15Views.Icon
	if icon == null or icon._imgFrame == null or not icon._imgFrame.visible:
		return 0.0
	var frameTop: Vector2 = icon.get_global_transform().affine_inverse() * icon._imgFrame.get_global_rect().position
	return (icon.pivot_offset.y - frameTop.y) * icon.scale.y


func onOfferInfoResponse(r) -> void:
	if r.type == OfferConstant.TYPE.MAIN_MENU:
		_syncOfferData()


# ──────────────────────── Event15 piggy bank (MenuLayer._initFishyBank / refreshFishyBankIcon, session bb) ────────────────────────

var _iconFishyBank: Control = null


## _initFishyBank: the piggy bank icon in the offer column 1 while Event15 runs
func _initFishyBank() -> void:
	if not Event15Data.getInstance().isAvailable() or is_instance_valid(_iconFishyBank):
		return
	var icon := Event15Views.Icon.new(Event15Views.Icon.FROM.LOBBY)
	icon.name = "_iconFishyBank"
	icon.scale = Vector2.ONE * 0.75
	(ui("_layoutOffer1") as Control).add_child(icon)
	_iconFishyBank = icon
	_syncOfferData()  # the column again (ranking, piggy bank, offers)


## refreshFishyBankIcon (Event15Manager after EVENT15_INFO): gone when the event ends, made / synced otherwise
func refreshFishyBankIcon() -> void:
	if not Event15Data.getInstance().isAvailable():
		if is_instance_valid(_iconFishyBank):
			_iconFishyBank.queue_free()
		_iconFishyBank = null
		_syncOfferData()
		return
	if not is_instance_valid(_iconFishyBank):
		_initFishyBank()
	else:
		_iconFishyBank.syncData()


# ──────────────────────── Guild (MenuLayer._initGuildButton / guild popups of checkPopups) ────────────────────────

var _btnGuild: GuildIcon = null


## _initGuildButton: once the guild service is available, a GuildIcon joins the bottom bar
func _initGuildButton() -> void:
	if not GuildManager.getInstance().isAvailable():
		return
	if _btnGuild and is_instance_valid(_btnGuild):
		return
	_btnGuild = GuildIcon.create()
	_btnGuild.name = "_btnGuild"
	(ui("_layoutBot") as Control).add_child(_btnGuild)
	_layoutBotButtons()


func onGuildConnected() -> void:
	_initGuildButton()


func getBtnGuild() -> GuildIcon:
	return _btnGuild if _btnGuild and is_instance_valid(_btnGuild) else null


## _layoutBotButtons: the visible bottom buttons evenly spread (centres at (2i + 1) / 2n of the width), mid height
func _layoutBotButtons() -> void:
	var botButtons := []
	for n in ["_btnMail", "_btnMedalShop", "_btnQuest", "_btnInventory", "_btnFriend"]:
		botButtons.append(ui(n) if hasUi(n) else null)
	botButtons.append(_btnGuild)
	var visibleBtns := botButtons.filter(func(b): return b != null and is_instance_valid(b) and b.visible)
	var size_ := visibleBtns.size()
	for i in size_:
		var btn: Control = visibleBtns[i]
		var ax := 0.5 if size_ == 1 else (2.0 * i + 1) / (2.0 * size_)
		var w := btn.offset_right - btn.offset_left
		var h := btn.offset_bottom - btn.offset_top
		btn.anchor_left = ax
		btn.anchor_right = ax
		btn.anchor_top = 0.5
		btn.anchor_bottom = 0.5
		btn.offset_left = -w * 0.5
		btn.offset_right = w * 0.5
		btn.offset_top = -h * 0.5
		btn.offset_bottom = h * 0.5


func refreshRedDotGuild() -> void:
	if _btnGuild and is_instance_valid(_btnGuild):
		_btnGuild.updateReddot(GuildManager.getInstance().hasRedDot())


## _checkGuildIntroductionPopup: the guild introduction, once per user when the feature is open
## (removed from checkPopups' lobby queue)
func _checkGuildIntroductionPopup() -> void:
	if GuildManager.getInstance().hasIntroduction() and PopupManager.canPopup(POPUP_ID.GUILD_INTRODUCTION):
		_addFuncToQueue(_popupGuildIntroduction)


func _popupGuildIntroduction() -> void:
	PopupManager.markPopup(POPUP_ID.GUILD_INTRODUCTION)
	if GuildIntroductionLayer.showPopup(_checkFuncsQueue) < 0:
		_checkFuncsQueue()


## _checkGuildChangePositionPopup: promoted / demoted since the last session
func _checkGuildChangePositionPopup() -> void:
	if GuildManager.getInstance().checkChangePosition() and PopupManager.canPopup(POPUP_ID.GUILD_CHANGE_POSITION):
		_addFuncToQueue(_popupGuildChangePosition)


func _popupGuildChangePosition() -> void:
	PopupManager.markPopup(POPUP_ID.GUILD_CHANGE_POSITION)
	if GuildManager.getInstance().popupChangePosition(_checkFuncsQueue) < 0:
		_checkFuncsQueue()


## _checkGuildClaimRewardPopup: my daily gift request is completed (in a guild)
func _checkGuildClaimRewardPopup() -> void:
	var info := GuildManager.getInstance().getGuildCommonInfo()
	var hasPopup := info != null and info.hasDailyRequestGift()
	var hasGuild := GuildManager.getInstance().getMyGuildInfo() != null
	if hasPopup and hasGuild and PopupManager.canPopup(POPUP_ID.GUILD_CLAIM_REWARD):
		_addFuncToQueue(_popupGuildClaimReward)


## (the JS marks GUILD_CHANGE_POSITION here, kept)
func _popupGuildClaimReward() -> void:
	PopupManager.markPopup(POPUP_ID.GUILD_CHANGE_POSITION)
	if GuildManager.getInstance().popupRemindClaimGift(_checkFuncsQueue) < 0:
		_checkFuncsQueue()

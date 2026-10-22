## LuckyStarPopup — ported from src/game/luckyStar/view/LuckyStarPopup.js + LuckyStarPopup2.js (layout
## Ccs.LuckyStarPopup2: the JS always uses the "big gun" variant)
## The quest: catch N fish (fish image), with a gun of power P or more (gun + aura), in T minutes, the gifts; play
## (start + the room: map with the fish / gun change; lobby: join a room with the suggested power), refresh (gems).
## Next quest locked: its cool down and unlock with gems. Refreshes on LUCKY_STAR_INFO_UPDATED.
class_name LuckyStarPopup
extends PopupBehavior

var gunPower := 0
var isActive := true
var remain := 0.0
var _rewardNodes: Array = []
var _labelCooldown: Label = null
var _textPrice: TextWithIcon = null
var _txtContent1 = null


static func create() -> LuckyStarPopup:
	return LuckyStarPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.LuckyStarPopup2)
	_initPopup(180)
	set_process(false)
	var lbl = ui("_txtContent1")
	_txtContent1 = HtmlText.createFromText(lbl, true) if lbl is Label else lbl
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnPlay") as BaseButton).pressed.connect(_onBtnPlayClicked)
	(ui("_btnRefresh") as BaseButton).pressed.connect(_onBtnRefreshClicked)
	ui("_clippingCircle").clip_contents = true  # UIUtils.clippingCircleInner (rectangular here)
	_localize()


func _localize() -> void:
	_label("_txtPlay").text = Localization.text("LOGIN_PLAY_NOW")
	_label("_txtRefresh").text = Localization.text("TXT_REFRESH")
	_label("_txtReceive").text = Localization.text("TXT_LUCKY_STAR_REWARD")
	var title: Control = ui("_imgTitle")
	Utility.reloadImageTexture(title, "NgoisaohyVong2.png")
	var maxW := (ui("_imgPopup") as Control).size.x * 0.7
	if title.size.x > maxW:
		title.pivot_offset = title.size * 0.5
		title.scale = Vector2.ONE * (maxW / title.size.x)


func _label(n: String) -> Label:
	return ui(n) as Label


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, CustomEvent.LUCKY_STAR_INFO_UPDATED, func(_v = null): updateInfo())
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.HOPE_STAR, false)


## the centre of an anchored control in its parent (before any layout)
static func _centre(c: Control) -> Vector2:
	var ps := (c.get_parent() as Control).size
	return Vector2(c.anchor_left * ps.x + (c.offset_left + c.offset_right) * 0.5,
		c.anchor_top * ps.y + (c.offset_top + c.offset_bottom) * 0.5)


func _onBtnPlayClicked() -> void:
	var m := LuckyStarManager.getInstance()
	var info := m.getLuckyStarInfo()
	if info == null:
		var next := m.getLuckyStarNextInfo()
		if next and checkEnoughResourceToUnlock(next.getUnlockCost()):
			LuckyStarNetworkHandler.getInstance().sendLuckyStarUnlockRequest()
		return
	hide_popup()
	if not info.isStarted():
		LuckyStarNetworkHandler.getInstance().sendLuckyStarStartRequest()
	var rm := RoomModule.getInstance()
	if ScreenMgr.isInFreemodeScreen():
		var ms := MapSagaModule.getInstance()
		var fishId := info.getFishID()
		if not ms.isCurMapHasFish(fishId):
			var map = ms.getMapHaveFish(fishId, true)
			if map == null:
				map = ms.getMapHaveFish(fishId, false)
			var fmt := "<stroke = 2;#000000><color = #FFFF00> %s</color></stroke>"
			var mapName := fmt % MapSagaUtils.getMapName(map.getMapId()) if map else ""
			var fishName := fmt % QuestUtils.getFishName(fishId)
			var msg := StrUtils.formatStr(Localization.text("txt_lucky_star_not_fish"), [fishName, mapName])
			var popup = PopupManager.showPopupInform(msg, "emo_2.png", false, "star_not_fish",
				func(): MapSagaModule.getInstance().gotoMapHaveFish(fishId))
			if popup:
				popup.setRichTextEnabled(true)
				popup.setBtnCloseVisible(true)
			return
		var room = RoomScene.instance
		var cur: int = room.myGun.getPower() if room and room.myGun else 0
		if cur < gunPower:
			var gi := LuckyStarConstants.gunPowerToGunInfo(gunPower)
			rm.doChangeGun(gi["gunId"])
			rm.cmdSendSuperModeChange(gi["gunModeId"])
	else:
		if rm.has_method(&"setGunPowerSuggest"):
			rm.setGunPowerSuggest(gunPower)
		rm.sendIngameJoinRoom()


func _onBtnRefreshClicked() -> void:
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if info == null:
		return
	var me := LobbyModule.getInstance().getMyUserInfo()
	if float(me.get("ticket", 0)) < info.getRefreshCost():
		PopupManager.showPopupOutOfGem()
		return
	var maxGold := info.getMaxGold()
	if float(me.get("gold", 0)) > maxGold:
		var goldStr := "<stroke = 2;#000000><color = #FFFF00> %s</color></stroke>" % MeowUtils.numberToStringWithComma(maxGold)
		var msg := StrUtils.formatStr(Localization.text("txt_lucky_star_refresh_failed"), [goldStr])
		var popup = PopupManager.showPopupInform(msg, "emo_2.png", false, "refresh_failed")
		if popup:
			popup.setRichTextEnabled(true)
	else:
		LuckyStarNetworkHandler.getInstance().sendLuckyStarRefreshRequest()


func _removeRewardNodes() -> void:
	for n in _rewardNodes:
		if is_instance_valid(n):
			n.queue_free()
	_rewardNodes = []


func updateInfo() -> void:
	isActive = true
	var m := LuckyStarManager.getInstance()
	var info := m.getLuckyStarInfo()
	if info == null:
		isActive = false
		info = m.getLuckyStarNextInfo()
		if info == null:
			hide_popup()
			return
	if isActive:
		_label("_txtRefreshCost").text = str(info.getRefreshCost())
		var inProgress := info.getStatus() == LuckyStarConstants.STATUS_IN_PROGRESS
		ui("_btnRefresh").visible = not inProgress
		if inProgress:
			_label("_txtPlay").text = Localization.text("txt_continue")
		gunPower = info.getGunPower()
	else:
		ui("_btnRefresh").visible = false
		var serverTime := SystemModule.getInstance().getTimeServer() / 1000.0
		addLabelCoolDown(info.getCoolDown() - serverTime)
		addLabelUnlock(info.getUnlockCost())
	_setFishInfo(info.getFishID(), info.getFishAmount())
	_setGunPower(info.getGunPower())
	_setDuration(info.getDuration())
	_setReward(info.getListGift())


func _setFishInfo(fishId: int, fishAmount: int) -> void:
	var text := Localization.text("TXT_LUCKY_STAR_CONTENT_FISH").replace("@name@",
		"%d %s" % [fishAmount, Localization.text("fish_name_%d" % fishId)])
	text = HtmlText.richTextStrToHtmlStr(text)
	if _txtContent1 and _txtContent1.has_method(&"setString"):
		_txtContent1.setString(text)
	Utility.reloadImageTexture(ui("_imgFish"), ItemUtils.getIconLuckyStar(fishId))


func _setGunPower(power: int) -> void:
	var l := _label("_txtGunPower")
	l.text = "%s %s %s" % [Localization.text("TXT_LUCKY_STAR_CONTENT_GUN"),
		MeowUtils.formatNumber(power, 4, false), Localization.text("TXT_OR_MORE")]
	_fitLabel(l)
	_fitLabel(_label("_txtTime"))
	_setImgGunPower(power)


## ignoreContentAdaptWithSize(true): the label takes its text's width, same centre
static func _fitLabel(l: Label) -> void:
	l.clip_text = false
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	var w := l.get_minimum_size().x
	var cx := (l.offset_left + l.offset_right) * 0.5
	l.offset_left = cx - w * 0.5
	l.offset_right = cx + w * 0.5


## the gun of that power (its normalised gun + the super mode's aura)
func _setImgGunPower(power: int) -> void:
	var gi := LuckyStarConstants.gunPowerToGunInfo(power)
	var gunId := RoomModule.getInstance().getGunIdImage(gi["normalizeGunPower"])
	Utility.reloadImageTexture(ui("_imgGun"), RoomUtil.GUN_NAME + str(gunId) + ".png")
	var aura := RoomUtil.getGunAuraBySupermode(gi["gunModeId"])
	ui("_imgAura").visible = aura != ""
	if aura != "":
		Utility.reloadImageTexture(ui("_imgAura"), aura)


func _setDuration(seconds: int) -> void:
	_label("_txtTime").text = Localization.text("TXT_LUCKY_STAR_CONTENT_TIME").replace("@time@", str(seconds / 60))
	_fitLabel(_label("_txtTime"))  # ignoreContentAdaptWithSize: re-centred on its anchor for the new text (a longer
	# text would otherwise grow the label to the right only)


## the gifts: amount + icon centred, 65 apart, from y 119.34 (Cocos) of _layoutContent
func _setReward(giftList: Array) -> void:
	_removeRewardNodes()
	var parent: Control = ui("_layoutContent")
	var y := parent.size.y - 119.34
	for g in giftList:
		var label := Utility.createText(MeowUtils.numberToStringWithComma(g["amount"]), 62)
		var ls := Utility._settings(label)
		ls.font_color = Color8(250, 255, 110)
		ls.outline_color = Color8(111, 58, 5)
		ls.outline_size = 6
		label.size = label.get_minimum_size()
		parent.add_child(label)
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = ResMgr.getTexture(ItemUtils.getItemImage(g["itemID"]))
		var isz: Vector2 = icon.texture.get_size() if icon.texture else Vector2(60, 60)
		var s := LuckyStarConstants.getScaleIcon(g["itemID"])
		icon.size = isz
		icon.pivot_offset = isz * 0.5
		icon.scale = Vector2.ONE * s
		parent.add_child(icon)
		var w := label.size.x + isz.x * s
		var lx := parent.size.x * 0.5 - w * 0.5
		label.position = Vector2(lx, y - label.size.y * 0.5)
		icon.position = Vector2(lx + label.size.x + 5 + isz.x * 0.5 * s, y + 5) - isz * 0.5
		y += 65
		_rewardNodes.append(label)
		_rewardNodes.append(icon)


## the next quest's cool down under the play button (70 below, the "2" variant)
func addLabelCoolDown(time: float) -> void:
	remain = time
	if _labelCooldown == null:
		_labelCooldown = Utility.createText("", 45)
		var ls := Utility._settings(_labelCooldown)
		ls.font_color = Color.WHITE
		ls.outline_color = Color8(10, 83, 119)
		ls.outline_size = 6
		_labelCooldown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ui("_imgPopup").get_parent().add_child(_labelCooldown)
	var btn: Control = ui("_btnPlay")
	var c := _centre(btn) + Vector2(0, 70)
	_labelCooldown.set_meta(&"centre", c)
	_updateCooldownText()
	set_process(true)


func _updateCooldownText() -> void:
	_labelCooldown.text = TimeUtil.formatCountdownTime(max(remain, 0))
	_labelCooldown.size = _labelCooldown.get_minimum_size()
	var c: Vector2 = _labelCooldown.get_meta(&"centre", Vector2.ZERO)
	var popup: Control = ui("_imgPopup")
	_labelCooldown.position = Vector2(_centre(popup).x, c.y) - _labelCooldown.size * 0.5


func addLabelUnlock(numGem: int) -> void:
	var txt := _label("_txtPlay")
	txt.text = Localization.text("TXT_LUCKY_STAR_UNLOCK")
	if _textPrice == null:
		txt.position.y -= 15
		_textPrice = TextWithIcon.create(str(numGem), Utility.getNumberFont(), 25, "common_small_diamond.png")
		_textPrice.setColor(Color8(23, 71, 6))
		_textPrice.setIconScale(0.7)
		ui("_btnPlay").add_child(_textPrice)
	var btn: Control = ui("_btnPlay")
	_textPrice.position = Vector2(btn.size.x * 0.5, txt.position.y + txt.size.y * 0.5 + 30)


func _process(dt: float) -> void:
	remain -= dt
	if remain < 0:
		set_process(false)
		if isActive:
			LuckyStarNetworkHandler.getInstance().sendLuckyStarInfoRequest()
		hide_popup()
		return
	_updateCooldownText()


func checkEnoughResourceToUnlock(numGem: int) -> bool:
	if float(LobbyModule.getInstance().getMyUserInfo().get("ticket", 0)) < numGem:
		PopupManager.showPopupOutOfGem()
		hide_popup()
		return false
	return true


## the next quest was unlocked: play
func setUnlock() -> void:
	isActive = true
	set_process(false)
	if _labelCooldown:
		_labelCooldown.visible = false
	if _textPrice:
		_textPrice.visible = false
	var txt := _label("_txtPlay")
	txt.text = Localization.text("LOGIN_PLAY_NOW")
	if _textPrice:
		txt.position.y += 15
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if info:
		gunPower = info.getGunPower()


func getRewardNodes() -> Array:
	return _rewardNodes

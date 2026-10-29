## ButtonItemSkill — src/game/room/ui/item/ItemSkill.js: the item button of the room skill bar (room_button_skill_<id>),
## tap = use, hold 0.5 s = auto use (the "auto" badge), grey when it cannot be used.
## Free item trial (feat(free-item-trial)): while I hold the trial gun of the server, the trial items are free (the
## "Free" badge with the trial countdown instead of the amount) and usable without any left.
class_name ButtonItemSkill
extends TextureButton

const ID := ItemConstants.ITEM_ID
const ZOOM := -0.05

var item: ItemSkill
var itemId := 0
var lock := false
var isAutoUse := false
var _isItemEnabled := true
var _isActive := false
var _longPressTriggered := false
var _holdTimer: SceneTreeTimer = null
var _ended := false
var imgAutoUse: TextureButton
var _baseScale := Vector2.ZERO
var _scaleTween: Tween = null
var isFreeTrialSynthetic := false  # a quantity-0 button made only for the free trial (GuiSkillItemList)
var freeTrialBadge: Control = null
var txtFreeTrialTime: Label = null
var _freeTrialTimer: Timer = null
var _freeTrialRevealState = null  # {mouseFilter, color} while the item flies in (beginFreeTrialReveal)
var _revealTween: Tween = null  # action tag 10520


func _init(p_itemId: int = 0, p_quantity: float = 0) -> void:
	itemId = p_itemId
	var tex := ResMgr.getFrame(RoomUtil.ITEM_SKILL_NAME + str(itemId) + ".png")
	texture_normal = tex
	ignore_texture_size = false
	if tex:
		size = tex.get_size()
	pivot_offset = size * 0.5
	item = ItemSkill.new(itemId, p_quantity)
	item.setDelegate(self)
	add_child(item)
	item.position = Vector2(0, size.y - item.size.y)  # ItemSkill at (0, 0), Cocos bottom-left
	initAutoUse()
	initFreeTrialBadge()
	button_down.connect(_onTouchBegan)
	pressed.connect(func(): _ended = true; _onTouchEnded())
	button_up.connect(func():
		_scale(false)
		_ended = false
		(func(): if not _ended: _onTouchCancelled()).call_deferred())


func initAutoUse() -> void:
	imgAutoUse = TextureButton.new()
	imgAutoUse.name = "imgAutoUse"
	imgAutoUse.texture_normal = ResMgr.getFrame("room_button_auto_use.png")
	if imgAutoUse.texture_normal:
		imgAutoUse.size = imgAutoUse.texture_normal.get_size()
	imgAutoUse.position = Vector2(size.x * 0.5, size.y * (1 - 0.54)) - imgAutoUse.size * 0.5
	imgAutoUse.pressed.connect(func(): enableAutoUse(false))
	imgAutoUse.visible = false
	CCZOrder.addChild(self, imgAutoUse, 10)  # addChild(imgAutoUse, 10)


func setQuantity(q: float) -> void:
	if item:
		item.setQuantity(q)
	updateFreeTrialDisplay()


func getItemID() -> int:
	return itemId


## isFreeTrialItem: an active, not expired trial lists this item and I hold its gun (the timer goes on after a gun
## change, but the Free price / UI only shows on the trial gun the server confirmed)
func isFreeTrialItem() -> bool:
	var room := RoomScene.instance
	if room == null or room.myGun == null:
		return false
	var trial = RoomModule.getInstance().freeItemTrial
	if trial == null or int(trial.get("state", 0)) != ProtoEnum.ingame.FreeItemTrialState.FREE_ITEM_TRIAL_STATE_ACTIVE:
		return false
	if float(trial.get("expireAt", 0)) <= RoomModule.nowMs():
		return false
	if not (trial.get("freeItemIds", []) as Array).has(itemId):
		return false
	return int(trial.get("selectedGunPower", 0)) == room.myGun.getPower()


## initFreeTrialBadge: an 80 x 80 badge at the centre (Cocos points inside it, y up): the "Free" tag + its text
## turned -45 deg, the time frame + the countdown
func initFreeTrialBadge() -> void:
	const BADGE := Vector2(80, 80)
	freeTrialBadge = Control.new()
	freeTrialBadge.name = "freeTrialBadge"
	freeTrialBadge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	freeTrialBadge.size = BADGE
	freeTrialBadge.position = size * 0.5 - BADGE * 0.5
	var imgFreeTrial := TextureRect.new()
	imgFreeTrial.name = "imgFreeTrial"
	imgFreeTrial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imgFreeTrial.texture = ResMgr.getFrame("free_item_trial_tag_free.png")
	_placeBadgeChild(imgFreeTrial, imgFreeTrial.texture.get_size() if imgFreeTrial.texture else Vector2.ZERO, Vector2(28, 53))
	imgFreeTrial.scale = Vector2.ONE * 0.8
	var txtFreeTrial := Utility.createText(_capitalizeFirst(Localization.text("txt_free")), 20)  # createUTLabel(20)
	txtFreeTrial.name = "txtFreeTrial"
	Utility.setOutline(txtFreeTrial, Color8(180, 0, 0), 1)
	_placeBadgeChild(txtFreeTrial, Vector2(60, 30), Vector2(22, 62))
	txtFreeTrial.rotation_degrees = -45
	var imgFreeTrialTime := NinePatchRect.new()  # scale 9, 64 x 21, x 1.2
	imgFreeTrialTime.name = "imgFreeTrialTime"
	imgFreeTrialTime.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imgFreeTrialTime.texture = ResMgr.getFrame("free_item_trial_item_time.png")
	if imgFreeTrialTime.texture:
		var ts := imgFreeTrialTime.texture.get_size()
		imgFreeTrialTime.patch_margin_left = int(ts.x / 3)
		imgFreeTrialTime.patch_margin_right = int(ts.x / 3)
		imgFreeTrialTime.patch_margin_top = int(ts.y / 3)
		imgFreeTrialTime.patch_margin_bottom = int(ts.y / 3)
	_placeBadgeChild(imgFreeTrialTime, Vector2(64, 21), Vector2(40, 16.8))
	imgFreeTrialTime.scale = Vector2.ONE * 1.2
	txtFreeTrialTime = Utility.createText("", 20)  # createLabelNumber(20)
	txtFreeTrialTime.name = "txtFreeTrialTime"
	var numberFont := Utility.getNumberFont()
	if numberFont:
		Utility._settings(txtFreeTrialTime).font = numberFont
	Utility.setOutline(txtFreeTrialTime, Color8(140, 30, 10), 1)
	freeTrialBadge.add_child(txtFreeTrialTime)
	Utility.setCenter(txtFreeTrialTime, Vector2(40, 19.8), BADGE.y)
	CCZOrder.addChild(self, freeTrialBadge, 20)
	_freeTrialTimer = Timer.new()
	_freeTrialTimer.name = "freeTrialTimer"
	_freeTrialTimer.wait_time = 1.0
	_freeTrialTimer.timeout.connect(_updateFreeTrialCountdown)
	add_child(_freeTrialTimer)
	updateFreeTrialDisplay()


func _placeBadgeChild(c: Control, sz: Vector2, cocosCentre: Vector2) -> void:
	freeTrialBadge.add_child(c)
	c.size = sz
	c.pivot_offset = sz * 0.5
	c.position = Vector2(cocosCentre.x, freeTrialBadge.size.y - cocosCentre.y) - sz * 0.5


## StrUtils.capitalizeFirst
static func _capitalizeFirst(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1) if text.length() > 0 else text


## the Free badge waits for the item flight (else the target button turns Free before the icon lands)
func updateFreeTrialDisplay() -> void:
	if freeTrialBadge == null or item == null:
		return
	var room := RoomScene.instance
	var skillList: GuiSkillItemList = room.guiSkillItemList if room else null
	var revealPending := skillList != null and skillList.isFreeItemTrialRevealPending(itemId)
	var show := isFreeTrialItem() and not revealPending
	freeTrialBadge.visible = show
	_setNormalQuantityVisible(not show)
	_freeTrialTimer.stop()
	if show:
		_updateFreeTrialCountdown()
		if freeTrialBadge.visible and _freeTrialTimer.is_inside_tree():
			_freeTrialTimer.start()


## playFreeItemTrialRevealEffect: a jelly squash on arrival
func playFreeItemTrialRevealEffect() -> void:
	var s := scale
	if _revealTween and _revealTween.is_valid():
		_revealTween.kill()
	_revealTween = create_tween()
	_revealTween.tween_property(self, "scale", Vector2(s.x * 1.15, s.y * 0.88), 7 / 30.0)
	_revealTween.tween_property(self, "scale", Vector2(s.x * 0.92, s.y * 1.08), 6 / 30.0)
	_revealTween.tween_property(self, "scale", s, 5 / 30.0)


func _updateFreeTrialCountdown() -> void:
	var trial = RoomModule.getInstance().freeItemTrial
	var expireAt: float = float(trial.get("expireAt", 0)) if trial else 0.0
	var remainSeconds := maxf(0, (expireAt - RoomModule.nowMs()) / 1000.0)
	if remainSeconds <= 0 or not isFreeTrialItem():
		freeTrialBadge.visible = false
		_setNormalQuantityVisible(true)
		_freeTrialTimer.stop()
		var room := RoomScene.instance
		if remainSeconds <= 0 and isFreeTrialSynthetic and room and room.guiSkillItemList:
			room.guiSkillItemList._removeUnavailableFreeTrialItems()
		return
	txtFreeTrialTime.text = TimeUtil.toMMSS(ceilf(remainSeconds))


func _setNormalQuantityVisible(v: bool) -> void:
	var hasQuantity := item.quantity > 0 and itemId != ID.AUTO_SHOOT
	item.imageQuantity.visible = v and hasQuantity
	item.labelQuantity.visible = v and hasQuantity


## beginFreeTrialReveal: input off while the item flies, the look kept (the normal enable / disable flow would grey
## the button during the flight)
func beginFreeTrialReveal() -> void:
	if _freeTrialRevealState == null:
		_freeTrialRevealState = {"mouseFilter": mouse_filter, "color": self_modulate}
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	self_modulate = _freeTrialRevealState["color"]


func completeFreeTrialReveal() -> void:
	if _freeTrialRevealState == null:
		return
	mouse_filter = _freeTrialRevealState["mouseFilter"]
	_freeTrialRevealState = null


func setEnableItem(isEnabled: bool) -> void:
	if item and item.isCooldown():
		return
	if _freeTrialRevealState != null:
		self_modulate = _freeTrialRevealState["color"]
		return
	_isItemEnabled = isEnabled
	refreshAvailability()


## setColor(128 grey) when it cannot be used: the ccui.Button's own picture only (it cascades opacity, not colour:
## the item's rings / badge stay bright; a modulate greyed the remain time ring too)
func refreshAvailability() -> void:
	var on := _isItemEnabled and (item.enoughAmount() or isFreeTrialItem()) and not item.isUsing()
	self_modulate = Color.WHITE if on else Color8(128, 128, 128)


## setZoomScale(-0.05): relative to the scale the list gives (0.9), taken on press when no zoom tween runs
func _scale(down: bool) -> void:
	if _baseScale == Vector2.ZERO or (down and (_scaleTween == null or not _scaleTween.is_running())):
		_baseScale = scale
	if _scaleTween:
		_scaleTween.kill()
	_scaleTween = create_tween()
	_scaleTween.tween_property(self, "scale", _baseScale * ((1.0 + ZOOM) if down else 1.0), 0.05)


func _onTouchBegan() -> void:
	_scale(true)
	_longPressTriggered = false
	_holdTimer = get_tree().create_timer(0.5)
	var t := _holdTimer
	t.timeout.connect(func(): if _holdTimer == t: scheduleEnableAutoUse())
	EventBus.dispatchCustomEvent("FINISHED_HAND_TIPS", self)


func _onTouchEnded() -> void:
	_holdTimer = null
	if lock:
		return
	if _longPressTriggered:
		_longPressTriggered = false
		return
	if not isAutoUse or (not item.enoughAmount() and not isFreeTrialItem()):
		useItem(false)


func _onTouchCancelled() -> void:
	_holdTimer = null
	if lock:
		return
	_longPressTriggered = false


## hold 0.5 s: auto use (not for defrost / summon boss / auto shoot, nor a 2nd buff item)
## (GuiBuffItemList.haveBuffGoldAutoUse is read but unused in the JS)
func scheduleEnableAutoUse() -> void:
	if item == null or lock:
		return
	if not item.enoughAmount() and not isFreeTrialItem():
		_longPressTriggered = true
		return
	var room := RoomScene.instance
	var isBuffItem := ItemsManager.getInstance().checkFreemodeBuffItem(itemId)
	var haveSkillBuffAutoUse: bool = room != null and room.guiSkillItemList != null and room.guiSkillItemList.haveSkillBuffAutoUse()
	if (isBuffItem and haveSkillBuffAutoUse) or itemId in [ID.DEFROST, ID.SUMMON_BOSS, ID.AUTO_SHOOT]:
		return
	_longPressTriggered = true
	enableAutoUse(true)
	useItem(false)


func updateLock(v: bool) -> void:
	lock = v


func getAmount() -> float:
	return item.quantity if item else 0.0


func updateItemFactor() -> void:
	if item:
		item.updateItemFactor()
		if _freeTrialRevealState != null:
			self_modulate = _freeTrialRevealState["color"]
			return
		refreshAvailability()


func isUsing() -> bool:
	return item != null and item.isUsing()


func canChangSuperMode() -> bool:
	return item == null or item.canChangSuperMode()


func enableAutoUse(enable: bool) -> void:
	isAutoUse = enable
	imgAutoUse.visible = enable


## useItem(isActiveFromAuto): bombs open, timed items / buffs go to the server
## an empty item tapped: the medal shop quick buy when it sells it, else the "not enough" notice
## TODO(GĐ2): auto shoot popup, tutorial hint
func useItem(isActiveFromAuto: bool) -> void:
	var room := RoomScene.instance
	if item == null:
		return
	if not item.enoughAmount() and not isFreeTrialItem():
		var isManualClick := not isActiveFromAuto and not _longPressTriggered
		enableAutoUse(false)
		if not isManualClick:
			return
		if MedalShopData.getInstance().hasQuickBuyItem(itemId):
			if room:
				MedalShopQuickBuyPopup.showPopup(room)  # RoomModule.showMedalShopQuickBuy
		elif room:
			room.toastNotifyMess(Localization.text("TXT_MESS_NOT_ENOUGHT_ITEM"), Vector2(RoomUtil.WIN_SIZE.x * 0.5, RoomUtil.WIN_SIZE.y * 0.87), 1.0)
		return
	var source := 1 if isAutoUse else 0
	match itemId:
		ID.BOMB, ID.BOMB_5:
			if item.remainTime <= 0:
				RoomModule.getInstance().cmdSendIngameOpenBomb(itemId, source)
				UserData.setBoolFromKey("hint_item_buff", true)
		ID.TRACKER, ID.FREEZE, ID.X2EXP, ID.ANTI_BOMB, ID.DEFROST:
			sendUseItem(source, isActiveFromAuto)
		ID.BUFF_25, ID.BUFF_50, ID.BUFF_100, ID.SPEED_UP:
			if room and room.myGun:
				var g := room.myGun
				var haveBuffGold := (not ItemsManager.getInstance().checkFreemodeBuffGoldItem(itemId)) and g.haveBuffGold
				if g.haveBuff() or haveBuffGold or g.isUsingItem(ID.SPEED_UP):
					return
			sendUseItem(source, isActiveFromAuto)
		ID.SUMMON_BOSS:  # once per wave (item val2), the Event16 theme's fish
			if EffectSummonBoss.checkCanUse():
				sendUseItem(source, isActiveFromAuto)
			elif room:
				var s := Localization.text("notice_summon_boss_limit_using").replace("@num@", str(EffectSummonBoss.getLimitPerWave())) 					.replace("@fishName@", Event16Manager.getInstance().getConfig().getFishName())
				room.toastNotifyMess(s, Vector2(RoomUtil.WIN_SIZE.x * 0.5, RoomUtil.WIN_SIZE.y * 0.87), 1.0)
		ID.AUTO_SHOOT:
			pass  # the JS opened AutoShootPopup (the shop's auto shoot packs): dropped, not ported


func sendUseItem(source: int, isActiveFromAuto: bool) -> void:
	if item and item.remainTime <= 0:
		var myId: int = LobbyModule.getInstance().getMyUserInfo()["userId"]
		RoomModule.getInstance().cmdSendIngameUseItem(myId, itemId, source)
		UserData.setBoolFromKey("hint_item_buff", true)
		if itemId == ID.TRACKER and RoomScene.instance:
			RoomScene.instance.setIsAutoUseTracker(isActiveFromAuto)


func delayToUseItem(t: float, isActiveFromAuto: bool) -> void:
	get_tree().create_timer(t).timeout.connect(func(): if is_instance_valid(self): useItem(isActiveFromAuto))


func active() -> void:
	_isActive = true
	item.active()


func deactive() -> void:
	_isActive = false
	item.deactive()

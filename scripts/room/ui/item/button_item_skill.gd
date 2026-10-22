## ButtonItemSkill — src/game/room/ui/item/ItemSkill.js: the item button of the room skill bar (room_button_skill_<id>),
## tap = use, hold 0.5 s = auto use (the "auto" badge), grey when it cannot be used.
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


func getItemID() -> int:
	return itemId


func setEnableItem(isEnabled: bool) -> void:
	if item and item.isCooldown():
		return
	_isItemEnabled = isEnabled
	refreshAvailability()


## setColor(128 grey) when it cannot be used (Widget colour cascades to the item)
func refreshAvailability() -> void:
	var on := _isItemEnabled and item.enoughAmount() and not item.isUsing()
	modulate = Color.WHITE if on else Color8(128, 128, 128)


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
	if not isAutoUse or not item.enoughAmount():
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
	if not item.enoughAmount():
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
	if not item.enoughAmount():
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
			PopupManager.showPopupUnavailable()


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

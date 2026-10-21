## MapSagaQuestMilestone — ported from src/game/map-saga/view/info/MapSagaQuestMilestone.js
## One unlock condition row of the map info popup (layout Ccs.MapSagaQuestMilestone); origin = row centre.
## VIP gold / platinum conditions open the membership popup (MemberShipModule; not available without a card).
class_name MapSagaQuestMilestone
extends BaseNode

const SIZE := Vector2(432, 73)
const CONDITION := MapSagaConstants.CONDITION

var _data: MapSagaCondition = null
var _roomType: int = RoomConstants.ROOM_TYPE.NONE
var _txtDescription: CustomRichText = null
var _unlocking := false


static func create() -> MapSagaQuestMilestone:
	return MapSagaQuestMilestone.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MapSagaQuestMilestone)
	_initState()
	_initEvents()
	_txtDescription = CustomRichText.createFromText(ui("_txtDescription"))
	_localize()


func _localize() -> void:
	(ui("_txtBuy") as Label).text = Localization.text("txt_buy")
	(ui("_txtUnlock") as Label).text = Localization.text("txt_quick_play")
	TextUtils.fitTextWidth(ui("_txtUnlock"), 90)
	var btnBuy: Control = ui("_btnBuy")
	TextUtils.fitTextWidth(ui("_txtBuy"), btnBuy.size.x * btnBuy.scale.x * 0.9)


func _initState() -> void:
	(ui("_imgMilestone") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


func _initEvents() -> void:
	var img: Control = ui("_imgMilestone")
	img.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				img.scale = Vector2(0.98, 0.98)
			else:
				img.scale = Vector2.ONE
				if Rect2(Vector2.ZERO, img.size).has_point(e.position):
					redirectToFeature())


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnUnlock"):
		_onBtnUnlockClicked()
	elif sender == ui("_btnBuy"):
		redirectToFeature()


func _onBtnUnlockClicked() -> void:
	var unlockCurrency := _data.getUnlockCurrency()
	if not LobbyModule.getInstance().checkResource(unlockCurrency.currency, unlockCurrency.price):
		PopupManager.showPopupNotEnoughCurrency(unlockCurrency.currency)
	else:
		MapSagaNetworkHandler.getInstance().sendMapSagaUnlockConditionRequest(_roomType, _data.getCondition())


func redirectToFeature() -> void:
	var questId := _data.getCondition() if _data else -1
	var module := MapSagaModule.getInstance()
	match questId:
		CONDITION.VIP_GOLD_AT_LEAST, CONDITION.VIP_PLATINUM_AT_LEAST:
			module.hideAllPopups()
			var memberShipModule := MemberShipModule.getInstance()
			if memberShipModule.isActive():
				memberShipModule.showPopup()
			else:
				memberShipModule.showNotAvailablePopup()
		CONDITION.CATCH_WEALTH_FISH, CONDITION.CATCH_DRAGON, CONDITION.CATCH_FOX, CONDITION.CATCH_PHOENIX:
			RoomModule.getInstance().sendIngameJoinRoom()
		CONDITION.CATCH_BOSS_LION:
			var map := module.getMapData(RoomConstants.ROOM_TYPE.VIP_GOLD)
			if map and map.isEnabled() and map.isUnlocked():
				RoomModule.getInstance().sendIngameJoinExtendRoom(RoomConstants.ROOM_TYPE.VIP_GOLD)
		CONDITION.CATCH_KING_DRAGON:
			var map := module.getMapData(RoomConstants.ROOM_TYPE.DRAGON_PALACE)
			if map and map.isEnabled() and map.isUnlocked():
				RoomModule.getInstance().sendIngameJoinExtendRoom(RoomConstants.ROOM_TYPE.DRAGON_PALACE)


func setInfo(roomType: int, info: MapSagaCondition) -> void:
	_data = info
	_roomType = roomType
	var questId := info.getCondition()
	var questIcon := MapSagaUtils.getQuestIcon(questId)
	var questDescription := MapSagaUtils.getQuestDescription(roomType, questId)
	match questId:
		CONDITION.CATCH_WEALTH_FISH, CONDITION.CATCH_DRAGON, CONDITION.CATCH_KING_DRAGON, CONDITION.CATCH_BOSS_LION, \
				CONDITION.CATCH_FOX, CONDITION.CATCH_PHOENIX:
			questDescription = questDescription.replace("@num@", MapSagaQuestIcon._num(info.getUnlockValue()))
		CONDITION.VIP_GOLD_AT_LEAST, CONDITION.VIP_PLATINUM_AT_LEAST:
			ui("_btnBuy").visible = not info.hasDone()
	_txtDescription.setString(questDescription)
	UIUtils.loadTexture(ui("_imgIconQuest"), questIcon)
	var bgWidth: float = (ui("_imgProgressBg") as Control).size.x
	if info.hasDone():
		_setProgressWidth(bgWidth)
		(ui("_txtProgress") as Label).text = Localization.text("txt_done")
	else:
		_setProgressWidth(clampf(info.getPercent(), 0, 100) * 0.01 * bgWidth)  # GameUtils.formatPercent
		(ui("_txtProgress") as Label).text = "%s/%s" % [MapSagaQuestIcon._num(info.getCurrentValue()), MapSagaQuestIcon._num(info.getUnlockValue())]
	var unlockCurrency := _data.getUnlockCurrency()
	if unlockCurrency.canUseCurrencyToUnlock() and not info.hasDone():
		ui("_btnUnlock").visible = true
		ui("_btnBuy").visible = false
		(ui("_txtCurrency") as Label).text = MeowUtils.formatNumber(unlockCurrency.price, 7, true)
		UIUtils.loadTexture(ui("_imgCurrency"), ItemUtils.getItemImage(unlockCurrency.currency))
	else:
		ui("_btnUnlock").visible = false


func getConditionId() -> int:
	return _data.getCondition() if _data else CONDITION.NONE


## Progress bar fills 10 px per frame up to full (schedule(scheduleUnlock)), unlock button shrinks away
func unlock() -> void:
	_unlocking = true
	var btn: BaseButton = ui("_btnUnlock")
	btn.disabled = true
	btn.pivot_offset = btn.size * 0.5
	btn.create_tween().tween_property(btn, "scale", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


func _process(_dt: float) -> void:
	if _unlocking:
		scheduleUnlock()


func scheduleUnlock() -> void:
	var bgWidth: float = (ui("_imgProgressBg") as Control).size.x
	var w := _progressWidth()
	if w >= bgWidth:
		_unlocking = false
		return
	w = minf(w + 10, bgWidth)
	_setProgressWidth(w)
	var maxValue := _data.getUnlockValue()
	var currentValue := floori(w * maxValue / bgWidth)
	(ui("_txtProgress") as Label).text = "%d/%s" % [currentValue, MapSagaQuestIcon._num(maxValue)]


func _progressWidth() -> float:
	return (ui("_imgProgress") as Control).size.x


## _imgProgress.width = w (left edge fixed)
func _setProgressWidth(w: float) -> void:
	var p: Control = ui("_imgProgress")
	p.anchor_right = p.anchor_left
	p.offset_right = p.offset_left + w

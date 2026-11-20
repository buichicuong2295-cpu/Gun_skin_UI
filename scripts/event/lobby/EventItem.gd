## EventItem — ported from src/game/lobby/ui/EventItem.js (base EventItem + EventItem.create)
## A lobby event icon: button from a sprite frame, countdown text under it, red dot. The Control is the Cocos
## widget: size = getDefaultSize(), pivot = centre (anchor 0.5, 0.5); children are placed with Cocos coordinates
## of the widget (y up) through _place().
## Subclasses: AllEventItem (lobby/AllEventItem.gd), Event30Icon (event30/Event30Icon.gd).
## TODO: icons of the events / features not ported yet (EventItem.create falls back to the empty base item).
class_name EventItem
extends Control

const EID := EventConstant.EVENT_ID

var _id: int = 0
var _remainTime: float = 0
var _timeText: Label = null
var _btn: TextureButton = null
var _reddot: TextureRect = null
var _ticking := false
var _tickAcc := 0.0


static func create(id: int) -> EventItem:
	match id:
		EID.SKIN_PUZZLE_DEMO:
			return load("res://scenes/event/skin_puzzle_demo/lobby_icon.gd").new() as EventItem
		EID.STREAK:
			return EventItemStreak.new()
		EID.LUCKY_STAR:
			return EventItemLuckyStar.new()
		EID.EVENT_01:
			return EventItemAccumulate.new()
		EID.EVENT_22:
			return Event22Item.new()
		EID.EVENT_16:
			return Event16Item.new()
		EID.EVENT_30:
			return Event30Icon.new()
		EID.EVENT_15:
			return Event15Views.Icon.new(0)
		EID.EVENT_23:
			return Event23Widgets.Icon.new()
		EID.EVENT_24:
			return Event24Widgets.Icon.new()
		EID.EVENT_25:
			return Event25Layer.Item.new()
		EID.EVENT_27:
			return Event27Views.Icon.new()
		EID.EVENT_28:
			return Event28Widgets.Icon.new()
		EID.EVENT_37:
			return Event37Widgets.Icon.new()
		EID.EVENT_31:
			return Event31Views.Item.new()
		EID.EVENT_33:
			return Event33Views.Icon.new()
		EID.EVENT_35:
			return Event35Widgets.Icon.new()
		EID.EVENT_36:
			return Event36Icon.new()
		EID.PROPHECY:
			return ProphecyManager.getInstance().createIcon() as EventItem
		EID.EVENT_ALL:
			return AllEventItem.new()
	return EventItem.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = getDefaultSize()
	pivot_offset = size * 0.5
	_addBtn()
	_addTime()
	_addRedDot()
	adjust()


func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.EARN_TOKEN_EVENT, func(_d = null): _onEarnToken())


## Cocos point (y up, widget space) of a child's anchor point
func _place(node: Control, x: float, y: float) -> void:
	node.position = Vector2(x, size.y - y) - node.pivot_offset


func _cocosPos(node: Control) -> Vector2:
	return Vector2(node.position.x + node.pivot_offset.x, size.y - node.position.y - node.pivot_offset.y)


func _addBtn() -> void:
	var fileName := getBtnFileName()
	_btn = TextureButton.new()
	_btn.name = "_btn"
	var tex := ResMgr.getTexture(fileName) if fileName != "" else null
	_btn.texture_normal = tex
	_btn.ignore_texture_size = true
	_btn.stretch_mode = TextureButton.STRETCH_SCALE
	_btn.size = tex.get_size() if tex else Vector2.ZERO
	_btn.pivot_offset = _btn.size * 0.5
	add_child(_btn)
	_place(_btn, size.x * 0.5, size.y * 0.5)
	# setPressedActionEnabled(true) + setZoomScale(-0.05)
	_btn.button_down.connect(func():
		Sound.playSoundEffect(SoundEffects.button_click)
		var b: Vector2 = _btn.get_meta(&"_base", _btn.scale)
		_btn.set_meta(&"_base", b)
		_btn.create_tween().tween_property(_btn, "scale", b * 0.95, 0.05))
	_btn.button_up.connect(func():
		_btn.create_tween().tween_property(_btn, "scale", _btn.get_meta(&"_base", Vector2.ONE), 0.05))
	_btn.pressed.connect(func(): onBtnClicked(_btn))


func _setBtnScale(s: float) -> void:
	_btn.scale = Vector2(s, s)
	_btn.set_meta(&"_base", _btn.scale)


func _addTime() -> void:
	var fontSize := 24
	if GC.DEFAULT_LANGUAGE == LangsConfig.TH or GC.DEFAULT_LANGUAGE == LangsConfig.MM:
		fontSize = 20
	_timeText = Utility.createText("00:00:00", fontSize)
	_timeText.name = "_timeText"
	if GC.DEFAULT_LANGUAGE == LangsConfig.RU:
		_timeText.label_settings.font = Utility.getNumberFont()
	LabelStyle.setTextColor(_timeText, Color8(255, 251, 145))
	LabelStyle.enableOutline(_timeText, Color8(96, 67, 19), 3)
	add_child(_timeText)
	_setTimeTextPos(size.x * 0.5, 0)
	_timeText.visible = false


## anchor (0.5, 0): the text's bottom-centre sits on the Cocos point
func _setTimeTextPos(x: float, y: float) -> void:
	_timeText.set_meta(&"_bottom", Vector2(x, size.y - y))
	_layoutTimeText()
	if not _timeText.resized.is_connected(_layoutTimeText):
		_timeText.resized.connect(_layoutTimeText)


func _layoutTimeText() -> void:
	var b: Vector2 = _timeText.get_meta(&"_bottom")
	_timeText.size = _timeText.get_combined_minimum_size()
	_timeText.position = b - Vector2(_timeText.size.x * 0.5, _timeText.size.y)


func _timeTextY() -> float:
	return size.y - (_timeText.get_meta(&"_bottom") as Vector2).y


func _addRedDot() -> void:
	_reddot = TextureRect.new()
	_reddot.name = "_reddot"
	_reddot.texture = ResMgr.getTexture("common_reddot.png")
	_reddot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _reddot.texture:
		_reddot.size = _reddot.texture.get_size()
	_reddot.pivot_offset = _reddot.size * 0.5
	add_child(_reddot)
	_place(_reddot, size.x * 0.5 + _btn.size.x * 0.42, size.y * 0.5 + _btn.size.y * 0.35)
	_reddot.visible = false


func lockPresses() -> void:
	_btn.disabled = true


func unlockPresses() -> void:
	_btn.disabled = false


func _process(dt: float) -> void:
	if not _ticking:
		return
	_tickAcc += dt
	if _tickAcc >= 0.5:  # schedule(updateRemainTime, 1/2)
		updateRemainTime(_tickAcc)
		_tickAcc = 0


func updateRemainTime(dt: float) -> void:
	_remainTime -= dt
	if _remainTime <= 0:
		if _remainTime < -2:
			setWhenTimeOut()
	else:
		_timeText.text = TimeUtil.formatCountdownTime(_remainTime)
		TextUtils.fitTextWidth(_timeText, 110)


func onBtnClicked(_sender = null) -> void:
	pass


## show(): meow.cc.actionMaker.showPopup
func showItem() -> void:
	visible = true
	ActionGame.showPopup(self)


func getId() -> int: return _id
func setId(id: int) -> void: _id = id


func setTime(remainTime: float) -> void:
	_remainTime = remainTime
	if haveTime() and _timeText:
		_timeText.visible = true
		updateRemainTime(0)
		_ticking = true


func setWhenTimeOut() -> void:
	_remainTime = 0
	_ticking = false
	var menu = EventManager.getInstance().getEventMenu()
	if menu:
		menu.removeItem(_id)


func getBtnFileName() -> String:
	return ""


## override me
func adjust() -> void:
	pass


func haveTime() -> bool:
	return _remainTime > 0


func getDefaultSize() -> Vector2:
	return Vector2(99, 99)


func setRedDotVisible(v: bool) -> void:
	if is_instance_valid(_reddot):
		_reddot.visible = v


func setEnableTouch(b: bool) -> void:
	_btn.disabled = not b


func getReddot() -> TextureRect:
	return _reddot


func reset() -> void:
	_timeText.visible = false


func getIconScaleY() -> float:
	return _btn.scale.y


func _onEarnToken() -> void:
	pass

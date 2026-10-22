## GuildChatEmoIcon — ported from src/game/guild/view/guild-message/GuildChatEmoPanel.js (GuildChatEmoIcon)
## An emoticon of the emo panel (centred on this node's origin): a tap sends it as a chat (cooldown starts) and
## calls the touched callback (the panel hides).
class_name GuildChatEmoIcon
extends Control

var _emo: TextureRect = null
var _index := 0
var _onTouchedFunc := Callable()


static func create() -> GuildChatEmoIcon:
	var e := GuildChatEmoIcon.new()
	e._initChild()
	e._initEvent()
	return e


func _initChild() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_emo = TextureRect.new()
	_emo.texture = ResMgr.getTexture("emo_2.png")
	add_child(_emo)
	_fitEmo()


func _fitEmo() -> void:
	var s := _emo.texture.get_size() if _emo.texture else Vector2(100, 100)
	_emo.size = s
	_emo.pivot_offset = s * 0.5
	_emo.position = -s * 0.5


func _initEvent() -> void:
	_emo.mouse_filter = Control.MOUSE_FILTER_STOP
	_emo.gui_input.connect(_onEmoTouched)


func _onEmoTouched(e: InputEvent) -> void:
	var isTouch := e is InputEventScreenTouch
	if not (isTouch or (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)):
		return
	if e.pressed:
		_emo.scale = Vector2.ONE * 0.975
		return
	_emo.scale = Vector2.ONE
	var pos: Vector2 = e.position
	if not Rect2(Vector2.ZERO, _emo.size).has_point(pos):
		return  # TOUCH_CANCELED
	_onChat()
	if _onTouchedFunc.is_valid():
		_onTouchedFunc.call(self)


func _onChat() -> void:
	_dispatchEvent()
	GuildNetworkHandler.getInstance().sendGuildChatRequest(GuildConstants.MESSAGE_TYPE.CHAT_EMO, getEmoString())


func _dispatchEvent() -> void:
	var guildNewsPopup = GuildManager.getInstance().getGuildNewsPopup()
	if guildNewsPopup and is_instance_valid(guildNewsPopup):
		guildNewsPopup.onMeChat()


func setOnTouchedFunc(f: Callable) -> void:
	_onTouchedFunc = f


func setEmo(index: int) -> void:
	_index = index
	var tex := ResMgr.getTexture(getEmoString())
	if tex:
		_emo.texture = tex
		_fitEmo()


func getEmoString() -> String:
	return "emo_" + str(_index) + ".png"


func getIndex() -> int:
	return _index

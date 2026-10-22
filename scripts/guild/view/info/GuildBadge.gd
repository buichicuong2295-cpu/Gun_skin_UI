## GuildBadge — ported from src/game/guild/view/guild-info/GuildChooseBadgePopup.js (GuildBadge): one badge of the
## badge chooser (scale 0.95, pressed 0.975 -> 1, tap = chosen). Zero-size node: its origin is the badge's centre.
class_name GuildBadge
extends Control

var _badge: TextureRect = null
var _index := 0
var _onTouchedFunc := Callable()


static func create() -> GuildBadge:
	var b := GuildBadge.new()
	b._init_()
	return b


func _init_() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge = TextureRect.new()
	_badge.name = "_badge"
	_badge.texture = ResMgr.getTexture("guild_badge_2.png")
	if _badge.texture:
		_badge.size = _badge.texture.get_size()
	_badge.pivot_offset = _badge.size * 0.5
	_badge.position = -_badge.size * 0.5
	_badge.scale = Vector2.ONE * 0.95
	_badge.mouse_filter = Control.MOUSE_FILTER_STOP
	_badge.gui_input.connect(_onBadgeTouched)
	add_child(_badge)


func _onBadgeTouched(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		_badge.scale = Vector2.ONE * 0.975
		return
	_badge.scale = Vector2.ONE
	if Rect2(Vector2.ZERO, _badge.size).has_point(event.position) and _onTouchedFunc.is_valid():
		Sound.playSoundEffect(SoundEffects.button_click)
		_onTouchedFunc.call(self)


func setOnTouchedFunc(f: Callable) -> void:
	_onTouchedFunc = f


func setBadge(badge: int) -> void:
	_index = badge
	var tex := ResMgr.getTexture(GuildUtils.getGuildBadgeFile(_index))
	if tex:
		_badge.texture = tex
		_badge.size = tex.get_size()
		_badge.pivot_offset = _badge.size * 0.5
		_badge.position = -_badge.size * 0.5


func getBadgeIndex() -> int:
	return _index

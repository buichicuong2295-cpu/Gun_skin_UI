## Gun — ported from src/game/room/logic/Gun.js (cannon image of a seat; gun skins come later)
## Zero-size node: the cannon image starts at x = 0 and is centred on y = 0 (JS gunNode at (width / 2, 0), anchor 0.5).
## Gun skins: GunSkin (spine, from gun_skin_config.json). Boss / bankrupt stickers.
class_name Gun
extends Control

const IDLE_NAME := "Idle"
const ATTACK_NAME := "Attack"

var gunNode: TextureRect
var _gunSkin = null
var _event_skin_art: Sprite2D
var _type := -1
var _userId := -1
var _bonusAttackSpeed := 0.0
var _superModeId := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	gunNode = TextureRect.new()
	gunNode.name = "gunNode"
	gunNode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gunNode.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(gunNode)


func changeGun(gunId: int) -> void:
	var tex := ResMgr.getTexture(RoomUtil.getGunImageResById(gunId))
	if tex == null:
		return
	gunNode.texture = tex
	gunNode.size = tex.get_size()
	gunNode.position = Vector2(0, -tex.get_size().y * 0.5)
	if is_instance_valid(_event_skin_art) and _event_skin_art.visible:
		_fit_event_skin_art()


## setGunSkin(type, chair): a spine skin replaces the cannon picture (-1 = the normal cannon)
var _chair := 0


func setGunSkin(type: int, chair: int = 0) -> void:
	_type = type
	_chair = chair
	if _gunSkin and is_instance_valid(_gunSkin):
		_gunSkin.queue_free()
	_gunSkin = null
	if _type < 0:
		gunNode.visible = true
		refresh_event_skin_art()
		return
	_gunSkin = GunSkin.create(type, chair, _superModeId)
	if _gunSkin:
		_gunSkin.setUserId(_userId)
		gunNode.visible = false
		add_child(_gunSkin)
	else:
		gunNode.visible = true
	refresh_event_skin_art()


func refresh_event_skin_art() -> void:
	var room := RoomScene.instance
	var art: Texture2D
	var costume := ""
	if (PrototypeQA.enabled() or (OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX)) and is_instance_valid(room) and _userId > 0 and _userId == room.myUserId:
		var skin: Dictionary = load("res://scenes/event/skin_puzzle_demo/variant_art.gd").equipped_gun_skin(load("res://scenes/event/skin_puzzle_demo/progress.gd").shared())
		if skin.has("spine_skin"):
			if _type == int(skin["base_id"]):
				costume = str(skin["spine_skin"])
		else:
			art = skin.get("art")
	apply_costume_skin(costume)
	if art == null and not is_instance_valid(_event_skin_art):
		return
	if art != null:
		if not is_instance_valid(_event_skin_art):
			_event_skin_art = Sprite2D.new()
			_event_skin_art.name = "EventGunSkinArt"
			add_child(_event_skin_art)
		_event_skin_art.texture = art
		_fit_event_skin_art()
	_event_skin_art.visible = art != null
	gunNode.visible = art == null and not is_instance_valid(_gunSkin)
	if is_instance_valid(_gunSkin):
		_gunSkin.visible = art == null


func apply_costume_skin(skin_name: String) -> void:
	if is_instance_valid(_gunSkin):
		_gunSkin.set_costume_skin(skin_name)


func get_costume_skin() -> String:
	return _gunSkin._costumeSkin if is_instance_valid(_gunSkin) else ""


func _fit_event_skin_art() -> void:
	var size := _event_skin_art.texture.get_size()
	var width := maxf(70.0, getGunWidth())
	_event_skin_art.scale = Vector2.ONE * minf(width * 1.15 / size.x, 125.0 / size.y)
	_event_skin_art.position.x = width * 0.45


func idle() -> void:
	if _type != -1 and _gunSkin:
		_gunSkin.playAnimIdle()


func attack() -> void:
	if _type != -1 and _gunSkin:
		_gunSkin.playAnimShoot()


func getGunWidth() -> float:
	return gunNode.size.x if _type == -1 or _gunSkin == null else _gunSkin.getWidth()


## owned items with BONUS_ATTACKS_SPEED make the skinned gun shoot faster
func getAttackSpeed() -> float:
	if _type == -1:
		return RoomUtil.BASE_ATTACK_SPEED
	var bonus := ItemsManager.getInstance().getItemsBuffWithAttributeType(ItemConstants.ATTRIBUTE_TYPE.BONUS_ATTACKS_SPEED) / 100.0
	return (1.0 / (1.0 + bonus)) * RoomUtil.BASE_ATTACK_SPEED


func reset() -> void:
	_type = -1
	_userId = -1
	_bonusAttackSpeed = 0
	_superModeId = 0
	gunNode.visible = true
	if _gunSkin and is_instance_valid(_gunSkin):
		_gunSkin.queue_free()
	_gunSkin = null
	if is_instance_valid(_event_skin_art):
		_event_skin_art.hide()


func setSuperModeId(id: int) -> void:
	_superModeId = id
	if _gunSkin and is_instance_valid(_gunSkin):
		_gunSkin.setSuperModeId(id, _chair)  # the skin's x5 / x25 look


## the skin's sticker (chat emo) when I catch a boss / go bankrupt
func onCaughtBoss() -> void:
	if _gunSkin and is_instance_valid(_gunSkin):
		_gunSkin.onCaughtBoss()


func onBankrupt() -> void:
	if _gunSkin and is_instance_valid(_gunSkin):
		_gunSkin.onBankrupt()


func setUserId(userId: int) -> void:
	_userId = userId
	if _gunSkin:
		_gunSkin.setUserId(userId)
	refresh_event_skin_art()

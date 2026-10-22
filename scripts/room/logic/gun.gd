## Gun — ported from src/game/room/logic/Gun.js (cannon image of a seat; gun skins come later)
## Zero-size node: the cannon image starts at x = 0 and is centred on y = 0 (JS gunNode at (width / 2, 0), anchor 0.5).
## Gun skins: GunSkin (spine, from gun_skin_config.json). Boss / bankrupt stickers.
class_name Gun
extends Control

const IDLE_NAME := "Idle"
const ATTACK_NAME := "Attack"

var gunNode: TextureRect
var _gunSkin = null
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
		return
	_gunSkin = GunSkin.create(type, chair, _superModeId)
	if _gunSkin:
		_gunSkin.setUserId(_userId)
		gunNode.visible = false
		add_child(_gunSkin)
	else:
		gunNode.visible = true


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

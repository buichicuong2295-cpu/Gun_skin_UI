## GunSkinRewardItem — ported from src/game/ui/GunSkinRewardItem.js: a won gun skin shown off. Two counter-rotating
## glows (or useGlowViolet: the violet board, 4 spinning purple wheels, 4 blinking sparkles), the cannon (Gun with the
## skin, chair BOTTOM_LEFT: x2, turned 90) shooting every attack speed with a fake bullet (new_bullet_12.png, the hit
## sound), its name above and its attributes in a callout. Node2D = the Cocos widget (zero size, origin = its centre).
class_name GunSkinRewardItem
extends Node2D

const IID := ItemConstants.ITEM_ID

var gunId := 0
var gun: Node2D = null  # the Gun node (rotation 90, scale 2) holding the GunSkin
var _gunSkin: GunSkin = null
var _back: Node2D = null  # local z 0: glows / violet board
var _textName: Label = null
var _guiDescription: GuiCallOut = null


static func create(itemId: int, amount: int = 1, n: String = "") -> GunSkinRewardItem:
	var g := GunSkinRewardItem.new()
	g._ctor(itemId, amount, n)
	return g


func _ctor(itemId: int, amount: int, _n: String) -> void:
	_back = Node2D.new()
	_back.name = "_back"
	add_child(_back)
	_addGlow()
	_addGunSkin(itemId, amount)
	_addName(itemId)
	_addDescription(itemId)
	_adjust(itemId)


func _adjust(itemId: int) -> void:
	if itemId == IID.LUFFY_GUN_SKIN:
		gun.position.y -= 40
		_textName.position.y -= 20


static func _image(frame: String, n: String = "") -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ResMgr.getTexture(frame)
	if n != "":
		s.name = n
	return s


## wheel_eff_congrate2.png x2.5, one turning 360 / 12 s each way
func _addGlow() -> void:
	for i in 2:
		var glow := _image("wheel_eff_congrate2.png", "glow%d" % (i + 1))
		glow.scale = Vector2(2.5, 2.5)
		_back.add_child(glow)
		_spin(glow, 12.0, 1 if i == 0 else -1)


static func _spin(node: Node2D, duration: float, dir: int) -> void:
	var t := node.create_tween().set_loops()
	t.tween_property(node, "rotation_degrees", 360.0 * dir, duration).as_relative()


func useGlowViolet() -> void:
	for c in _back.get_children():
		_back.remove_child(c)
		c.queue_free()
	var bg := Sprite2D.new()
	bg.texture = load(Res.wheel_violet_bgr) if ResourceLoader.exists(Res.wheel_violet_bgr) else null
	_back.add_child(bg)
	var rots := [0.0, 60.0, 133.0, 233.0]
	for i in 4:
		var w := _image("purple_wheel.png", "_imgWheel_%d" % (i + 1))
		w.rotation_degrees = rots[i]
		_back.add_child(w)
		_spin(w, 3.0, -1 if i % 2 == 0 else 1)
	# _imgBlink_2 at (-366, -160) turned 90 then 180 (the JS sets it twice), _imgBlink_3 (-10, 100), _imgBlink_4 (-123, -89)
	var blinks := [[Vector2.ZERO, 0.0, 0.2], [Vector2(-366, 160), 180.0, 0.3], [Vector2(-10, -100), 0.0, 0.25],
		[Vector2(-123, 89), 0.0, 0.35]]
	for i in blinks.size():
		var b := _image("Sparkle.png", "_imgBlink_%d" % (i + 1))
		b.position = blinks[i][0]
		b.rotation_degrees = blinks[i][1]
		_back.add_child(b)
		ActionUtils.fadeIdle(b, blinks[i][2])
	var ls := _textName.label_settings
	ls.font_size = 45
	ls.font_color = Color("#F6D366")
	LabelStyle.enableShadow(_textName, Color8(107, 41, 8), Vector2(1, -2))
	LabelStyle.enableOutline(_textName, Color8(107, 41, 8), 3)


## new Gun() + setGunSkin(itemId): the cannon a width higher, x2, turned 90; attacks every getAttackSpeed
func _addGunSkin(itemId: int, _amount: int) -> void:
	gunId = itemId
	gun = Node2D.new()
	gun.name = "gun"
	add_child(gun)
	_gunSkin = GunSkin.create(itemId, RoomUtil.CHAIR.BOTTOM_LEFT, 0)
	var w := 120.0
	if _gunSkin:
		gun.add_child(_gunSkin)
		w = _gunSkin.getWidth()
	gun.position.y -= w * 2 * 0.5
	gun.scale = Vector2(2, 2)
	gun.rotation_degrees = 90
	var t := create_tween().set_loops()
	t.tween_callback(func():
		if _gunSkin:
			_gunSkin.playAnimShoot()
		_fakeBullet())
	t.tween_interval(_getAttackSpeed())


## Gun.getAttackSpeed: RoomScene.BASE_ATTACK_SPEED / (1 + the items' attack speed bonus)
static func _getAttackSpeed() -> float:
	var bonus := ItemsManager.getInstance().getItemsBuffWithAttributeType(ItemConstants.ATTRIBUTE_TYPE.BONUS_ATTACKS_SPEED) / 100.0
	return (1.0 / (1.0 + bonus)) * RoomUtil.BASE_ATTACK_SPEED


func _addName(itemId: int) -> void:
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	_textName = Utility.createText(config.getName() if config else "", 35)
	LabelStyle.enableShadow(_textName, Color8(107, 41, 8), Vector2(1, -1))
	LabelStyle.enableOutline(_textName, Color8(107, 41, 8), 1)
	add_child(_textName)
	_textName.reset_size()
	_textName.position = Vector2(-_textName.size.x * 0.5, -150 - _textName.size.y * 0.5)


func _addDescription(itemId: int) -> void:
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	if config == null:
		return
	var des := Localization.text(InventoryUtils.getAttributesDescription(config))
	_guiDescription = GuiCallOut.create(des, GuiCallOut.TYPE_TOP_LEFT)
	add_child(_guiDescription)
	_guiDescription.position += Vector2(-100, -170)


## the bullet flies 1000 px down in 0.7 s; buffalo / iron man / luffy start 150 px lower at x1.2, the others 100 px x1.5
func _fakeBullet() -> void:
	var bullet := _image("new_bullet_12.png")
	bullet.rotation_degrees = 90
	if gunId in [IID.BUFFALO_GUN_SKIN, IID.IRON_MAN_GUN_SKIN, IID.LUFFY_GUN_SKIN]:
		bullet.position.y += 150
		bullet.scale = Vector2(1.2, 1.2)
	else:
		bullet.scale = Vector2(1.5, 1.5)
		bullet.position.y += 100
	add_child(bullet)
	Sound.playSoundEffect(SoundEffects.hit)
	var t := bullet.create_tween()
	t.tween_property(bullet, "position:y", 1000.0, 0.7).as_relative()
	t.tween_callback(func():
		remove_child(bullet)
		bullet.queue_free())


func hideDescription() -> void:
	if _guiDescription:
		_guiDescription.visible = false

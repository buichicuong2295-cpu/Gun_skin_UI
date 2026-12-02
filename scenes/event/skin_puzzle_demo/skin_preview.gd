## Full-screen gun skin preview. It is the inventory's own fitting room (InventoryEquipableTabUI, see
## setupSkinPreview): the gun skin on its L shaped base, wing and bullet slots, x1 / x100 / x10.000 buttons and the
## Cánh / Đạn tabs of cards to try on. On top of it the player can tap to fire: bullets leave the gun along its
## aim and carry the picked bullet trail, at the bullet size of the picked power. The forge / equip button is
## added by the caller (card_demo).
extends Control

const STAGE := Vector2(640, 1136)
const PANEL_TOP := 98.0
const PANEL_BOTTOM := 1046.0
const BULLET_BY_MODE := [1, 7, 13]  # bullet picture for x1 / x100 / x10.000 (0..14, Fish.getBulletMeta)
const FIRE_COOLDOWN := 0.12
const MUZZLE_DISTANCE := 270.0  # from the gun's pivot: past the body of the (enlarged) skin, so a shot does not start on it

var _room: InventoryEquipableTabUI
var _element := ""
var _bullet_layer: Node2D
var _bullets: Array = []
var _cooldown := 0.0


## Blue stage like the inventory's, for the caller to put behind everything else.
static func make_backdrop() -> TextureRect:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#3f9bf2"), Color("#4f7fe6"), Color("#6a5fd6")])
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = STAGE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


## base_id / costume: the gun skin under preview (base_id <= 0: show `art` as a still picture).
func setup(base_id: int, costume: String, art: Texture2D) -> void:
	name = "SkinPreview"
	size = STAGE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_element = costume
	_room = InventoryEquipableTabUI.new(STAGE.x, PANEL_BOTTOM - PANEL_TOP)
	_room.position = Vector2(STAGE.x * 0.5, PANEL_BOTTOM)  # its origin is the panel's bottom centre
	add_child(_room)
	_room.setupSkinPreview(base_id, costume, art, PrototypeQA.inventory_test_accessories())
	_bullet_layer = Node2D.new()
	_bullet_layer.name = "Bullets"
	_bullet_layer.z_index = 2
	add_child(_bullet_layer)
	var base := _room.ui("_gunBase") as Control  # the room already plays the shoot animation on a tap here
	base.gui_input.connect(_on_tap.bind(base, false))
	var fitting := _room.ui("_fittingRoom") as Control
	fitting.gui_input.connect(_on_tap.bind(fitting, true))
	var hint := Label.new()
	hint.text = "Chạm vào màn hình để bắn thử"
	hint.position = Vector2(60, 462)
	hint.size = Vector2(520, 32)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_override("font", preload("res://assets/markets/vn/fonts/font_default_bold.ttf"))
	hint.add_theme_font_size_override("font_size", 21)
	hint.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_outline_color", Color("#13305f"))
	add_child(hint)


func _exit_tree() -> void:
	for bullet in _bullets:
		if is_instance_valid(bullet):
			bullet.removeTrail()


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	for i in range(_bullets.size() - 1, -1, -1):
		var bullet: Bullet = _bullets[i]
		if not is_instance_valid(bullet):
			_bullets.remove_at(i)
			continue
		var alive := bullet.moveBullet(delta, STAGE)
		bullet.updateView(_cocos_to_stage)
		bullet.updateTrails()
		if not alive:
			bullet.removeTrail()
			bullet.queue_free()
			_bullets.remove_at(i)


func _on_tap(event: InputEvent, _source: Control, play_attack: bool) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _cooldown > 0.0:
		return
	_cooldown = FIRE_COOLDOWN
	var gun := _room.previewGun()
	if play_attack and is_instance_valid(gun):
		gun.attack()
	_fire(gun)


## One bullet from the gun along its aim (the fitting room turns the gun, so the aim is its rotation).
func _fire(gun: Gun) -> void:
	if not is_instance_valid(gun):
		return
	var to_local := get_global_transform().affine_inverse()
	var heading := Vector2.from_angle(gun.get_global_transform().get_rotation())
	var from: Vector2 = to_local * gun.global_position + heading * MUZZLE_DISTANCE
	var mode := _room.previewSuperModeId()
	var bullet := Bullet.new()
	_bullet_layer.add_child(bullet)
	bullet.setup(BULLET_BY_MODE[mode], 0, _stage_to_cocos(from), _stage_to_cocos(from + heading * 600.0), 1.0)
	bullet.countBounce = Bullet.BULLET_MAX_BOUNCING  # fly out of the screen instead of bouncing
	bullet.superModeId = mode
	if not _element.is_empty():
		bullet.set_costume_element(_element)
	bullet.trailParent = _bullet_layer
	bullet.toView = _cocos_to_stage
	bullet.updateTypeTrail(_room.previewTrailId())
	bullet.createTrail()
	bullet.updateView(_cocos_to_stage)
	_bullets.append(bullet)


func _stage_to_cocos(p: Vector2) -> Vector2:
	return Vector2(p.x, STAGE.y - p.y)


func _cocos_to_stage(p: Vector2) -> Vector2:
	return Vector2(p.x, STAGE.y - p.y)

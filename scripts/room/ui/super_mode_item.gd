## SuperModeItem — src/game/room/ui/super-mode/SuperModeItem.js (layout Res.superMode): one gun mode button
## (x1 / x5 / x25) on the gun list panel; a negative value = locked (grey). Tapping it asks the server for the mode.
class_name SuperModeItem
extends BaseNode

var imageBg: Control
var btnBg: TextureButton
var labelType: Label
var _id := -1
var _value := -1


func _init() -> void:
	super()
	name = "SuperModeItem"
	syncAllChild(Res.superMode)
	imageBg = ui("imageBg")
	btnBg = ui("btnBg")
	labelType = ui("labelType")
	Utility.setOutline(labelType, Color8(0, 128, 0), 1)
	var font := Utility.getNumberFont()
	if font:
		Utility._settings(labelType).font = font
	labelType.minimum_size_changed.connect(_fitLabel)


## ignoreContentAdaptWithSize(true): the label takes its text's size around its anchor point (0.4558, 0.4871); a
## taller number font would otherwise grow it from the top (once the label's size updates in the tree)
const LABEL_AP := Vector2(0.4558, 1 - 0.4871)  # Godot (from the top-left)


func _fitLabel() -> void:
	labelType.clip_text = false
	var s := labelType.get_minimum_size()
	labelType.offset_left = -s.x * LABEL_AP.x
	labelType.offset_top = -s.y * LABEL_AP.y
	labelType.offset_right = s.x * (1 - LABEL_AP.x)
	labelType.offset_bottom = s.y * (1 - LABEL_AP.y)
	labelType.pivot_offset = s * LABEL_AP


func _ready() -> void:
	_fitLabel()


## updateInfo(chair, value, id): turned to read upright per chair; x25 (id 2) / x5 (id 1) get their own picture + effect
func updateInfo(chair: int, value: int, id: int, myRotation: int) -> void:
	_value = value
	_id = id
	match chair:
		RoomUtil.CHAIR.BOTTOM_RIGHT: imageBg.rotation_degrees = 0
		RoomUtil.CHAIR.TOP_RIGHT: imageBg.rotation_degrees = 90 + myRotation
		RoomUtil.CHAIR.TOP_LEFT: imageBg.rotation_degrees = -180 + myRotation
		RoomUtil.CHAIR.BOTTOM_LEFT: imageBg.rotation_degrees = -90
	labelType.text = "x" + str(absi(value))
	btnBg.modulate.a = 1
	btnBg.disabled = false
	var grey := Color8(127, 127, 127)
	var frame := "super_mode_button_x0.png"
	var textColor := grey
	if id == 2 and value > 0:
		frame = "super_mode_button_x1.png"
		textColor = Color8(216, 117, 0)
		var effect := Sprite2D.new()
		effect.name = "effect"
		effect.scale = Vector2.ONE * 0.9
		CCZOrder.addChild(self, effect, -1)  # addChild(effect, -1)
		FrameAnim.play(effect, FrameAnim.names("anim_x25_", 16, 2, 2, 1), 1.0 / 15, 0)
	elif id == 1 and value > 0:
		frame = "super_mode_button_x2.png"
		textColor = Color8(0, 98, 188)
		var effect := Sprite2D.new()
		effect.name = "effect"
		effect.texture = ResMgr.getFrame("x5_anim.png")
		effect.centered = false
		if effect.texture:
			var sz := effect.texture.get_size()
			effect.offset = -Vector2(0.54 * sz.x, (1 - 0.51) * sz.y)
		effect.scale = Vector2.ONE * 0.9
		add_child(effect)
		var t := effect.create_tween().set_loops()
		t.tween_property(effect, "rotation_degrees", 360.0, 6.0).as_relative()
	elif id > 0:
		btnBg.disabled = true
		btnBg.modulate.a = 180 / 255.0
	var tex := ResMgr.getFrame(frame)
	btnBg.texture_normal = tex
	btnBg.texture_pressed = tex
	btnBg.texture_disabled = tex
	Utility._settings(labelType).font_color = textColor


## onTouchEndEvent: x1 also goes up to the biggest gun of the zone, in the same request as the mode
func onTouchEndEvent(sender: Control) -> void:
	if sender != btnBg:
		return
	var rm := RoomModule.getInstance()
	rm.hideSelectGun()
	var room := RoomScene.instance
	if room == null or room.myGun == null or room.myGun.getSuperModeId() == _id:
		return
	var gunId := rm.gunPowerToGunId(rm.getGunMaxCurChannel()) if _id == RoomConstants.GunModeId.NORMAL else -1
	if rm.changeSuperMode(_id, gunId):
		rm.playEffectChangMode(_value, get_global_transform_with_canvas().origin)

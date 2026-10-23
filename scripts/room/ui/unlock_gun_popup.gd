## UnlockGunPopup — src/game/room/ui/gui/UnlockGunPopup.js (layout _ccs.UnlockGunPopup, guns _ccs.UnlockGun):
## "unlocked guns" after a level up. The ribbon opens (timeline "show"), the new guns pop one by one (each "unlock"
## then "idle" forever) in a grid of up to 4 columns; the board grows for more rows. After guns * 0.3 + 2.5 s (or a
## tap once shown) it flies into my seat shrinking, then my gun list red dot shows.
## The JS update() keeps the board / gun layout / note / ribbon texts glued to _base2 (animated): done in _process.
class_name UnlockGunPopup
extends BaseNode

const CCS := "res://scenes/ccs/game/freemode/popup/UnlockGunPopup.tscn"
const GUN_CCS := "res://scenes/ccs/game/freemode/popup/UnlockGun.tscn"

var _base: Control
var _base1: Sprite2D
var _base2: Sprite2D
var _sprite1: Sprite2D
var _sprite2: Sprite2D
var _layout: Control
var _txtNote: Label
var _popup1: NinePatchRect
var _popup2: Sprite2D
var _guns: Array = []  # UnlockGunUI
var _user: GuiUserInRoom = null
var _isShowing := false
var _isHiding := false
var _updating := false  # JS scheduleUpdate() in show()


func _init() -> void:
	super()
	name = "guiUnlockGun"
	syncAllChild(CCS)
	_base = ui("_base")
	_base1 = ui("_base1")
	_base2 = ui("_base2")
	_sprite1 = ui("_sprite1")
	_sprite2 = ui("_sprite2")
	_layout = ui("_layout")
	_txtNote = ui("_txtNote")
	_base.clip_contents = false
	_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in ["_txtUnlockGun1", "_txtUnlockGun2"]:
		(ui(n) as Label).text = Localization.text("txt_unlock_gun")
	_txtNote.text = Localization.text("txt_unlock_gun_note")
	# _popup1: the board (9-slice, grows with the rows) hanging from the top of _base1
	_popup1 = NinePatchRect.new()
	_popup1.name = "_popup1"
	_popup1.texture = load(Res.popup_unlock_gun_2)
	_popup1.patch_margin_left = 218
	_popup1.patch_margin_top = 50
	_popup1.patch_margin_right = 211
	_popup1.patch_margin_bottom = 29
	var s1 := _popup1.texture.get_size() if _popup1.texture else Vector2(640, 254)
	_popup1.size = s1
	_popup1.position = Vector2(-s1.x * 0.5, _base1.offset.y - _base1Height() * 0.5)  # anchor (0.5, 1) at the top
	_popup1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base1.add_child(_popup1)
	_popup2 = Sprite2D.new()
	_popup2.name = "_popup2"
	_popup2.texture = load(Res.popup_unlock_gun_1)
	_base2.add_child(_popup2)
	# _init: _layout.y = _base1.y = the bottom of _base2 (update() glues the rest once shown)
	var top := _base2.position.y + _base2Height() * 0.5
	_base1.position.y = top
	_layout.anchor_top = 0  # _base has no height before the tree: a 0.3672 top anchor would add it later
	_layout.anchor_bottom = 0
	_layout.offset_bottom = _layout.offset_top + _popup1.size.y  # the height (size.y: a warning, x stays stretched)
	_layout.position.y = top


func _base1Height() -> float:
	return _base1.texture.get_size().y if _base1.texture else 254.0


func _base2Height() -> float:
	return _base2.texture.get_size().y if _base2.texture else 0.0


## update(): the board top = bottom of _base2; the note 20 px under the gun layout; the ribbon texts 50 px up
func _process(_dt: float) -> void:
	if not _updating:
		return
	var top := _base2.position.y + _base2Height() * 0.5
	_base1.position.y = top
	_layout.position.y = top
	_txtNote.position.y = top + _layout.size.y + 20
	_sprite1.position.y = _base2.position.y - 50
	_sprite2.position.y = _sprite1.position.y


## setGunPowers(powers): sorted, laid out (1 big gun, or 4 per row), auto hide after n * 0.3 + 2.5 s
func setGunPowers(gunPowers: Array) -> void:
	var powers := gunPowers.duplicate()
	powers.sort()
	_guns = []
	for p in powers:
		var g := UnlockGunUI.new(p)
		g.visible = false
		_layout.add_child(g)
		_guns.append(g)
	var config := getGunLayout(powers.size())
	for g in _guns:
		g.scale = Vector2.ONE * config["scale"]
	var nRow := ceili(powers.size() / float(config["nCol"]))
	var dy := 0.0
	if nRow > 1:
		dy = (nRow - 1) * config["dy"]
		_popup1.size.y = 254 + dy
		_layout.size.y = _popup1.size.y
	_base.position.y -= dy * 0.5  # _base.y += dy / 2 (Cocos up)
	# meow.utils.layoutGrid around (cx, cy) of the layout (Cocos, y up)
	var c := Vector2(config["centerPoint"].x * _layout.size.x, _layout.size.y * (1 - config["centerPoint"].y))
	var nCol: int = config["nCol"]
	for i in _guns.size():
		var r := i / nCol
		var rowN := mini(nCol, _guns.size() - r * nCol)
		_guns[i].position = Vector2(c.x + (i % nCol - (rowN - 1) / 2.0) * config["dx"], c.y + (r - (nRow - 1) / 2.0) * config["dy"])
	var t := create_tween()
	t.tween_interval(powers.size() * 0.3 + 2.5)
	t.tween_callback(hide_)


static func getGunLayout(numGun: int) -> Dictionary:
	if numGun == 1:
		return {"scale": 0.75, "dx": 0.0, "dy": 0.0, "centerPoint": Vector2(0.5, 0.65), "nCol": 1}
	if numGun >= 2 and numGun <= 4:
		return {"scale": 0.55, "dx": 150.0, "dy": 150.0, "centerPoint": Vector2(0.5, 0.625), "nCol": 4}
	if numGun >= 5 and numGun <= 8:
		return {"scale": 0.5, "dx": 150.0, "dy": 150.0, "centerPoint": Vector2(0.5, 0.56), "nCol": 4}
	if numGun > 8:
		return {"scale": 0.55, "dx": 150.0, "dy": 150.0, "centerPoint": Vector2(0.5, 0.53), "nCol": 4}
	return {"scale": 0.8, "dx": 0.0, "dy": 0.0, "centerPoint": Vector2(0.5, 0.65), "nCol": 1}


func getGuns() -> Array:
	return _guns


## show(position, user): the "show" timeline, then the guns one by one; a tap closes it after that
func show_(user: GuiUserInRoom) -> void:
	_user = user
	_isShowing = true
	_updating = true
	playAction("show")
	var len := _action.get_animation("show").length if _action and _action.has_animation("show") else 0.67
	var t := create_tween()
	t.tween_interval(len)
	t.tween_callback(func():
		_isShowing = false
		showGuns())


func showGuns() -> void:
	for i in _guns.size():
		var g: UnlockGunUI = _guns[i]
		var t := g.create_tween()
		t.tween_interval(0.3 * i)
		t.tween_callback(func():
			g.visible = true
			g.playUnlock())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _isShowing and not _isHiding and is_visible_in_tree():
		get_viewport().set_input_as_handled()  # the touch is swallowed (EventUtils.onTouched(this, true))
		hide_()
	elif event.is_action_pressed("ui_cancel") and not _isShowing and not _isHiding:
		get_viewport().set_input_as_handled()
		hide_()


## hide -> playAnimHide: the board flies into my seat and shrinks (0.27 s), my gun red dot shows, removed
func hide_() -> void:
	if _isShowing or _isHiding or not is_inside_tree():
		return
	_isHiding = true
	if _user == null or not is_instance_valid(_user):
		ActionGame.hidePopup(_base, queue_free)
		return
	var seat := _user.get_global_transform_with_canvas().origin + _user.size * 0.5 * _user.get_global_transform_with_canvas().get_scale()
	var to := get_global_transform_with_canvas().affine_inverse() * seat - _base.size * 0.5
	_base.pivot_offset = _base.size * 0.5
	var t := _base.create_tween()
	t.tween_property(_base, "position", to, 0.27)
	t.parallel().tween_property(_base, "scale", Vector2.ZERO, 0.25)
	t.tween_callback(func():
		if is_instance_valid(_user) and _user.hasUi("imageReddotGun"):
			_user.ui("imageReddotGun").visible = true
		queue_free())


func isHiding() -> bool:
	return _isHiding


## UnlockGunUI: the gun picture + power, "unlock" then "idle" forever
class UnlockGunUI extends BaseNode:
	var gunPower := 0

	func _init(power: int) -> void:
		super()
		name = "gun"
		syncAllChild(UnlockGunPopup.GUN_CCS)
		gunPower = power
		var sp: Sprite2D = ui("_spriteGun")
		var tex := ResMgr.getFrame(RoomUtil.GUN_NAME + str(RoomModule.getInstance().getGunIdImage(power)) + ".png")
		if tex:
			sp.texture = tex
		(ui("_txtPower") as Label).text = MeowUtils.formatNumber(power, 9, true)

	func playUnlock() -> void:
		playAction("unlock")
		var len := _action.get_animation("unlock").length if _action and _action.has_animation("unlock") else 0.9
		var t := create_tween()
		t.tween_interval(len)
		t.tween_callback(func(): playAction("idle", true))

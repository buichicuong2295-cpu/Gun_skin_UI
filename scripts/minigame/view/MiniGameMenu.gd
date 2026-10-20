## MiniGameMenu — ported from src/game/mini-game/view/MiniGameMenu.js
## Full-screen dark layer (alpha 225) with the mini-game tiles in a 2-column grid (NocIndex banner on top when on),
## red exit button bottom-left; swallows touches, Esc / back closes. Added to the running screen by
## MiniGameManager.showMenu (JS show() is show_menu() here: CanvasItem already has show()).
## TODO(GĐ5): EndlessBossManager.hideAllLastDialog / clearNodeHighLight / ENDLESS_BOSS_HAND_TAP in show_menu
class_name MiniGameMenu
extends Control

const MINIGAME_ID := MiniGameConstants.MINIGAME_ID
## gap (px) under the NocIndex banner
const NOC_BANNER_GAP := 70
## design height of a grid row (item 245 + margin)
const ROW_DESIGN_H := 280

var _background: ColorRect = null
var _btnExit: TextureButton = null
var _items: Array = []
var _hiding := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # initTouchListener: swallow every touch
	z_index = 50
	_addBackground()
	_addBtnExit()


func _ready() -> void:
	pivot_offset = size * 0.5
	refresh()


## onEnter / onExit
func _enter_tree() -> void:
	MiniGameManager.getInstance().setMenu(self)


func _exit_tree() -> void:
	if MiniGameManager.getInstance().getMenu() == self:
		MiniGameManager.getInstance().setMenu(null)


## initKeyBoardListener: back / escape
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_BACK):
		get_viewport().set_input_as_handled()
		onBtnCloseClicked()


func _addBackground() -> void:
	_background = ColorRect.new()
	_background.name = "_background"
	_background.color = Color8(0, 0, 0, 225)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.show_behind_parent = true
	add_child(_background)


## btn_exit_red.png at (w * 0.11, btnH / 2 + 30) (Cocos), zoomScale -0.1
func _addBtnExit() -> void:
	_btnExit = TextureButton.new()
	_btnExit.name = "btnExit"
	_btnExit.texture_normal = ResMgr.getTexture("btn_exit_red.png")
	_btnExit.ignore_texture_size = false
	_btnExit.z_index = 5
	if _btnExit.texture_normal:
		_btnExit.size = _btnExit.texture_normal.get_size()
	_btnExit.pivot_offset = _btnExit.size * 0.5
	add_child(_btnExit)
	_btnExit.button_down.connect(func():
		Sound.playSoundEffect(SoundEffects.button_click)
		_btnExit.scale = Vector2.ONE * 0.9)
	_btnExit.button_up.connect(func(): _btnExit.scale = Vector2.ONE)
	_btnExit.pressed.connect(onBtnCloseClicked)


func _placeBtnExit() -> void:
	var h := _btnExit.size.y * _btnExit.scale.y
	_setCenter(_btnExit, Vector2(size.x * 0.11, h * 0.5 + 30))


func removeAllItems() -> void:
	for it in _items:
		if is_instance_valid(it):
			it.queue_free()
			remove_child(it)
	_items = []


func getBtnMinigame(id: int) -> Control:
	for it in _items:
		if it.getID() == id:
			return it
	return null


func refresh() -> void:
	removeAllItems()
	var ids := MiniGameManager.getInstance().getMiniGameIds()
	if ids.is_empty():
		showPopupEmpty()
		return
	_syncMiniGameBanner(ids)


func _syncMiniGameBanner(ids: Array) -> void:
	for id in ids:
		var item := MiniGameSingleItem.create(id)
		if item:
			item.setID(id)
			_items.append(item)
			add_child(item)
	_layoutItems()


## banner (NocIndex) + 2-column grid centred between the exit-button bands
func _layoutItems() -> void:
	_placeBtnExit()
	var cx := size.x * 0.5
	var reserve := 0.0
	if _btnExit:
		reserve = UIUtils.getCocosY(_btnExit) + _btnExit.size.y * _btnExit.scale.y * 0.5
	var usableH := size.y - reserve * 2
	var bandCenterY := reserve + usableH * 0.5
	var nocItem := getBtnMinigame(MINIGAME_ID.NOC_INDEX)
	var others := _items.filter(func(it): return it != nocItem)
	var rows := ceili(others.size() / 2.0)
	var artH := 0.0
	if nocItem:
		artH = nocItem.getArtSize().y if nocItem.has_method(&"getArtSize") else nocItem.size.y
	var bandH := artH + NOC_BANNER_GAP if nocItem else 0.0
	var scl := 1.0  # JS computes a fit scale then forces 1.0
	var rowStep := ROW_DESIGN_H * scl
	var blockH := bandH + rows * rowStep
	var blockTop := bandCenterY + blockH * 0.5
	if nocItem:
		_setCenter(nocItem, Vector2(cx, blockTop - artH * 0.5))
	if others.is_empty():
		return
	var gridCenterY := blockTop - bandH - rows * rowStep * 0.5
	var cellW := (size.x - 50) * 0.5
	# meow.utils.layoutGrid(others, (cx, gridCenterY), cellW, rowStep, 2, rows)
	var yFirst := gridCenterY + (rows - 1) / 2.0 * rowStep
	for r in rows:
		var left := r * 2
		var n := mini(others.size() - left, 2)
		var xFirst := cx - 0.5 * (n - 1) * cellW
		for i in n:
			_setCenter(others[left + i], Vector2(xFirst + cellW * i, yFirst - r * rowStep))
	for it in others:
		if it.has_method(&"setBaseScale"):
			it.setBaseScale(scl)
		else:
			it.scale = Vector2.ONE * scl


## Cocos centre (y up) of a pivot-centred child
func _setCenter(node: Control, p: Vector2) -> void:
	node.position = Vector2(p.x, size.y - p.y) - node.pivot_offset


## show(): tiles fade in one after another, exit button pops in
func show_menu() -> void:
	var delay := 0.1
	var dt := 0.075
	for it in _items:
		it.show_item(delay)
		delay += dt
	if _btnExit:
		_btnExit.modulate.a = 0.0
		_btnExit.scale = Vector2.ONE * 0.3
		var f := _btnExit.create_tween()
		f.tween_interval(23.0 / 30)
		f.tween_property(_btnExit, "modulate:a", 1.0, 5.0 / 30)
		var s := _btnExit.create_tween()
		s.tween_interval(18.0 / 30)
		s.tween_property(_btnExit, "scale", Vector2.ONE * 1.2, 12.0 / 30)
		s.tween_property(_btnExit, "scale", Vector2.ONE, 3.0 / 30)


## hide(): fade out + scale 1.2 in 0.2 s, then removed
func hide_menu() -> void:
	if _hiding:
		return
	_hiding = true
	pivot_offset = size * 0.5
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.2)
	t.parallel().tween_property(self, "scale", Vector2.ONE * 1.2, 0.2)
	t.tween_callback(queue_free)


func onBtnCloseClicked() -> void:
	hide_menu()


func quickHide() -> void:
	queue_free()


## no mini-game on: popup "not yet available", OK closes the menu
func showPopupEmpty() -> void:
	_btnExit.visible = false
	_background.visible = false
	var popup := PopupManager.inform(Localization.text("not_yet_available"), Emoticon.random(-1), hide_menu)
	if popup == null:
		hide_menu()

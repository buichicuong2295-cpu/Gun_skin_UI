## TripleButtonTab — ported from src/game/ui/TripleButtonTab.js: left / middle / right tab buttons side by side
## (off / on textures, label 33 px, red dot top-right). Zero-size node centred on the middle button.
class_name TripleButtonTab
extends Control

enum TAB { LEFT = 1, MIDDLE = 2, RIGHT = 3 }

const COLOR_OFF := Color8(154, 208, 240)
const COLOR_ON := Color8(17, 86, 94)

var _btns := {}  # TAB -> TextureButton
var _txts := {}
var _reddots := {}
var _callbacks := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var middle := _createButton(TAB.MIDDLE, "middle")
	middle.position = -middle.size * 0.5
	var left := _createButton(TAB.LEFT, "left")
	left.position = Vector2(middle.position.x - left.size.x, -left.size.y * 0.5)
	var right := _createButton(TAB.RIGHT, "right")
	right.position = Vector2(middle.position.x + middle.size.x, -right.size.y * 0.5)


func _createButton(tab: int, side: String) -> TextureButton:
	var btn := TextureButton.new()
	btn.texture_normal = ResMgr.getTexture("btn_off_%s.png" % side)
	btn.texture_pressed = btn.texture_normal
	btn.texture_disabled = ResMgr.getTexture("btn_on_%s.png" % side)
	if btn.texture_normal:
		btn.size = btn.texture_normal.get_size()
	btn.pivot_offset = btn.size * 0.5
	add_child(btn)
	btn.pressed.connect(func():
		Sound.playSoundEffect(SoundEffects.button_click)
		var cb: Callable = _callbacks.get(tab, Callable())
		if cb.is_valid():
			cb.call())
	var txt := Utility.createText("", 33)
	Utility.setTextColor(txt, Color.WHITE)
	btn.add_child(txt)
	txt.position = btn.size * 0.5 - txt.get_minimum_size() * 0.5
	var dot := TextureRect.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.texture = ResMgr.getTexture("common_reddot.png")
	if dot.texture:
		dot.size = dot.texture.get_size()
	dot.position = Vector2(btn.size.x * 0.9, btn.size.y * (1 - 0.93)) - dot.size * 0.5
	dot.visible = false
	btn.add_child(dot)
	_btns[tab] = btn
	_txts[tab] = txt
	_reddots[tab] = dot
	return btn


func setText(tab: int, text: String) -> void:
	var txt: Label = _txts[tab]
	var btn: TextureButton = _btns[tab]
	txt.text = text
	TextUtils.fitTextWidth(txt, btn.size.x * 0.9)
	txt.size = txt.get_minimum_size()
	txt.position = btn.size * 0.5 - txt.size * 0.5


func setCallback(tab: int, cb: Callable) -> void:
	_callbacks[tab] = cb


func setReddotVisible(tab: int, v: bool) -> void:
	_reddots[tab].visible = v


func setButtonNames(left: String, middle: String, right: String) -> void:
	_btns[TAB.LEFT].name = left
	_btns[TAB.MIDDLE].name = middle
	_btns[TAB.RIGHT].name = right


func deActiveAllTabs() -> void:
	for t in _btns:
		_btns[t].disabled = false
		Utility.setTextColor(_txts[t], COLOR_OFF)


func activeTab(tab: int) -> void:
	deActiveAllTabs()
	if not _btns.has(tab):
		tab = TAB.LEFT
	_btns[tab].disabled = true
	Utility.setTextColor(_txts[tab], COLOR_ON)


func getContentSize() -> Vector2:
	return Vector2(_btns[TAB.LEFT].size.x + _btns[TAB.MIDDLE].size.x + _btns[TAB.RIGHT].size.x, _btns[TAB.LEFT].size.y)

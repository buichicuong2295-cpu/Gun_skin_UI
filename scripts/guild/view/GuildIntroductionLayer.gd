## GuildIntroductionLayer — ported from src/game/guild/view/GuildIntroductionLayer.js: the guild's first
## introduction in the lobby (once per user, lobby popup queue): dark screen, the guild button lit over the lobby's
## one with a tapping hand, the student mascot (2 frames) saying "the guild is open"; the button opens the guild,
## any tap (after 1 s) or the back key closes. GuildIntroductionLayer.showPopup(hideCallback) -> 1 shown / -1 not.
class_name GuildIntroductionLayer
extends Control

const NODE_NAME := "GUILD_INTRODUCTION"  # CONSTANTS.NODE_NAME.GUILD_INTRODUCTION
const BGR_ALPHA := 220

var _hideCallback := Callable()
var _bgr: ColorRect = null
var _rootNode: Control = null
var _btn: TextureButton = null
var _nodeHint: Control = null
var _mascot: TextureRect = null
var _guiCallout: GuiCallOut = null
var _touchEnabled := false
var _hidden := false


static func create() -> GuildIntroductionLayer:
	var l := GuildIntroductionLayer.new()
	l._init_()
	return l


static func showPopup(hideCallback: Callable) -> int:
	var parent := PopupManager.getParentForPopup()
	if parent == null or not is_instance_valid(parent) or parent.get_node_or_null(NODE_NAME):
		return -1
	var popup := GuildIntroductionLayer.create()
	popup.setHideCallback(hideCallback)
	popup.name = NODE_NAME
	parent.add_child(popup)
	popup.runActionShow()
	return 1


func _init_() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_initBgr()
	_initRootNode()
	_initBtnFeature()
	_initHint()
	_initMascot()


## UIUtils.addBlackLayer(this, 220): takes every tap (closes once the touch listener is on)
func _initBgr() -> void:
	_bgr = ColorRect.new()
	_bgr.name = "_bgr"
	_bgr.color = Color(0, 0, 0, BGR_ALPHA / 255.0)
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	_bgr.gui_input.connect(func(e: InputEvent):
		if _touchEnabled and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hide_layer())
	add_child(_bgr)


## the root at the screen centre (everything is placed from it, Cocos y up)
func _initRootNode() -> void:
	_rootNode = Control.new()
	_rootNode.name = "_rootNode"
	_rootNode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_rootNode.size = Vector2.ZERO
	add_child(_rootNode)


func _initBtnFeature() -> void:
	_btn = TextureButton.new()
	_btn.name = "_btn"
	_btn.texture_normal = ResMgr.getTexture("guild_icon.png")
	if _btn.texture_normal:
		_btn.size = _btn.texture_normal.get_size()
	_btn.pivot_offset = _btn.size * 0.5
	_btn.position = -_btn.size * 0.5
	_btn.pressed.connect(_onBtnFeatureClicked)
	_rootNode.add_child(_btn)


## the student mascot (TiencaHocSinh_01 / 02, 0.3 s) at (10 %, -10 %) of the screen from the centre, the callout
## 20 left / 130 above it
func _initMascot() -> void:
	var win := GameUtils.getWinSize(self)  # the layer's size: cc.winSize
	_mascot = TextureRect.new()
	_mascot.name = "_mascot"
	_mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frames := [ResMgr.getTexture("TiencaHocSinh_01.png"), ResMgr.getTexture("TiencaHocSinh_02.png")]
	_mascot.texture = frames[0]
	if _mascot.texture:
		_mascot.size = _mascot.texture.get_size()
	var m := Vector2(win.x * 0.1, win.y * 0.1)  # Cocos (0.1 w, -0.1 h): y down here
	_mascot.position = m - _mascot.size * 0.5
	_rootNode.add_child(_mascot)
	var frame := [0]
	var t := _mascot.create_tween().set_loops()
	t.tween_interval(0.3)
	t.tween_callback(func():
		frame[0] = (frame[0] + 1) % frames.size()
		_mascot.texture = frames[frame[0]])
	_guiCallout = GuiCallOut.create(Localization.text("txt_feature_introduction"))
	_guiCallout.setFrameOpacity(255)
	_rootNode.add_child(_guiCallout)
	_guiCallout.position = m + Vector2(-20, -130)


## the touch bubble + the hand pointing at the button (scale 0 -> 1 in 0.15 s)
func _initHint() -> void:
	_nodeHint = Control.new()
	_nodeHint.name = "_nodeHint"
	_nodeHint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rootNode.add_child(_nodeHint)
	var bubble := _image("circle_highlight.png")
	bubble.pivot_offset = bubble.size * 0.5
	bubble.position = -bubble.size * 0.5
	_nodeHint.add_child(bubble)
	var tb := bubble.create_tween().set_loops()
	tb.tween_interval(0.5)
	tb.tween_callback(func():
		bubble.scale = Vector2.ZERO
		bubble.modulate.a = 1.0)
	tb.tween_property(bubble, "scale", Vector2.ONE, 0.5)
	tb.parallel().tween_property(bubble, "modulate:a", 0.0, 0.5)
	bubble.modulate.a = 80 / 255.0
	bubble.scale = Vector2.ZERO
	# hand: anchor (0, 1), scale 0.5, rotation 150, at (-5, 45), moving by (-20, 20) and back
	var hand := _image("hand_1.png")
	hand.pivot_offset = Vector2(0, hand.size.y)
	hand.scale = Vector2.ONE * 0.5
	hand.rotation_degrees = 150
	var p := Vector2(-5, -45) - hand.pivot_offset
	hand.position = p
	_nodeHint.add_child(hand)
	var th := hand.create_tween().set_loops()
	th.tween_property(hand, "position", p + Vector2(-20, -20), 0.5)
	th.tween_property(hand, "position", p, 0.5)
	_nodeHint.scale = Vector2.ZERO
	_nodeHint.create_tween().tween_property(_nodeHint, "scale", Vector2.ONE, 0.15)


func _image(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.texture = ResMgr.getTexture(frame)
	if img.texture:
		img.size = img.texture.get_size()
	return img


func _onBtnFeatureClicked() -> void:
	hide_layer()
	GuildManager.getInstance().showPopupFeature()


## the lit button and the hint on the lobby's guild button (none: closes)
func _show() -> void:
	var lobby := ScreenMgr.getCurrScreen()
	var btnGuild = lobby.get("_btnGuild") if lobby else null
	if btnGuild == null or not is_instance_valid(btnGuild):
		hide_layer()
		return
	var target: Control = btnGuild.getButton() if btnGuild.has_method(&"getButton") else btnGuild
	var g := target.get_global_transform_with_canvas() * (target.size * 0.5)
	var position_ := _rootNode.get_global_transform_with_canvas().affine_inverse() * g
	_btn.position = position_ - _btn.size * 0.5
	_nodeHint.position = position_


func hide_layer() -> void:
	if _hidden:
		return
	_hidden = true
	if _hideCallback.is_valid():
		_hideCallback.call()
	queue_free()


func setHideCallback(callback: Callable) -> void:
	_hideCallback = callback


## scale in, place on the lobby button, close on a tap after 1 s
func runActionShow() -> void:
	var lobby := ScreenMgr.getCurrScreen()
	if lobby == null or lobby.get("_btnGuild") == null:
		hide_layer()
		return
	_rootNode.scale = Vector2.ZERO
	var t := create_tween()
	t.tween_property(_rootNode, "scale", Vector2.ONE, 0.2)
	t.tween_callback(_show)
	t.tween_interval(1.0)
	t.tween_callback(func(): _touchEnabled = true)


func _unhandled_input(event: InputEvent) -> void:
	if _touchEnabled and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide_layer()

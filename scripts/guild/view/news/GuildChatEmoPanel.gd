## GuildChatEmoPanel — ported from src/game/guild/view/guild-message/GuildChatEmoPanel.js (GuildChatEmoPanel)
## The emoticon picker of the guild messages screen: 16 emos (4 per row) on a panel sliding up from the bottom;
## a tap sends the emo (GuildChatEmoIcon) and hides the panel.
class_name GuildChatEmoPanel
extends PopupBehavior

const MAX_COL := 4
const NUM_EMO := 16
const ROW_HEIGHT := 115
const PANEL_TOP_Y := 580.0  # Cocos y of the panel's top when shown

var _imgPanel: Control = null
var _imgBox: Control = null
var _emoes: Array = []


static func create() -> GuildChatEmoPanel:
	return GuildChatEmoPanel.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildChatEmoPanel)
	_imgPanel = ui("_imgPanel")
	_imgBox = ui("_imgBox")
	_btnClose = ui("_btnClose") as BaseButton
	_initPopup(100)
	_emoes = []
	_imgPanel.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPanel, true, true)


func ovr_rootNode() -> Control:
	return _imgPanel


func _ready() -> void:
	super()
	_syncEmoticon()


func _syncEmoticon() -> void:
	var nRow := roundi(float(NUM_EMO) / MAX_COL)
	for i in range(1, NUM_EMO + 1):
		var emo := GuildChatEmoIcon.create()
		emo.setEmo(i)
		emo.scale = Vector2.ONE * 0.75
		emo.setOnTouchedFunc(func(_e): hide_popup())
		_emoes.append(emo)
		_imgBox.add_child(emo)
	_layout(nRow)


func _layout(nRow: int) -> void:
	if nRow <= 0:
		return
	var boxHeight := 100.0
	var popupHeight := 130.0
	var newBoxHeight := boxHeight + (nRow - 1) * ROW_HEIGHT
	var newPopupHeight := popupHeight + (nRow - 1) * ROW_HEIGHT
	_imgPanel.size = Vector2(_imgPanel.size.x, newPopupHeight)
	_imgPanel.pivot_offset = Vector2(_imgPanel.size.x * 0.5, 0)
	# _imgBox centred in the panel (y = panel.height * 0.5), height newBoxHeight
	_imgBox.anchor_top = 0.5
	_imgBox.anchor_bottom = 0.5
	_imgBox.offset_top = -newBoxHeight * 0.5
	_imgBox.offset_bottom = newBoxHeight * 0.5
	# _btnClose (anchor centre) at Cocos y = panel.height - 15
	var bh := _btnClose.offset_bottom - _btnClose.offset_top
	_btnClose.anchor_top = 0
	_btnClose.anchor_bottom = 0
	_btnClose.offset_top = 15 - bh * 0.5
	_btnClose.offset_bottom = 15 + bh * 0.5
	# emos: (bx + col * dx, by + row * dy) Cocos in the box, bx = width * 0.15, by = height - 65, dx 125, dy -105
	var boxWidth := _imgPanel.size.x * (_imgBox.anchor_right - _imgBox.anchor_left) + _imgBox.offset_right - _imgBox.offset_left
	var bx := boxWidth * 0.15
	var dx := 125.0
	var dy := 105.0
	for i in _emoes.size():
		var col := i % MAX_COL
		var row := i / MAX_COL
		(_emoes[i] as Control).position = Vector2(bx + col * dx, 65 + row * dy)


## show(): the panel slides up from under the screen (its top from Cocos y -10 to 580) and fades in
func playShowAnimation(callback: Callable) -> void:
	var win := GameUtils.getWinSize(self)
	var x := win.x * 0.5 - _imgPanel.size.x * 0.5
	_imgPanel.modulate.a = 0.0
	_imgPanel.position = Vector2(x, win.y + 10)
	var t := _imgPanel.create_tween()
	t.set_parallel(true)
	t.tween_property(_imgPanel, "modulate:a", 1.0, 0.2)
	t.tween_property(_imgPanel, "position:y", win.y - PANEL_TOP_Y, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(callback)


## hide(): the background fades, the panel slides back down and fades out
func playHideAnimation(callback: Callable) -> void:
	var win := GameUtils.getWinSize(self)
	if _bgr:
		_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)
	var t := _imgPanel.create_tween()
	t.set_parallel(true)
	t.tween_property(_imgPanel, "modulate:a", 0.0, 0.2)
	t.tween_property(_imgPanel, "position:y", win.y + 10, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(callback)


func getEmoes() -> Array:
	return _emoes

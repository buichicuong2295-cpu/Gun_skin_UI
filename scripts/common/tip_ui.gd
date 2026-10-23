## TipUI — ported from src/game/ui/TipUI.js (layout Res.QstTips, 350×154)
## A tip bubble (default text txt_quest_gift_hint): runActionShow pops the bubble in (0.1 -> 1.1 -> 1, fade in 0.4 s),
## runActionHide hides it. The node's origin is the layout's bottom-left (Cocos anchor 0, 0).
## gc.isth / isSpanishLanguage / isbr font sizes: those markets are not ported (VN only).
class_name TipUI
extends BaseNode


func _init() -> void:
	super()
	syncAllChild(Res.QstTips)
	_rootNode.position = Vector2(0, -_rootNode.size.y)  # cocos y up: the layout sits above the origin
	localize()


func localize() -> void:
	var label: Label = ui("labelContent")
	label.text = Localization.text("txt_quest_gift_hint")
	Utility._settings(label).font = Utility.getDefaultFont()
	var bgr: Control = ui("imageBgr")
	TextUtils.adjustFontSizeWithArea(label, bgr.size - Vector2(5, 5))  # smallerText(width - 5, height - 5)


func runActionShow() -> void:
	visible = true
	var bgr: Control = ui("imageBgr")
	bgr.pivot_offset = bgr.size * 0.5
	bgr.scale = Vector2.ONE * 0.1
	bgr.modulate.a = 100 / 255.0
	var t := bgr.create_tween()
	t.tween_property(bgr, "scale", Vector2.ONE * 1.1, 0.2)
	t.tween_property(bgr, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	bgr.create_tween().tween_property(bgr, "modulate:a", 1.0, 0.4)


func runActionHide() -> void:
	visible = false


func setTip(tip: String) -> void:
	(ui("labelContent") as Label).text = tip


## alginCenter: the bubble centred on the origin
func alginCenter() -> void:
	var bgr: Control = ui("imageBgr")
	bgr.position = -bgr.size * 0.5 - _rootNode.position

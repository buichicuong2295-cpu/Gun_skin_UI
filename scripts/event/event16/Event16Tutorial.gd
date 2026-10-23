## Event16Tutorial — src/game/event/event16/view/Event16Tutorial.js (the theme's Event16Tutorial layout): the three
## steps (catch the festival fish -> fruits, collect them, exchange them) pop in one after the other, with the drop
## rates line under step 1.
class_name Event16Tutorial
extends PopupBehavior

var _stepNodes: Array = []
var _txtRate: Label = null
var _txtCallout02: HtmlText = null
var _tokenNameOnly := ""
var _txtBasketLimitHint: Label = null

## the basket limit line (basket mode) above the close button
const BASKET_HINT_FONT_SIZE := 22
const BASKET_HINT_WIDTH := 560
const BASKET_HINT_MARGIN_BOTTOM := 8


func _init() -> void:
	super()
	var mgr := Event16Manager.getInstance()
	syncAllChild(mgr.getCCS("Event16Tutorial"))
	mgr.retheme(self)
	_initPopup(220)
	setKeepOnHide(true)
	(ui("_btnOk") as BaseButton).pressed.connect(_onBtnCloseClicked)
	var light: Control = ui("_imgLight2")
	light.pivot_offset = light.size * 0.5
	light.create_tween().set_loops().tween_property(light, "rotation_degrees", 180.0, 2.5).as_relative()
	_localize()
	_hideNodes()


func _localize() -> void:
	var mgr := Event16Manager.getInstance()
	var cfg := mgr.getConfig()
	var fish: TextureRect = ui("_imgTienCa")
	var ft := mgr.getFrame(cfg.getFishSpritePrefix() + "00000.png")
	if ft:
		fish.texture = ft
		fish.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fish.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	(ui("_txtOk") as Label).text = Localization.text("txt_ok").to_upper()
	(ui("_txtTitle") as Label).text = Localization.text("txt_guide").to_upper()
	var hl := "#ffff00"
	var tokenNameOnly := "<color = %s> %s</color>" % [hl, cfg.getEventTokenName()]  # RichTextBuilder.addPadding(1).color
	var s1 := Localization.text("txt_event16_tut_1").replace("{item}", "").replace("{fishName}", cfg.getFishName()).replace("@color@", hl)
	var images := ""
	for fid in Event16Data.getInstance().getAllFruitIds():
		var tex := mgr.getFrame(Event16Constants.getFruitImageFromId(fid))
		if tex:
			images += "<image = %s>0.4</image>" % tex.resource_path  # RichTextUtils.image (the theme's frame)
	s1 += "\n" + images
	var c1 := HtmlText.createFromText(ui("_txtCallout01"))
	c1.setString(HtmlText.richTextStrToHtmlStr(s1))
	var c2 := HtmlText.createFromText(ui("_txtCallout02"))
	_txtCallout02 = c2
	_tokenNameOnly = tokenNameOnly
	var c3 := HtmlText.createFromText(ui("_txtCallout03"))
	c3.setString(HtmlText.richTextStrToHtmlStr(Localization.text("txt_event16_tut_3").replace("{item}", tokenNameOnly)))
	# the drop rates line under step 1
	_txtRate = Utility.createText("50%  38.8%  10%  1%  0.2%", 20)
	c1.get_parent().add_child(_txtRate)
	_stepNodes = [c1, c2, c3, _txtRate]
	_initTextBasketLimitHint()


## the basket limit hint (basket mode only), right above _btnOk, fitted on one line
func _initTextBasketLimitHint() -> void:
	var btn: Control = ui("_btnOk")
	_txtBasketLimitHint = Utility.createText(Localization.text("txt_event16_basket_limit_hint"), BASKET_HINT_FONT_SIZE)
	_txtBasketLimitHint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_txtBasketLimitHint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	LabelStyle.enableOutline(_txtBasketLimitHint, Color(0, 0, 0), 2)
	btn.get_parent().add_child(_txtBasketLimitHint)
	var h := BASKET_HINT_FONT_SIZE + 10
	_txtBasketLimitHint.size = Vector2(BASKET_HINT_WIDTH, h)
	TextUtils.fitTextWidth(_txtBasketLimitHint, BASKET_HINT_WIDTH)  # autoFitSingleLine
	_txtBasketLimitHint.size = Vector2(BASKET_HINT_WIDTH, h)
	# anchor (0.5, 0) at (btn.x, btn top + margin), Cocos y up: same anchors as the button (not resolved before the
	# node is in the tree), offsets right above it
	var cx := (btn.offset_left + btn.offset_right) * 0.5
	_txtBasketLimitHint.anchor_left = btn.anchor_left
	_txtBasketLimitHint.anchor_right = btn.anchor_left
	_txtBasketLimitHint.anchor_top = btn.anchor_top
	_txtBasketLimitHint.anchor_bottom = btn.anchor_top
	_txtBasketLimitHint.offset_left = cx - BASKET_HINT_WIDTH * 0.5
	_txtBasketLimitHint.offset_right = cx + BASKET_HINT_WIDTH * 0.5
	_txtBasketLimitHint.offset_bottom = btn.offset_top - BASKET_HINT_MARGIN_BOTTOM
	_txtBasketLimitHint.offset_top = _txtBasketLimitHint.offset_bottom - h


## basket mode: step 2 says txt_event16_tut_4 and the basket limit line shows. Again at each show (the mode may change)
func _updateBasketMode() -> void:
	var isBasketMode := Event16Data.getInstance().isBasketMode()
	_txtCallout02.setString(HtmlText.richTextStrToHtmlStr(Localization.text(
		"txt_event16_tut_4" if isBasketMode else "txt_event16_tut_2").replace("{item}", _tokenNameOnly)))
	_txtBasketLimitHint.visible = isBasketMode


func show_popup() -> void:
	_updateBasketMode()
	super()


## under step 1's text (its real height is known once laid out)
func _placeRateLine() -> void:
	var c1: HtmlText = _stepNodes[0]
	var ms := _txtRate.get_minimum_size()
	_txtRate.size = ms
	var center := c1.position + c1.size * 0.5
	_txtRate.position = Vector2(center.x - ms.x * 0.5, center.y + c1.getRealContentSize().y * 0.5 + 20 - ms.y * 0.5)


func _hideNodes() -> void:
	for n in _stepNodes:
		if is_instance_valid(n):
			n.pivot_offset = n.size * 0.5
			n.scale = Vector2.ZERO


func _showNodes() -> void:
	_placeRateLine()
	for i in _stepNodes.size():
		var n: Control = _stepNodes[i]
		if not is_instance_valid(n):
			continue
		n.pivot_offset = n.size * 0.5
		var t := n.create_tween()
		t.tween_interval(i * 0.4)
		t.tween_property(n, "scale", Vector2.ONE, 0.2)


func _onShowDone() -> void:
	super()
	_showNodes()


func _onHideDone() -> void:
	super()
	_hideNodes()

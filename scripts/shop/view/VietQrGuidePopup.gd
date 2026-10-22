## VietQrGuidePopup — ported from src/game/shop/ui/vn/VietQrGuidePopup.js (layout Res.ccs_payment_VietQrGuidePopup)
## How to pay by VietQR: 4 steps in a scrolling list, a slider on the right follows the scroll.
## The layout's list (_listView) keeps its node; its step panels move into a ScrollList.
class_name VietQrGuidePopup
extends PopupBehavior

const POPUP_NAME := "VietQrGuidePopup"

var _scroll: ScrollList = null
var _steps: Array = []


static func showPopup() -> VietQrGuidePopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var existing := parent.get_node_or_null(POPUP_NAME) as VietQrGuidePopup
	if existing:
		return existing
	var p := VietQrGuidePopup.new()
	p.name = POPUP_NAME
	p.z_index = 100
	parent.add_child(p)
	p.show_popup()
	return p


func _init() -> void:
	super()
	syncAllChild(Res.ccs_payment_VietQrGuidePopup)
	_initPopup(180)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	var lv: Control = ui("_listView")
	lv.clip_contents = true
	_steps = lv.get_children().filter(func(c): return c is Control)
	_scroll = ScrollList.new()
	_scroll.size = lv.size
	for c in _steps:
		lv.remove_child(c)
		c.owner = null
		var sz := Vector2(c.offset_right - c.offset_left, c.offset_bottom - c.offset_top)
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		c.custom_minimum_size = sz
		c.size = sz
		if c is Panel:
			(c as Panel).add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	lv.add_child(_scroll)


func _ready() -> void:
	super()
	_scroll.size = (ui("_listView") as Control).size
	for c in _steps:
		_scroll.add_item(c)


func _process(_dt: float) -> void:
	updateSlider()


## the slider knob follows the scroll (top = start)
func updateSlider() -> void:
	var bg: Control = ui("_imgSliderBg")
	var inner: Control = ui("_imgSliderInner")
	var percent := getCurrentPercentScroll()
	var available := bg.size.y * 0.98 - inner.size.y
	inner.position.y = bg.size.y * 0.01 + (1.0 - percent) * available


## 1 at the top, 0 at the bottom
func getCurrentPercentScroll() -> float:
	if _scroll == null or _scroll._max_scroll <= 0:
		return 1.0
	return 1.0 - clampf(_scroll._scroll_offset / _scroll._max_scroll, 0.0, 1.0)

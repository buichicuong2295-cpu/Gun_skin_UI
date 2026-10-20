## InventoryTabButtonUI — ported from InventoryTabButtonUI in src/game/inventory/view/InventoryTabUI.js
## (layout Ccs.InventoryBtnTabUI): a category tab; left / middle / right textures, active = disabled + cyan text.
## The node's origin is the button's bottom-left corner.
class_name InventoryTabButtonUI
extends BaseNode

const TYPE_LEFT := 1
const TYPE_MIDDLE := 2
const TYPE_RIGHT := 3
const CONFIG := {
	TYPE_LEFT: {"normal": "inventory_tab_left_1.png", "disable": "inventory_tab_left_2.png"},
	TYPE_MIDDLE: {"normal": "inventory_tab_mid_1.png", "disable": "inventory_tab_mid_2.png"},
	TYPE_RIGHT: {"normal": "inventory_tab_right_1.png", "disable": "inventory_tab_right_2.png"},
}

var _callback: Callable = Callable()
var _category: String = ItemConstants.CATEGORY.NONE


func _init() -> void:
	super()
	syncAllChild(Ccs.InventoryBtnTabUI)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btn") and _callback.is_valid():
		_callback.call()


func setCategory(c: String) -> void:
	_category = c


func getCategory() -> String:
	return _category


func setCallback(cb: Callable) -> void:
	_callback = cb


func setText(text: String) -> void:
	var t: Label = ui("_txt")
	t.text = text
	TextUtils.fitTextWidth(t, (ui("_btn") as Control).size.x * 0.95)


func setType(type: int) -> void:
	var c: Dictionary = CONFIG.get(type, CONFIG[TYPE_LEFT])
	UIUtils.loadButtonTextures(ui("_btn"), c["normal"], c["normal"], c["disable"])


func activate(b: bool) -> void:
	(ui("_btn") as BaseButton).disabled = b
	var t: Label = ui("_txt")
	Utility.setTextColor(t, Color("#00fffc") if b else Color("#137ed8"))
	Utility.setOutline(t, Color("#3f5a76") if b else Color("#21375B"), 2)


func getWidth() -> float:
	return (ui("_btn") as Control).size.x

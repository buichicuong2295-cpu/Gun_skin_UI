## EndlessBossShopTabButton — ported from src/game/endless-boss/view/shop/EndlessBossShopTabButton.js
## (+ ck.TabSelectorItem) Equipment / skin sub-tab of the shop: white outlined name when selected, cyan otherwise.
class_name EndlessBossShopTabButton
extends BaseNode

var _id := -1
var _pressCallback: Callable = Callable()


static func adoptFrom(placeholder: Control) -> EndlessBossShopTabButton:
	var b := EndlessBossShopTabButton.new()
	EventUiUtils.adopt(b, placeholder)
	EndlessBossUi.setContainer(b, b.ui("_layoutRoot"))
	GameUtils.initPressableWidget(b.ui("_layoutRoot"), b.onPressed)
	b.setSelected(false)
	return b


func onPressed() -> void:
	if _pressCallback.is_valid():
		_pressCallback.call(self)


func getID() -> int: return _id
func setPressCallback(cb: Callable) -> void: _pressCallback = cb


## ck.TabSelectorItemData {id, name}
func setData(id: int, tabName: String) -> void:
	_id = id
	(ui("_txtName") as Label).text = tabName
	setRedDotVisible(false)


func setRedDotVisible(v: bool) -> void:
	(ui("_imgRedDot") as Control).visible = v


func setSelected(isSelected: bool) -> void:
	(ui("_imgBgrSelected") as Control).visible = isSelected
	(ui("_imgBgrNormal") as Control).visible = not isSelected
	if isSelected:
		(ui("_imgRedDot") as Control).visible = false
	var txt: Label = ui("_txtName")
	var ls := Utility._settings(txt)
	ls.outline_size = 0
	ls.shadow_color = Color(0, 0, 0, 0)
	if isSelected:
		Utility.setTextColor(txt, Color.WHITE)
		Utility.setOutline(txt, Color.BLACK, 1)
		EndlessBossUi.setShadow(txt, Color.BLACK, Vector2(0, -1))
	else:
		Utility.setTextColor(txt, Color("#00FFFC"))

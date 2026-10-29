## EndlessBossTabButton — ported from src/game/endless-boss/view/main/EndlessBossTabButton.js (+ ck.TabSelectorItem,
## EndlessBossTabButtonData.js as the inner class Data) A bottom navigation button: icon, name, selected background,
## red dot, the bouncing "upgrade" arrow; the payment tab shows the forge icon (EndlessBossPaymentIcon) instead of
## its image in _nodeCustomIcon.
class_name EndlessBossTabButton
extends BaseNode

var _data: Data = null
var _id := -1
var _pressCallback: Callable = Callable()
var _txtName: Control = null
var _imgUpgradeOriginPos = null
var _layer = null  # EndlessBossLayer


static func adoptFrom(placeholder: Control) -> EndlessBossTabButton:
	var b := EndlessBossTabButton.new()
	EventUiUtils.adopt(b, placeholder)
	b._initTab()
	return b


## ck.TabSelectorItem.ctor
func _initTab() -> void:
	GameUtils.initPressableWidget(ui("_layoutRoot"), onPressed)
	_txtName = ui("_txtName") if hasUi("_txtName") else (ui("_labelTimeRemain") if hasUi("_labelTimeRemain") else null)
	setSelected(false)


func onPressed() -> void:
	if _pressCallback.is_valid():
		_pressCallback.call(self)


func getID() -> int: return _id
func setID(id: int) -> void: _id = id
func setPressCallback(cb: Callable) -> void: _pressCallback = cb
func getData() -> Data: return _data


func setData(data: Data) -> void:
	if not data:
		return
	_data = data
	setID(data.getID())
	setTabName(data.getName())
	setRedDotVisible(false)
	UIUtils.loadTexture(ui("_imgIcon"), data.getImg())
	if data.getLayoutCls() == "home":
		(ui("_imgIcon") as Control).scale = Vector2.ONE


func setTabName(s: String) -> void:
	if is_instance_valid(_txtName) and _txtName is Label:
		(_txtName as Label).text = s


func setRedDotVisible(v: bool) -> void:
	for n in ["_imgRedDot", "_imgReddotRanking"]:
		if hasUi(n):
			(ui(n) as Control).visible = v
			return


func setSelected(isSelected: bool) -> void:
	if hasUi("_imgBgrSelected"):
		(ui("_imgBgrSelected") as Control).visible = isSelected
	if hasUi("_imgBgrNormal"):
		(ui("_imgBgrNormal") as Control).visible = not isSelected
	if isSelected and hasUi("_imgRedDot"):
		(ui("_imgRedDot") as Control).visible = false
	var icon: Control = ui("_imgIcon")
	var customIcon: Control = ui("_nodeCustomIcon") if hasUi("_nodeCustomIcon") else null
	if isSelected:
		UIUtils.setPositionByPercent(icon, 0.5, 0.6)
		if customIcon:
			UIUtils.setPositionByPercent(customIcon, 0.5, 0.6)
		setImgUpgradeVisible(false)
		_outline(Color("#1F48C4"))
	else:
		UIUtils.setPositionByPercent(icon, 0.5, 0.5)
		if customIcon:
			UIUtils.setPositionByPercent(customIcon, 0.5, 0.5)
		_outline(Color.BLACK)


func _outline(c: Color) -> void:
	if is_instance_valid(_txtName) and _txtName is Label:
		Utility.setOutline(_txtName, c, 2)


func setImgUpgradeVisible(v: bool) -> void:
	if not hasUi("_imgUpgrade"):
		return
	var img: Control = ui("_imgUpgrade")
	if _imgUpgradeOriginPos == null:  # the offsets: the button may not be in the tree yet (position not laid out)
		_imgUpgradeOriginPos = Vector2(img.offset_top, img.offset_bottom)
	EndlessBossUi.stopMoveUpDown(img)
	img.offset_top = _imgUpgradeOriginPos.x
	img.offset_bottom = _imgUpgradeOriginPos.y
	img.visible = v
	if v:
		EndlessBossUi.moveUpDownForever(img, 1.0, 5)


## the payment tab: the forge icon in _nodeCustomIcon (centred on it), the tab image hidden
func enablePaymentIcon() -> void:
	var paymentIcon := EndlessBossPaymentIcon.create(0.6)
	paymentIcon.setLayer(_layer)
	var node: Control = ui("_nodeCustomIcon")
	node.add_child(paymentIcon)
	paymentIcon.position = -paymentIcon.size * 0.5
	(ui("_imgIcon") as Control).visible = false


func getPaymentIcon() -> EndlessBossPaymentIcon:
	if not hasUi("_nodeCustomIcon"):
		return null
	for c in (ui("_nodeCustomIcon") as Node).get_children():
		if c is EndlessBossPaymentIcon:
			return c
	return null


func setLayer(layer) -> void:
	_layer = layer


## EndlessBossTabButtonData (ck.TabSelectorItemData): id, name, icon, the tab it opens ("shop", "home"...)
class Data extends RefCounted:
	var _id := 0
	var _name := ""
	var _img := ""
	var _layoutCls := ""

	static func create(id: int, tabName: String, img: String, layoutCls: String) -> Data:
		var d := Data.new()
		d._id = id
		d._name = tabName
		d._img = img
		d._layoutCls = layoutCls
		return d

	func getID() -> int: return _id
	func getName() -> String: return _name
	func getImg() -> String: return _img
	func getLayoutCls() -> String: return _layoutCls

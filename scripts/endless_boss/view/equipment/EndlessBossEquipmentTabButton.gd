## EndlessBossEquipmentTabButton — ported from src/game/endless-boss/view/equipment/EndlessBossEquipmentTabButton.js
## (+ ck.TabSelectorItem; layout Ccs.EndlessBossEquipmentTabButton) The Gear / Skin sub-tab switch on top of the
## equipment and the skin tabs: icon + name centred, the selected background.
class_name EndlessBossEquipmentTabButton
extends BaseNode

var _id := -1
var _pressCallback: Callable = Callable()


static func adoptFrom(placeholder: Control) -> EndlessBossEquipmentTabButton:
	var b := EndlessBossEquipmentTabButton.new()
	EventUiUtils.adopt(b, placeholder)
	EndlessBossUi.setContainer(b, b.ui("_layoutRoot"))
	GameUtils.initPressableWidget(b.ui("_layoutRoot"), b.onPressed)
	b.setSelected(false)
	return b


func onPressed() -> void:
	if _pressCallback.is_valid():
		_pressCallback.call(self)


func getID() -> int: return _id
func setID(id: int) -> void: _id = id
func setPressCallback(cb: Callable) -> void: _pressCallback = cb


func setSelected(isSelected: bool) -> void:
	(ui("_imgBgrSelected") as Control).visible = isSelected
	(ui("_imgBgrNormal") as Control).visible = not isSelected
	if isSelected:
		(ui("_imgRedDot") as Control).visible = false


func isSelected() -> bool:
	return (ui("_imgBgrSelected") as Control).visible


func setTabName(s: String) -> void:
	var txt: Label = ui("_txtName")
	txt.text = s


func setRedDotVisible(v: bool) -> void:
	(ui("_imgRedDot") as Control).visible = v


## UIUtils.loadTexture (resizes to the frame)
func setTabImgIcon(img: String) -> void:
	Utility.reloadImageTexture(ui("_imgIcon"), img)


## the icon and the name centred together, 10 px apart (the label at its text width)
func alignCenterIconName() -> void:
	var icon: Control = ui("_imgIcon")
	var txt: Label = ui("_txtName")
	var ax := txt.pivot_offset.x / txt.size.x if txt.size.x > 0 else 0.5
	var cx := txt.position.x + txt.pivot_offset.x
	var w := txt.get_combined_minimum_size().x
	if w > 0:
		txt.size.x = w
		txt.pivot_offset.x = w * ax
		txt.position.x = cx - txt.pivot_offset.x
	EndlessBossUi.alignCenterNodes([icon, txt], 10)

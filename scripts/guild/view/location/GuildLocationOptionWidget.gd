## GuildLocationOptionWidget — ported from src/game/guild/view/guild-location/GuildLocationOptionWidget.js (layout
## Ccs.GuildLocationOptionWidget): one province of the location dropdown (selected: light background, dark text).
## A list item of the dropdown's ScrollList (UIUtils.setContainer: the widget is the 200 x 35 row).
class_name GuildLocationOptionWidget
extends BaseNode

var _value: Dictionary = {}  # GuildProvinceInfo {code, name, ...}
var _isSelected = null  # undefined until the first setIsSelected
var _callback := Callable()


## GuildLocationOptionWidget.create(option)
static func create(option: Dictionary) -> GuildLocationOptionWidget:
	var w := GuildLocationOptionWidget.new()
	w.syncAllChild(Ccs.GuildLocationOptionWidget)
	GuildInfoUi.setContainer(w, w.ui("_layoutRoot"))
	(w.ui("_layoutRoot") as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	w.setIsSelected(false)
	w.setOptionValue(option)
	return w


func setOptionValue(value: Dictionary) -> void:
	_value = value
	(ui("_txtOption") as Label).text = str(value.get("name", ""))


func setIsSelected(isSelected: bool) -> void:
	if _isSelected is bool and isSelected == _isSelected:
		return
	_isSelected = isSelected
	(ui("_imgSelected") as Control).visible = isSelected
	LabelStyle.setTextColor(ui("_txtOption"), Color("#7F3F24") if isSelected else Color("#F8E3D4"))


func getOptionId() -> String:
	return str(_value.get("code", ""))


func getOptionValue() -> Dictionary:
	return _value


func setPressedCallback(callback: Callable) -> void:
	_callback = callback


## UIUtils.initPressableWidget(_layoutRoot): the dropdown's list routes the taps here (drag-aware)
func onPressed() -> void:
	if _callback.is_valid():
		_callback.call(self)

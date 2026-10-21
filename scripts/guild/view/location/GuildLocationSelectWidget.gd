## GuildLocationSelectWidget — ported from src/game/guild/view/guild-location/GuildLocationWidget.js
## (GuildLocationSelectWidget, layout Ccs.GuildLocationSelectWidget): the province picker of the search / create /
## edit popups: the selected province's name, a tap opens the dropdown (below, or above with top()); choosing a
## province calls the change callback (not for the initial selection). Zero-size node: its origin is the centre
## of the box.
class_name GuildLocationSelectWidget
extends BaseNode

var _options: Array = []  # GuildProvinceInfo dicts {code, name}
var _selectedOption = null  # Dictionary or null
var _onChangeCallback := Callable()
var _previousOptionId := ""
var _dropdown: GuildLocationDropdown = null


static func create() -> GuildLocationSelectWidget:
	var w := GuildLocationSelectWidget.new()
	w.syncAllChild(Ccs.GuildLocationSelectWidget)
	GuildInfoUi.applyTextures(w, "GuildLocationSelectWidget")
	w._dropdown = GuildLocationDropdown.adoptFrom(w.ui("_dropdown"))
	GameUtils.initPressableWidget(w.ui("_layoutRoot"), w.onPressed)
	w._initDropdown()
	w.bottom()
	return w


func _initDropdown() -> void:
	_dropdown.setSelectOptionCallback(onSelectOption)
	_dropdown.visible = false


func onSelectOption(option: Dictionary) -> void:
	_dropdown.hide_dropdown()
	selectOptionId(str(option.get("code", "")))


## options: GuildProvinceInfo dicts; selectedOptionId: selected without calling the change callback
func setOptions(options: Array, selectedOptionId: String = "") -> void:
	_options = options
	_dropdown.setOptions(options)
	if selectedOptionId != "":
		_previousOptionId = selectedOptionId  # avoid trigger onChange
		selectOptionId(selectedOptionId)


func selectFirstOption() -> void:
	if _options.is_empty():
		return
	var firstOption: Dictionary = _options[0]
	_previousOptionId = str(firstOption.get("code", ""))  # avoid trigger onChange
	selectOptionId(_previousOptionId)


func showDropdown() -> void:
	if _dropdown:
		_dropdown.show_dropdown()


func onPressed() -> void:
	showDropdown()


func selectOptionId(optionId: String) -> void:
	_selectedOption = null
	for o in _options:
		if str(o.get("code", "")) == optionId:
			_selectedOption = o
			break
	if _selectedOption != null:
		_dropdown.selectOptionId(optionId)
		(ui("_txtLocation") as Label).text = str(_selectedOption.get("name", ""))
		if optionId != _previousOptionId:
			_previousOptionId = optionId
			if _onChangeCallback.is_valid():
				_onChangeCallback.call(optionId)
	elif not _options.is_empty():
		selectFirstOption()


## the dropdown opens above the box (playCCSAnimDropdownTop)
func top() -> void:
	_playDropdownAnim("dropdownTop")


## the dropdown opens below the box (playCCSAnimDropdownBottom)
func bottom() -> void:
	_playDropdownAnim("dropdownBottom")


## the one-key timeline: the dropdown's position (also out of the tree)
func _playDropdownAnim(animName: String) -> void:
	if _action == null or not _action.has_animation(animName) or _dropdown == null:
		return
	var anim := _action.get_animation(animName)
	if anim.get_track_count() > 0 and anim.track_get_key_count(0) > 0:
		# top-left anchors: out of the tree the parent has no size to resolve the layout's anchor (0.4723, 1)
		_dropdown.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_dropdown.position = anim.track_get_key_value(0, 0)


func getSelectedOption():
	return _selectedOption


func getSelectedId() -> String:
	return str(_selectedOption.get("code", "")) if _selectedOption != null else ""


func setOnChangeCallback(callback: Callable) -> void:
	_onChangeCallback = callback


func getDropdown() -> GuildLocationDropdown:
	return _dropdown

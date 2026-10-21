## GuildLocationDropdown — ported from src/game/guild/view/guild-location/GuildLocationDropdown.js (layout
## Ccs.GuildLocationDropdown, nested in GuildLocationSelectWidget): the province list (ScrollList) with a scroll
## track on the right (drag the thumb / tap the track to jump); a tap outside closes it. Zero-size node: its origin
## is the centre of the list box (UIUtils.setContainer anchor (0.5, 0.5)).
class_name GuildLocationDropdown
extends BaseNode

const ITEM_GAP := 2.0  # setItemsMargin(2)
const LIST_BG := Color(199 / 255.0, 158 / 255.0, 132 / 255.0, 229 / 255.0)
const MIN_THUMB_HEIGHT := 80.0

var _thumbDragging := false
var _touchBeganY := 0.0
var _optionWidgets: Array = []  # GuildLocationOptionWidget
var _options: Array = []  # GuildProvinceInfo dicts
var _selectedOptionId := ""
var _selectOptionCallback := Callable()
var _isShown := false
var _scrolled := false
var _optionWidgetsInited := false
var _scrollList: ScrollList = null
var _lastPercent := -1.0


static func create() -> GuildLocationDropdown:
	var d := GuildLocationDropdown.new()
	d.syncAllChild(Ccs.GuildLocationDropdown)
	d._initDropdown()
	return d


## the select widget's layout instances it as a plain node
static func adoptFrom(placeholder: Control) -> GuildLocationDropdown:
	var d := GuildLocationDropdown.new()
	EventUiUtils.adopt(d, placeholder)
	d._initDropdown()
	return d


func _initDropdown() -> void:
	initState()
	initEvents()


func initState() -> void:
	_options = []
	_optionWidgets = []
	var list: Control = ui("_listOptions")
	var listSize := (ui("_layoutRoot") as Control).size  # the list fills the box (its anchors resolve in the tree)
	var bg := ColorRect.new()  # the ListView's background colour
	bg.name = "_bg"
	bg.color = LIST_BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	list.add_child(bg)
	_scrollList = ScrollList.new()
	_scrollList.name = "_scrollList"
	_scrollList.separation = ITEM_GAP
	_scrollList.size = listSize
	_scrollList.custom_minimum_size = listSize
	_scrollList.clip_contents = true
	list.add_child(_scrollList)
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	set_process(false)


func initEvents() -> void:
	_scrollList.item_clicked.connect(func(item: Control):
		if item is GuildLocationOptionWidget:
			(item as GuildLocationOptionWidget).onPressed())
	var track: Control = ui("_layoutScrollTrack")
	track.mouse_filter = Control.MOUSE_FILTER_STOP
	track.gui_input.connect(_onTrackInput)


## the list box takes the taps while shown (the layout leaves it touch-through)
func _setTouchable(b: bool) -> void:
	(ui("_layoutRoot") as Control).mouse_filter = Control.MOUSE_FILTER_STOP if b else Control.MOUSE_FILTER_IGNORE


## the track: drag the thumb, or tap the track to jump there (thumbHeight / 2 .. track.height - thumbHeight / 2)
func _onTrackInput(event: InputEvent) -> void:
	var track: Control = ui("_layoutScrollTrack")
	var thumb: Control = ui("_layoutScrollThumb")
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_thumbDragging = false
			return
		var localY: float = event.position.y
		var thumbRect := Rect2(thumb.position, thumb.size)
		_thumbDragging = false
		if thumbRect.has_point(event.position):
			_thumbDragging = true
			_touchBeganY = event.global_position.y
			return
		var thumbHeight := thumb.size.y
		var percent := (localY - thumbHeight / 2) / maxf(1.0, track.size.y - thumbHeight)
		_scrollToPercent(clampf(percent, 0, 1))
	elif event is InputEventMouseMotion and _thumbDragging:
		var placement: float = event.global_position.y - _touchBeganY
		_touchBeganY = event.global_position.y
		var newThumbY := thumb.position.y + placement
		var percent := newThumbY / maxf(1.0, track.size.y - thumb.size.y)
		_jumpToPercent(clampf(percent, 0, 1))


## percent 0 (top) .. 1 (bottom)
func _scrollToPercent(percent: float) -> void:
	_updateScrollThumb(percent)
	_jumpToPercent(percent)


func _jumpToPercent(percent: float) -> void:
	if _scrollList == null:
		return
	_scrollList._stopInertia()
	_scrollList._scroll_offset = percent * _scrollList._max_scroll
	_scrollList._applyScroll()


## getCurrentPercentScroll: 0 at the top, 1 at the bottom
func getCurrentPercentScroll() -> float:
	if _scrollList == null or _scrollList._max_scroll <= 0:
		return 0.0
	return clampf(_scrollList._scroll_offset / _scrollList._max_scroll, 0, 1)


## _scrollListener: the thumb follows the list
func _process(_delta: float) -> void:
	var p := getCurrentPercentScroll()
	if p != _lastPercent:
		_lastPercent = p
		_updateScrollThumb(p)


func _updateScrollThumb(percent: float) -> void:
	var track: Control = ui("_layoutScrollTrack")
	var thumb: Control = ui("_layoutScrollThumb")
	thumb.anchor_top = 0
	thumb.anchor_bottom = 0
	thumb.position.y = percent * (track.size.y - thumb.size.y)


func _updateThumbHeight() -> void:
	if _scrollList == null or not is_instance_valid(_scrollList):
		return
	var content := _scrollList.get_content()
	if content == null or content.size.y <= 0:
		return
	var ratioHeight := _scrollList.size.y / content.size.y
	if ratioHeight >= 1:
		return
	var track: Control = ui("_layoutScrollTrack")
	var thumb: Control = ui("_layoutScrollThumb")
	thumb.anchor_top = 0
	thumb.anchor_bottom = 0
	thumb.size.y = maxf(track.size.y * ratioHeight, MIN_THUMB_HEIGHT)
	thumb.pivot_offset.y = thumb.size.y * 0.5
	_lastPercent = -1.0
	_updateScrollThumb(0)


## options: GuildProvinceInfo dicts {code, name}
func setOptions(options: Array) -> void:
	_options = options


func show_dropdown(callback := Callable()) -> void:
	if _isShown:
		return
	initOptionWidgets()
	visible = true
	modulate.a = 1.0
	_setTouchable(true)
	set_process(true)
	(func():
		await get_tree().process_frame
		if is_instance_valid(self):
			scrollToSelectedOption()).call()
	ActionGame.doZoomIn(self, 0.0, func():
		_isShown = true
		if callback.is_valid():
			callback.call())


func hide_dropdown(callback := Callable()) -> void:
	_setTouchable(false)
	_thumbDragging = false
	# AnimationUtils.fadeOutThenHide
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)
	t.tween_callback(func():
		visible = false
		modulate.a = 1.0
		_isShown = false
		set_process(false)
		if callback.is_valid():
			callback.call())


func isShown() -> bool:
	return _isShown


func onPressOption(option: GuildLocationOptionWidget) -> void:
	if not is_instance_valid(option):
		return
	selectOptionId(option.getOptionId())
	if _selectOptionCallback.is_valid():
		_selectOptionCallback.call(option.getOptionValue())


func selectOptionId(optionId: String) -> void:
	if not _options.any(func(o): return str(o.get("code", "")) == optionId):
		return
	for w in _optionWidgets:
		w.setIsSelected(w.getOptionId() == optionId)
	_selectedOptionId = optionId


func initOptionWidgets() -> void:
	if _optionWidgetsInited:
		return
	_scrollList.clear_items()
	_optionWidgets = []
	for option in _options:
		var w := GuildLocationOptionWidget.create(option)
		w.setPressedCallback(onPressOption)
		w.setIsSelected(str(option.get("code", "")) == _selectedOptionId)
		_scrollList.add_item(w)
		_optionWidgets.append(w)
	(func():
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(self):
			_updateThumbHeight()).call()
	_optionWidgetsInited = true


## UIUtils.scrollListViewToIndex(list, index, 0, .., -90): the selected row 90 px below the top
func scrollToSelectedOption() -> void:
	if _scrolled:
		return
	_scrolled = true
	var index := -1
	for i in _options.size():
		if str(_options[i].get("code", "")) == _selectedOptionId:
			index = i
			break
	if index < 0 or _optionWidgets.is_empty():
		return
	var itemH: float = (_optionWidgets[0] as Control).size.y + ITEM_GAP
	_scrollList.scroll_to(clampf(index * itemH - 90, 0, _scrollList._max_scroll), 0.0)


func setSelectOptionCallback(callback: Callable) -> void:
	_selectOptionCallback = callback


## a tap outside the list box closes it (the JS touch listener)
func _input(event: InputEvent) -> void:
	if not visible or not _isShown:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var root: Control = ui("_layoutRoot")
		var track: Control = ui("_layoutScrollTrack")
		if not root.get_global_rect().has_point(event.global_position) \
				and not track.get_global_rect().has_point(event.global_position):
			hide_dropdown()

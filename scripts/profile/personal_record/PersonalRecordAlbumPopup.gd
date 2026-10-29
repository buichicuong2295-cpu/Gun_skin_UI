## PersonalRecordAlbumPopup — ported from src/game/profile/personal-record/view/PersonalRecordAlbumPopup.js
## (layout Res.PERSONAL_RECORD_ALBUM_POPUP_CCS): album of titles per year. Cover: year picker (txt_album_<year>
## images sliding left / right), open button (first time: tutorial callouts). Book: the year's medals in a grid of 3
## (ScrollList inside the converted _layoutTitle, tap a medal: its goal in a callout that follows it for 3 s), and
## the year's summary (total buffs, medal counts). Back returns to the cover; hiding resets to the cover.
## The tutorial's hint hands (UIUtils.addHintHand) on the year picker and the open button; ShaderUtils.lightSweep on
## the open button.
class_name PersonalRecordAlbumPopup
extends PopupBehavior

const GREY := Color("#5F5F5F")

var _yearlyRecords: PersonalRecordData = null
var _selectedYear := 0
var _listIcon: Array = []
var _scroll: ScrollList = null
var _content: Control = null
var _titleTopY := 0.0
var _titleOriginalHeight := 0.0
var _currentInfoTitle = null
var _currentInfoTitleWidget: PersonalRecordIcon = null
var _descTween: Tween = null
var _yearTweens: Array = []
var _nodeHints: Array = []


func _init() -> void:
	super()
	syncAllChild(Res.PERSONAL_RECORD_ALBUM_POPUP_CCS)
	_initPopup()
	# _btnBack goes back to the cover, it does not close (PopupBehavior takes it as the close layout)
	if _layoutClose:
		for c in _layoutClose.gui_input.get_connections():
			_layoutClose.gui_input.disconnect(c["callable"])
		_layoutClose = null
	(ui("_layoutHandleTouch") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_imgPanel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_imgBook") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	InventoryItemUI._setText(ui("_txtCallout01"), Localization.text("TXT_RECORD_CHOOSE_YEAR"))
	InventoryItemUI._setText(ui("_txtCallout02"), Localization.text("TXT_RECORD_OPEN_ALBUM"))
	var lt: Control = ui("_layoutTitle")
	_titleOriginalHeight = lt.offset_bottom - lt.offset_top
	_titleTopY = lt.offset_top
	var sv := lt as ScrollContainer
	if sv:
		sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll = ScrollList.new()
	_scroll.separation = 0
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lt.add_child(_scroll)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bindTap(ui("_btnPrevYear"), _onBtnPrevYearClicked, true)
	_bindTap(ui("_btnNextYear"), _onBtnNextYearClicked, true)
	var open: Control = ui("_btnOpen")
	open.mouse_filter = Control.MOUSE_FILTER_STOP
	open.gui_input.connect(_onBtnOpenInput)
	ShaderUtils.lightSweep(open)
	_initState()
	if not UserData.getBoolFromKey("TUTORIAL_ALBUM_RECORD", false):
		_initHints.call_deferred()
	_initData()


## hint1 at the prev year button (45), hint2 at the open button (315), in the cover (positions are real in the tree)
func _initHints() -> void:
	if not is_inside_tree():
		await ready
	if UserData.getBoolFromKey("TUTORIAL_ALBUM_RECORD", false) or not _nodeHints.is_empty():
		return
	var cover: Control = ui("_layoutCover")
	var prev: Control = ui("_btnPrevYear")
	var open: Control = ui("_btnOpen")
	var p1 := cover.get_global_transform().affine_inverse() * (prev.get_global_transform() * UIUtils.pivotOf(prev))
	var p2 := cover.get_global_transform().affine_inverse() * (open.get_global_transform() * UIUtils.pivotOf(open))
	_nodeHints = [UIUtils.addHintHand(cover, p1, 45), UIUtils.addHintHand(cover, p2, 315)]


## a converted image used as a button: pressed scale (addPressActionButton), callback on release
func _bindTap(n: Control, cb: Callable, pressAction: bool = false) -> void:
	n.mouse_filter = Control.MOUSE_FILTER_STOP
	n.gui_input.connect(func(e: InputEvent):
		if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT or n.has_meta(&"_disabled"):
			return
		if pressAction:
			n.scale = Vector2.ONE * (0.9 if e.pressed else 1.0)
		if not e.pressed:
			cb.call())


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnBack"):
		_onChangeToLayoutYear()


func _initState() -> void:
	ui("_layoutCover").visible = true
	ui("_layoutCover").modulate.a = 1
	ui("_layoutBook").visible = false
	ui("_btnOpenPressed").visible = false
	ui("_btnOpen").modulate.a = 1
	ui("_nodeTitleDescription").visible = false
	ui("_layoutTutorial").visible = not UserData.getBoolFromKey("TUTORIAL_ALBUM_RECORD", false)


func _initData() -> void:
	_yearlyRecords = PersonalRecordData.getInstance()
	_listIcon = []
	var years := _yearlyRecords.getYearlyRecords().keys()
	var currentYear := _yearlyRecords.getCurrentYear()
	if currentYear in years:
		_selectedYear = currentYear
		_loadYear(ui("_imgYear"), currentYear)
		_loadYear(ui("_imgYearTemp"), currentYear)
	updateBtnSelectYearState()


static func _loadYear(img: Control, year: int) -> void:
	UIUtils.loadTexture(img, "txt_album_%d.png" % year)


func updateBtnSelectYearState() -> void:
	var years := _yearlyRecords.getYearlyRecords().keys()
	var index := years.find(_selectedYear)
	if index < 0:
		return
	if years.size() <= 1:
		setBtnPrevYearEnabled(false)
		setBtnNextYearEnabled(false)
		return
	setBtnPrevYearEnabled(index != 0)
	setBtnNextYearEnabled(index != years.size() - 1)


func setBtnPrevYearEnabled(enable: bool) -> void:
	_setBtnEnabled(ui("_btnPrevYear"), enable)


func setBtnNextYearEnabled(enable: bool) -> void:
	_setBtnEnabled(ui("_btnNextYear"), enable)


static func _setBtnEnabled(btn: Control, enable: bool) -> void:
	if enable:
		btn.remove_meta(&"_disabled")
	else:
		btn.set_meta(&"_disabled", true)
	btn.self_modulate = Color.WHITE if enable else GREY


func _onHideDone() -> void:
	super()
	_initState()


## open button: pressed image while held, opens the book on release
func _onBtnOpenInput(e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or e.button_index != MOUSE_BUTTON_LEFT:
		return
	var open: Control = ui("_btnOpen")
	open.modulate.a = 0.0 if e.pressed else 1.0
	ui("_btnOpenPressed").visible = e.pressed
	if not e.pressed:
		_onChangeToLayoutTitle()


func _onChangeToLayoutTitle() -> void:
	UserData.setBoolFromKey("TUTORIAL_ALBUM_RECORD", true)
	ui("_layoutTutorial").visible = false
	for h in _nodeHints:
		if is_instance_valid(h):
			h.queue_free()
	_nodeHints = []
	_showAllTitle()
	var cover: Control = ui("_layoutCover")
	var t := cover.create_tween()
	t.tween_property(cover, "modulate:a", 0.0, 0.1)
	t.tween_callback(func(): cover.visible = false)
	var book: Control = ui("_layoutBook")
	book.visible = true
	book.modulate.a = 0
	book.create_tween().tween_property(book, "modulate:a", 1.0, 0.1)
	_syncSummary()


## the year's medals, best first, in rows of 3; the list grows with them (250 .. layout height)
func _showAllTitle() -> void:
	var data: Array = _yearlyRecords.getAllRecordOfYear(_selectedYear).duplicate()
	data.sort_custom(func(a, b): return a.getLevel() > b.getLevel())
	var s := 0.75
	var iconSize := Vector2.ZERO
	for info in data:
		var icon := PersonalRecordIcon.create()
		icon.setInfo(info.getID(), info.getLevel(), _selectedYear, info.getCurrentAccumulate())
		icon.showTitle()
		_content.add_child(icon)
		_listIcon.append(icon)
		icon.setScaleFactor(s)
		icon.fitTitleWithMedalWidth(true)
		iconSize = icon.getContentSize() * s
		icon.setTouchedFunction(showTitleDescription.bind(info, icon))
	var lt: Control = ui("_layoutTitle")
	var w := lt.offset_right - lt.offset_left
	var nRow := ceili(data.size() / 3.0)
	var innerHeight := iconSize.y * nRow + (nRow - 1) * 40 + 20 + 40 + 40
	var h := _titleOriginalHeight if innerHeight > _titleOriginalHeight else maxf(innerHeight, 250)
	lt.offset_top = _titleTopY
	lt.offset_bottom = _titleTopY + h
	innerHeight = maxf(innerHeight, h)
	_content.custom_minimum_size = Vector2(w, innerHeight)
	_content.size = _content.custom_minimum_size
	# Cocos centre (w / 2, innerHeight / 2 - (top - bottom margins = 0)), y up -> the grid centred in the content
	PersonalRecordUtils.layoutGrid(_listIcon, Vector2(w * 0.5, innerHeight * 0.5), iconSize.x + 20, iconSize.y + 40, 3)
	_scroll.size = Vector2(w, h)
	if _content.get_parent() == null:
		_scroll.add_item(_content)
	_scroll.scroll_to_top()


func _syncSummary() -> void:
	var data := PersonalRecordData.getInstance()
	var sw: float = (ui("_imgSummary") as Control).size.x
	var total: Label = ui("_txtTotalExp")
	total.text = (Localization.text("txt_total") + ": " + data.getAttributesTextForYear(_selectedYear)).to_upper()
	var year: Label = ui("_txtSummaryYear")
	year.text = Localization.text("TXT_RECORD_SUMMARY_YEAR").replace("{year}", str(_selectedYear))
	var summary: Label = ui("_txtSummary")
	summary.text = data.getTitlesDescriptionForYear(_selectedYear)
	for pair in [[year, 30], [total, 40], [summary, 23]]:
		Utility._settings(pair[0]).font_size = pair[1]
		pair[0].remove_meta(&"_defaultFontSize")
		InventoryItemUI._singleLine(pair[0], sw * 0.95)
		TextUtils.fitTextWidth(pair[0], sw * 0.95)


func _onChangeToLayoutYear() -> void:
	clearAllIcon()
	var book: Control = ui("_layoutBook")
	var t := book.create_tween()
	t.tween_property(book, "modulate:a", 0.0, 0.1)
	t.tween_callback(func(): book.visible = false)
	var cover: Control = ui("_layoutCover")
	cover.visible = true
	cover.modulate.a = 0
	cover.create_tween().tween_property(cover, "modulate:a", 1.0, 0.1)


func clearAllIcon() -> void:
	for icon in _listIcon:
		icon.queue_free()
	_listIcon = []
	_currentInfoTitle = null
	_currentInfoTitleWidget = null
	ui("_nodeTitleDescription").visible = false


func _onBtnPrevYearClicked() -> void:
	var years := _yearlyRecords.getYearlyRecords().keys()
	var index := years.find(_selectedYear)
	var cur := _selectedYear
	var prev := _selectedYear
	if index == 0:
		prev = years[years.size() - 1]
	elif index - 1 >= 0:
		prev = years[index - 1]
	if cur != prev:
		_flipYear(prev, cur, -1)


func _onBtnNextYearClicked() -> void:
	var years := _yearlyRecords.getYearlyRecords().keys()
	var index := years.find(_selectedYear)
	var cur := _selectedYear
	var nxt := _selectedYear
	if index == years.size() - 1:
		nxt = years[0]
	elif index + 1 < years.size():
		nxt = years[index + 1]
	if cur != nxt:
		_flipYear(nxt, cur, 1)


## the new year slides in from the left (dir -1) or right (dir 1), the old one slides out the other way
func _flipYear(newYear: int, oldYear: int, dir: int) -> void:
	_selectedYear = newYear
	setBtnPrevYearEnabled(false)
	setBtnNextYearEnabled(false)
	var img: Control = ui("_imgYear")
	var tmp: Control = ui("_imgYearTemp")
	_loadYear(img, newYear)
	_loadYear(tmp, oldYear)
	var w: float = (ui("_layoutYear") as Control).size.x
	var y: float = img.position.y
	for t in _yearTweens:
		if t:
			t.kill()
	img.position = Vector2(w * (0.5 + dir) - img.size.x * 0.5, y)
	tmp.position = Vector2(w * 0.5 - tmp.size.x * 0.5, y)
	var t1 := img.create_tween()
	t1.tween_property(img, "position:x", img.position.x - dir * w, 0.3)
	t1.tween_callback(updateBtnSelectYearState)
	var t2 := tmp.create_tween()
	t2.tween_property(tmp, "position:x", tmp.position.x - dir * w, 0.3)
	_yearTweens = [t1, t2]


## a medal's goal in the callout above it: fade in, 3 s, fade out
func showTitleDescription(title, icon: PersonalRecordIcon) -> void:
	if _currentInfoTitle and _currentInfoTitle.getID() == title.getID():
		return
	_currentInfoTitle = title
	_currentInfoTitleWidget = icon
	var node: Control = ui("_nodeTitleDescription")
	node.visible = true
	node.modulate.a = 0
	if _descTween:
		_descTween.kill()
	_descTween = node.create_tween()
	_descTween.tween_property(node, "modulate:a", 1.0, 0.3)
	_descTween.tween_interval(3)
	_descTween.tween_property(node, "modulate:a", 0.0, 0.3)
	_descTween.tween_callback(func():
		node.visible = false
		_currentInfoTitle = null
		_currentInfoTitleWidget = null)
	var txt: Label = ui("_txtTitleDescription")
	txt.text = title.getAlbumDescriptionText()
	txt.clip_text = false
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var callout: Control = ui("_imgCalloutTitleDescription")
	TextUtils.adjustFontSizeWithArea(txt, callout.size - Vector2(10, 10))
	_scheduleTipPosition()


## the callout follows its medal (80 above it) and hides once the medal leaves the list
func _process(_dt: float) -> void:
	_scheduleTipPosition()


func _scheduleTipPosition() -> void:
	var node: Control = ui("_nodeTitleDescription")
	if _currentInfoTitle == null or not node.visible or not is_instance_valid(_currentInfoTitleWidget):
		return
	var book: Control = ui("_layoutBook")
	var g := _currentInfoTitleWidget.get_global_transform_with_canvas().origin - Vector2(0, 80)
	var p := book.get_global_transform_with_canvas().affine_inverse() * g
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	node.position = p
	var lt: Control = ui("_layoutTitle")
	if not lt.get_global_rect().has_point(g):
		if _descTween:
			_descTween.kill()
		_descTween = node.create_tween()
		_descTween.tween_property(node, "modulate:a", 0.0, 0.1)
		_descTween.tween_callback(func(): node.visible = false)
		_currentInfoTitle = null
		_currentInfoTitleWidget = null

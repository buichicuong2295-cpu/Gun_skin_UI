## EventNewsBanner — ported from src/game/mail/view/EventNewsBanner.js (layout Ccs.EventNewsBanner, 496×187)
## The "Sự kiện Hot" row of the inbox (MailPopup, after the mails, before the hot news): the icons of the running
## events (EventPopupBanner.getListEventAvailable, never truncated) with their countdowns, shown while
## EventActiveListNetworkHandler.isHotEventBannerVisible(). An icon tap opens its event (its own button) and closes the
## mail box; "explore" or any other tap on the banner opens the full EventPopupBanner list (closes the mail box too).
## Grid: up to 4 icons a row, each row centred as a group; one row centres on _imgFrame, more rows fill bottom-up
## (the topmost holds the remainder) and spill over the frame's top edge.
class_name EventNewsBanner
extends BaseNode

## cell size for MailPopup's list (the width of the MailSlot / HotNewsSlot rows)
const SIZE := Vector2(496, 187)
const GRID_COLUMNS := 4
const GRID_ICON_SCALE := 0.6
const ROW_HEIGHT := 55.0
const BOTTOM_ROW_INSET := 30.0
const TAP_THRESHOLD := 12.0

var _gridItems: Array = []  # EventItem
var _imgBanner: Control
var _imgFrame: Control
var _gridIcons: Control
var _btnExplore: BaseButton
var _bannerPressPos := Vector2.INF
var _gridPressed := false


func _init() -> void:
	super()
	syncAllChild(Ccs.EventNewsBanner)
	_imgBanner = ui("_imgBanner")
	_imgFrame = ui("_imgFrame")
	_gridIcons = ui("_gridIcons")
	_btnExplore = ui("_btnExplore")
	_normalizeLayout()
	_initEvents()


## the root has no size of its own (CSD root 0×0): the cell size, the banner filling it
func _normalizeLayout() -> void:
	size = SIZE
	custom_minimum_size = SIZE
	_rootNode.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_rootNode.position = Vector2.ZERO
	_rootNode.size = SIZE
	_imgBanner.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_imgBanner.position = Vector2.ZERO
	_imgBanner.size = SIZE


func _initEvents() -> void:
	# empty grid cells don't swallow: the tap falls through to _imgBanner (the full list); icons keep their buttons
	_gridIcons.mouse_filter = Control.MOUSE_FILTER_PASS
	# not swallowed (PASS) so the mail list still drags over the banner; a drag is not a tap
	_imgBanner.mouse_filter = Control.MOUSE_FILTER_PASS
	_imgBanner.gui_input.connect(_onBannerInput)
	_btnExplore.pressed.connect(_openEventPopup)
	var txtExplore := ui("_txtExplore") as Label
	if txtExplore:
		txtExplore.text = Localization.text("txt_explore")


func _onBannerInput(ev: InputEvent) -> void:
	var e := ev as InputEventMouseButton
	if e == null or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		_bannerPressPos = e.global_position
	elif _bannerPressPos != Vector2.INF:
		var moved: float = (e.global_position - _bannerPressPos).length()
		_bannerPressPos = Vector2.INF
		if moved <= TAP_THRESHOLD:
			_openEventPopup()


func _openEventPopup() -> void:
	_closeMailPopup()
	EventPopupBanner.showPopup(Callable(), OfferManager.FROM_FLOW.MAILBOX)


## _addTapCloseListener: a tap on the icon grid (claimed by the icon itself) also closes the mail box. A global,
## non-consuming look at the touch (the fixed-priority, non-swallowing listener of the JS)
func _input(ev: InputEvent) -> void:
	var e := ev as InputEventMouseButton
	if e == null or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		_gridPressed = is_visible_in_tree() and _gridIcons.get_global_rect().has_point(e.global_position) \
			and _isInsideList(e.global_position)
	elif _gridPressed:
		_gridPressed = false
		_closeMailPopup.call_deferred()


## the row may be scrolled out of the list's visible area: only a tap the list shows counts
func _isInsideList(globalPos: Vector2) -> bool:
	var p := get_parent()
	while p:
		if p is ScrollList:
			return (p as Control).get_global_rect().has_point(globalPos)
		p = p.get_parent()
	return true


func _closeMailPopup() -> void:
	var mailPopup = MailModule.getInstance().getMailPopup()
	if mailPopup and is_instance_valid(mailPopup):
		mailPopup.hide_popup()


## rebuild the icon grid from the events running now
func refresh() -> void:
	for c in _gridIcons.get_children():
		_gridIcons.remove_child(c)
		c.queue_free()
	_gridItems = []
	var now := TimeUtil.now()
	for event in EventPopupBanner.getListEventAvailable():
		var item := EventItem.create(int(event["id"]))
		if item == null:
			continue
		item.scale = Vector2.ONE * GRID_ICON_SCALE
		var time := float(event.get("time", 0))
		if item.has_method("setEXP"):
			item.call("setEXP", time + now)
		item.setTime(time)
		item.setRedDotVisible(bool(event.get("reddot", false)))
		if item.has_method("syncData"):
			item.call("syncData")
		if item.has_method("updateTimeLeft"):
			item.call("updateTimeLeft")
		_gridIcons.add_child(item)
		_gridItems.append(item)
	_layoutGridIcons()


func getGridItems() -> Array:
	return _gridItems


func _layoutGridIcons() -> void:
	var total := _gridItems.size()
	if total == 0:
		return
	var cols := GRID_COLUMNS
	var rows: int = maxi(1, ceili(float(total) / cols))
	var bottomRowY: float = _getFrameCenterYInGridSpace() if rows <= 1 \
		else _getFrameBottomYInGridSpace() + BOTTOM_ROW_INSET
	# bottom-up: every row full but the topmost (the remainder), each centred as its own group
	var topRowCount := total - (rows - 1) * cols
	var start := 0
	for row in rows:
		var count := topRowCount if row == rows - 1 else cols
		_layoutRow(_gridItems.slice(start, start + count), bottomRowY + row * ROW_HEIGHT)
		start += count


## the row's centres (Cocos y up in _gridIcons) -> the items' top-left (Godot)
func _layoutRow(items: Array, y: float) -> void:
	var gridSize := _gridSize()
	var cellW := gridSize.x / GRID_COLUMNS
	var startX := (gridSize.x - items.size() * cellW) * 0.5 + cellW * 0.5
	for index in items.size():
		var item: Control = items[index]
		item.position = Vector2(startX + index * cellW, gridSize.y - y) - item.pivot_offset


## _gridIcons' size from its anchors in _imgFrame (percent 1 × 1.2; resolved before the layout enters the tree)
func _gridSize() -> Vector2:
	var frame := _imgFrame.size
	return Vector2((_gridIcons.anchor_right - _gridIcons.anchor_left) * frame.x + _gridIcons.offset_right - _gridIcons.offset_left,
		(_gridIcons.anchor_bottom - _gridIcons.anchor_top) * frame.y + _gridIcons.offset_bottom - _gridIcons.offset_top)


## the bottom of _gridIcons in _imgFrame, Cocos y up
func _getGridBottomYInFrameSpace() -> float:
	var frameH := _imgFrame.size.y
	return frameH - (_gridIcons.anchor_bottom * frameH + _gridIcons.offset_bottom)


func _getFrameBottomYInGridSpace() -> float:
	return -_getGridBottomYInFrameSpace()


func _getFrameCenterYInGridSpace() -> float:
	return _imgFrame.size.y * 0.5 - _getGridBottomYInFrameSpace()


## anything to show now (events running)
static func hasContent() -> bool:
	return EventPopupBanner.getListEventAvailable().size() > 0

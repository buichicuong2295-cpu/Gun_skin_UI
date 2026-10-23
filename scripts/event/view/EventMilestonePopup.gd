## EventMilestonePopup — ported from src/game/event/view/milestonePopup/EventMilestonePopupBehavior.js
## Grand prize milestones as a vertical track (first at the bottom), the current accumulate badge on the progress bar,
## the final milestone in its own widget at the top. Fades in / out (0.5 s); tapping a gift shows its hint.
## The ccui.ScrollView becomes a ScrollList holding the original inner container (_scrollView_Content).
## Subclasses: _getCCSFile, _initEventMilestoneData, _initMilestoneSize, _createMilestoneWidget, _adoptFinalWidget.
class_name EventMilestonePopup
extends PopupBehavior

var _data: EventGrandPrizeData = null
var _milestoneSize := Vector2(400, 180)
var _progressHMin := 100.0
var _milestones: Array = []  # EventMilestoneWidget[]
var _finalMilestone: EventMilestoneWidget = null
var _hintDelegate: ItemHintDelegate = null
var _scrollList: ScrollList = null
var _content: Control = null
var _innerHeight := 0.0

var _scrollView: Control
var _imgProgressBgr: Control
var _imgProgress: Control
var _panelBottom: Control
var _imgCurrentToken: Control
var _txtCurrentToken: Label


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(_getCCSFile())
	_btnClose = ui("_btnClose")
	_initPopup()
	_hintDelegate = ItemHintDelegate.new(self)
	_scrollView = ui("_scrollView")
	# looked up under the list content: the final widget may reuse these names (Event31: _imgProgressBgr)
	var content: Control = ui("_scrollView_Content")
	_imgProgressBgr = content.get_node("_imgProgressBgr")
	_imgProgress = _imgProgressBgr.get_node("_imgProgress")
	_panelBottom = content.get_node("_panelBottom")
	_imgCurrentToken = content.get_node("_imgCurrentToken")
	_txtCurrentToken = _imgCurrentToken.get_node("_txtCurrentToken")
	_finalMilestone = _adoptFinalWidget(ui("_finalMilestone"))
	var imgPopup: Control = _nodes.get("_imgPopup")  # Event30: enableTouched(_imgPopup); Event22 has no _imgPopup
	if imgPopup:
		imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	_initData()
	_initState()


func _getCCSFile() -> String:
	return ""


func _adoptFinalWidget(_placeholder: Control) -> EventMilestoneWidget:
	return null


func _createMilestoneWidget() -> EventMilestoneWidget:
	return null


func _initEventMilestoneData() -> void:
	pass


func _initMilestoneSize() -> void:
	_milestoneSize = Vector2(400, 180)


func _initData() -> void:
	_milestones = []
	_data = null
	_initEventMilestoneData()
	_initMilestoneSize()
	_progressHMin = _panelBottom.size.y * 0.57


func _initState() -> void:
	EventUiUtils.setLocalZOrder(_imgCurrentToken, 1)
	# ScrollView -> ScrollList with the inner container as its only item
	if _scrollView is ScrollContainer:
		(_scrollView as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		(_scrollView as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content = ui("_scrollView_Content")
	_scrollView.remove_child(_content)
	_content.owner = null
	_scrollList = ScrollList.new()
	_scrollList.max_overscroll = 60
	_scrollList.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scrollList.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scrollView.add_child(_scrollList)


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnClose:
		_onBtnCloseClicked()


func syncData() -> void:
	_syncData()


func _syncData() -> void:
	if not _data:
		return
	_syncMilestones(_data.getNormalMilestones())
	_syncFinalMilestone(_data.getFinalMilestone())
	_syncProgress(_data.getCurrentAccumulate())


func _syncMilestones(milestones: Array) -> void:
	for m in _milestones:
		if is_instance_valid(m):
			m.queue_free()
	_milestones = []
	var currentAccumulate := _data.getCurrentAccumulate()
	for index in milestones.size():
		var milestone: EventMilestoneData = milestones[index]
		var widget := _createMilestoneWidget()
		widget.setInfo(milestone)
		widget.setIsUnlocked(currentAccumulate >= milestone.getAccumulate())
		widget.setIndex(index)
		_milestones.append(widget)
		_content.add_child(widget)
	# inner size
	var marginTopBottom := _panelBottom.size.y
	var innerWidth := _content.custom_minimum_size.x
	_innerHeight = _milestoneSize.y * _milestones.size() + (marginTopBottom - _milestoneSize.y * 0.5)
	_innerHeight = max(_innerHeight, _scrollView.size.y)
	_content.custom_minimum_size = Vector2(innerWidth, _innerHeight)
	_content.size = _content.custom_minimum_size
	_scrollList._relayout.call_deferred()  # re-measure the item
	# progress bar: its bottom stays at the bottom of the inner container
	UIUtils.setCocosHeight(_imgProgressBgr, _innerHeight + 500)
	# layout milestones (Cocos y from the inner container's bottom)
	var x := EventUiUtils.getPos(_imgProgressBgr).x
	var dy := _milestoneSize.y
	var by := _panelBottom.size.y
	for index in _milestones.size():
		EventUiUtils.setPos(_milestones[index], Vector2(x, by + dy * index))
	_scrollList.scroll_to_bottom.call_deferred()  # jumpToBottom


func _syncFinalMilestone(info: EventMilestoneData) -> void:
	if not info or not _finalMilestone:
		return
	_finalMilestone.setInfo(info)
	_finalMilestone.setIsUnlocked(_data.getCurrentAccumulate() >= info.getAccumulate())


func _syncProgress(token: float) -> void:
	_txtCurrentToken.text = MeowUtils.formatNumber(token, 7, true)
	var prevMilestoneInfo := _data.getPrevMilestone(token)
	var nextMilestoneInfo := _data.getNextMilestoneFromToken(token)
	var prevW := getMilestoneWidgetById(prevMilestoneInfo.getID()) if prevMilestoneInfo else null
	var nextW := getMilestoneWidgetById(nextMilestoneInfo.getID()) if nextMilestoneInfo else null
	var height := 0.0
	var percent := 0.0
	var y := 0.0
	var progressBase := EventUiUtils.getPos(_imgProgressBgr).y  # _imgProgressBgr.y (anchor at its bottom)
	if not nextW and prevW:  # case max event
		y = _imgProgressBgr.size.y
		var finalMilestone := _data.getFinalMilestone()
		percent = (token - prevMilestoneInfo.getAccumulate()) / (finalMilestone.getAccumulate() - prevMilestoneInfo.getAccumulate())
		if percent >= 0.1:
			_imgCurrentToken.visible = false
			_finalMilestone.showProgress(token, percent)
		else:
			y = EventUiUtils.getPos(prevW).y + percent * _milestoneSize.y * 0.33
			_imgCurrentToken.visible = true
	elif nextW and not prevMilestoneInfo:  # case lv 0
		height = nextW.getMilestoneY() - progressBase
		percent = token / nextMilestoneInfo.getAccumulate()
		y = height * percent
	elif nextW and prevW:
		height = nextW.getMilestoneY() - EventUiUtils.getPos(prevW).y
		percent = (token - prevMilestoneInfo.getAccumulate()) / (nextMilestoneInfo.getAccumulate() - prevMilestoneInfo.getAccumulate())
		y = EventUiUtils.getPos(prevW).y + height * percent
	var h: float = max(y, _progressHMin)
	UIUtils.setCocosHeight(_imgProgress, h)
	# _imgCurrentToken.y = _imgProgress.height + _imgProgress.y (_imgProgress.y is in _imgProgressBgr space: 0)
	EventUiUtils.setY(_imgCurrentToken, h + progressBase)


func getMilestoneWidgetById(milestoneId: int) -> EventMilestoneWidget:
	for m in _milestones:
		if is_instance_valid(m) and m.getMilestoneId() == milestoneId:
			return m
	return null


func scrollToCurrentMilestone(time: float = 0.3) -> void:
	if not _data:
		return
	var prev := _data.getPrevMilestone(_data.getCurrentAccumulate())
	scrollToMilestone(prev.getID() if prev else -1, time)


## 0..1 from the top, the milestone in the middle of the view
func getMilestonePercent(milestoneId: int) -> float:
	var milestone := getMilestoneWidgetById(milestoneId)
	if milestone:
		var contentHeight := _innerHeight
		var viewHeight := _scrollView.size.y
		if contentHeight <= viewHeight:
			return 1.0
		var p := 1 - EventUiUtils.getPos(milestone).y / (contentHeight - viewHeight)
		var middleOffset := (viewHeight / 2) / (contentHeight - viewHeight)
		return clampf(p + middleOffset, 0, 1)
	return -100


func scrollToMilestone(milestoneId: int, time: float = 0.3) -> void:
	var percent := getMilestonePercent(milestoneId)
	if percent < 0:
		_scrollList.scroll_to_bottom()
		return
	_scrollList.scroll_to(percent * (_innerHeight - _scrollView.size.y), time)


func playShowAnimation(callback: Callable) -> void:
	modulate.a = 0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.5)
	t.tween_callback(callback)


func playHideAnimation(callback: Callable) -> void:
	modulate.a = 1
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.5)
	t.tween_callback(callback)


## onEnter
func _ready() -> void:
	super()
	_fitScrollHeight()
	# the inner container goes into the list first: its anchored children are only laid out in the tree
	_scrollList.add_item(_content)
	await get_tree().process_frame
	_syncData()
	var t := create_tween()  # scheduleOnce(scrollToCurrentMilestone, 0.3)
	t.tween_interval(0.3)
	t.tween_callback(scrollToCurrentMilestone)


## height = _imgBgrTop.y - _scrollView.y: the hidden _imgBgrTop marks the top of the list. Done in the tree (the
## stretched layout is only resolved there); the vertically stretched list gets fixed anchors first.
func _fitScrollHeight() -> void:
	var top := EventUiUtils.getPos(ui("_imgBgrTop"))
	var sv := EventUiUtils.getPos(_scrollView)
	var height := top.y - sv.y
	if height <= 0:
		return
	var r := Rect2(_scrollView.position, _scrollView.size)
	_scrollView.anchor_top = _scrollView.anchor_bottom
	_scrollView.position = r.position
	_scrollView.size = r.size
	# _imgBgrTop is placed in the full screen layer, the list in the 1000 px popup: on a screen taller than the
	# layout's the list reaches up over the final milestone (Event30 at 1136: 119 px over it). Its top stays under it.
	var finalBottom := _finalBottom()
	if finalBottom > 0:
		var listTop := _scrollView.get_global_rect().end.y - height * _scrollView.get_global_transform().get_scale().y
		if listTop < finalBottom:
			height -= (finalBottom - listTop) / _scrollView.get_global_transform().get_scale().y
	UIUtils.setCocosHeight(_scrollView, height)


## the bottom (global) of the final milestone's art: its visible textures / panels
func _finalBottom() -> float:
	if not is_instance_valid(_finalMilestone):
		return 0.0
	var bottom := 0.0
	var arts := _finalMilestone.find_children("*", "TextureRect", true, false)
	arts += _finalMilestone.find_children("*", "NinePatchRect", true, false)
	for c in arts:
		var ctl := c as Control
		if ctl.is_visible_in_tree() and ctl.size.y > 0:
			bottom = maxf(bottom, ctl.get_global_rect().end.y)
	return bottom


func showItemHintAtNode(itemId: int, node: CanvasItem, offsetY: float = 50) -> void:
	_hintDelegate.showItemHintAtNode(itemId, -1, node, offsetY)

## MapSagaPopup — ported from src/game/map-saga/view/MapSagaPopup.js (layout Ccs.MapSagaPopup)
## Map saga overview: the map picture (scrolls, starts at the bottom) with one MapSagaButton per map on the
## designer's _posMap* markers. First visit plays the paper-unroll animation.
## The ccui.ScrollView becomes a ScrollList holding _imgBgr (cc2gd rule 9).
class_name MapSagaPopup
extends PopupBehavior

const RT := RoomConstants.ROOM_TYPE

var _btnMapNormal: MapSagaButton
var _btnMapVipGold: MapSagaButton
var _btnMapVipPlatinum: MapSagaButton
var _btnMapAquarium: MapSagaButton
var _btnMapDragon: MapSagaButton
var _hasAnim := false
var _scroll: ScrollList = null
var _paperY := 0.0  # _imgPaper2.y (Cocos) during the visit animation


static func create() -> MapSagaPopup:
	return MapSagaPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MapSagaPopup)
	_initPopup()
	_initState()
	_checkAndSetStateNotVisited()


## onEnter
func _ready() -> void:
	super()
	var bgr: Control = ui("_imgBgr")
	if bgr.has_meta(&"_pending_item"):
		bgr.remove_meta(&"_pending_item")
		_scroll.add_item(bgr)
	_scroll.scroll_to_bottom.call_deferred()  # jumpToBottom
	_syncData()
	EventBus.addListenerToNode(self, MapSagaConstants.EVENT_NAME.UNLOCK_CONDITION, onUnlockCondition)
	MapSagaModule.getInstance().setPopup(self)
	PegasusBroadcast.broadcast()


## onExit
func _exit_tree() -> void:
	MapSagaModule.getInstance().saveLockMapIds()
	if MapSagaModule.getInstance().getPopup() == self:
		MapSagaModule.getInstance().setPopup(null)


func _initState() -> void:
	(ui("_pnlPaper") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	# ScrollView -> ScrollList with the map picture as its only item (no bounce: setBounceEnabled(false))
	var sv: Control = ui("_scrollView")
	var bgr: Control = ui("_imgBgr")
	if sv is ScrollContainer:
		(sv as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		(sv as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var content := bgr.get_parent()
	var bsize := bgr.size
	content.remove_child(bgr)
	bgr.owner = null  # moved out of the instanced layout
	content.queue_free()
	_scroll = ScrollList.new()
	_scroll.item_align = ScrollList.ItemAlign.CENTER
	_scroll.max_overscroll = 0
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(_scroll)
	bgr.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bgr.size = bsize
	bgr.custom_minimum_size = bsize
	bgr.set_meta(&"_pending_item", true)  # ScrollList.add_item needs the list in the tree (_ready)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnHelp"):
		_onBtnHelpClicked()


func _onBtnHelpClicked() -> void:
	MapSagaModule.getInstance().showPopupMapInfo(RT.NORMAL)


func _syncData() -> void:
	var bgr: Control = ui("_imgBgr")
	_btnMapNormal = _addMap(RT.NORMAL, "_posMapNormal", bgr)
	_btnMapVipGold = _addMap(RT.VIP_GOLD, "_posMapVipGold", bgr)
	_btnMapVipPlatinum = _addMap(RT.VIP_PLATINUM, "_posMapPlatinum", bgr)
	_btnMapAquarium = _addMap(RT.AQUARIUM, "_posMapAquarium", bgr)
	_btnMapDragon = _addMap(RT.DRAGON_PALACE, "_posMapDragon", bgr)


func _addMap(mapId: int, marker: String, bgr: Control) -> MapSagaButton:
	var b := MapSagaButton.create(mapId)
	b.scale = Vector2(0.9, 0.9)
	bgr.add_child(b)
	b.position = (ui(marker) as Control).position
	return b


func _onShowDone() -> void:
	super()
	_checkAndPlayAnimVisit()


func _checkAndSetStateNotVisited() -> void:
	_hasAnim = MapSagaModule.getInstance().hasAnimVisit()
	if _hasAnim:
		_paperY = 56
		UIUtils.setCocosY(ui("_imgPaper2"), _paperY)
		_setPaperHeight(0)
		(ui("_btnClose") as Control).scale = Vector2.ZERO
		(ui("_imgFrameTitle") as Control).scale = Vector2.ZERO
		(ui("_pnlPaper") as Control).clip_contents = true


func _checkAndPlayAnimVisit() -> void:
	if not _hasAnim:
		return
	var pnl: Control = ui("_pnlPaper")
	pnl.clip_contents = true
	var t := create_tween()
	t.tween_method(func(y: float):
		_paperY = y
		UIUtils.setCocosY(ui("_imgPaper2"), y)
		_setPaperHeight(y), _paperY, _paperY + 900, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		var close: Control = ui("_btnClose")
		var ct := close.create_tween()
		ct.tween_interval(0.4)
		ct.tween_property(close, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var title: Control = ui("_imgFrameTitle")
		title.create_tween().tween_property(title, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_hasAnim = false
		pnl.clip_contents = false)


## _pnlPaper.height = h (anchored at its bottom edge, grows upward). Cocos does not re-layout the children on a
## size change, so they are pinned to the panel's bottom first (their Cocos y stays the same).
func _setPaperHeight(h: float) -> void:
	var pnl: Control = ui("_pnlPaper")
	if not pnl.has_meta(&"_pinned"):
		pnl.set_meta(&"_pinned", true)
		for c in pnl.get_children():
			if c is Control:
				# both vertical anchors at the bottom, same rect (set_anchor one side at a time kept a centred
				# top anchor and stretched _imgPaper to 1388 px: the map sat 450 px low after the unroll)
				var ctl := c as Control
				# from the anchors + offsets (this runs in _init, out of the tree: position is not laid out yet)
				var ph := pnl.size.y
				var top := ctl.anchor_top * ph + ctl.offset_top - ph
				var height := (ctl.anchor_bottom - ctl.anchor_top) * ph + ctl.offset_bottom - ctl.offset_top
				ctl.anchor_top = 1.0
				ctl.anchor_bottom = 1.0
				ctl.offset_top = top
				ctl.offset_bottom = top + height
	UIUtils.setCocosHeight(pnl, h)


func unlockMap(mapId: int) -> void:
	match mapId:
		RT.AQUARIUM: _btnMapAquarium.playAnimUnlock(true)
		RT.VIP_GOLD: _btnMapVipGold.playAnimUnlock(true)
		RT.DRAGON_PALACE: _btnMapDragon.playAnimUnlock(true)
		RT.VIP_PLATINUM: _btnMapVipPlatinum.playAnimUnlock(true)


func onUnlockCondition(response) -> void:
	if not is_instance_valid(self) or response == null:
		return
	var infoPopup = MapSagaModule.getInstance().getPopupMapInfo()
	var mapInfo := MapSagaModule.getInstance().getMapData(response.roomType)
	if not infoPopup and mapInfo.isUnlocked():
		unlockMap(response.roomType)

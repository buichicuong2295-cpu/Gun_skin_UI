## EventPopupBanner — ported from src/game/event/view/EventPopupBanner.js (+ EventBanner.js as the inner Banner).
## The events popup of the lobby: one banner per running event (EVENT_PRIORITY order), its time left (the countdown
## runs under a day), "play" opens the event and closes the popup (HIDE_POPUP_EVENT_BANNER, without the hide
## callback). 3 banners at most are shown (2.5 and a scroll beyond).
## Not ported: the banner of event 14 (not used: the plain banner), auto popup tracking (LogUtils),
## ResourceDownloader (the banners ship with the build).
class_name EventPopupBanner
extends PopupBehavior


const EID := EventConstant.EVENT_ID
const NODE_NAME := "POPUP_EVENT"  # CONSTANTS.NODE_NAME.POPUP_EVENT

var _trackingFromFlow = null
var _eventsBanner: Array = []  # Banner[]
var _imgPopup: Control
var _listView: Control
var _scrollList: ScrollList = null


## added to the running scene and shown; callback when it hides (not when a banner opens an event)
static func showPopup(callback: Callable = Callable(), fromFlow = null) -> EventPopupBanner:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(NODE_NAME):
		return null
	var popup := EventPopupBanner.new()
	popup.setTrackingFromFlow(fromFlow)
	popup.name = NODE_NAME
	popup.setHideCallback(callback)
	parent.add_child(popup)
	popup.show_popup()
	return popup


## the info ({id, time, reddot}) of each running event, EVENT_PRIORITY first
static func getListEventAvailable() -> Array:
	var events := []
	for id in EventConstant.EVENT_PRIORITY:
		var info = EventManager.getInstance().getEventInfo(id)
		if info:
			events.append(info)
	return events


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Res.EVENT_POPUP_BANNER)
	_imgPopup = ui("_imgPopup")
	_listView = ui("_listView")
	_btnClose = ui("_btnClose")
	_initPopup(200)
	_imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP
	Utility.reloadImageTexture(ui("_imgTitle"), "txt_event.png")


func _ready() -> void:
	super()
	_syncData()
	EventBus.addListenerToNode(self, CustomEvent.HIDE_POPUP_EVENT_BANNER, func(_d = null): _hideWithoutCallback())


func setTrackingFromFlow(fromFlow) -> void:
	_trackingFromFlow = fromFlow if fromFlow is String and fromFlow != "" else null


func getTrackingFromFlow():
	return _trackingFromFlow


func _hideWithoutCallback() -> void:
	setHideCallback(Callable())
	hide_popup()


func _resetBanners() -> void:
	if _scrollList:
		_scrollList.queue_free()
	_scrollList = ScrollList.new()
	_scrollList.item_align = ScrollList.ItemAlign.CENTER
	_scrollList.separation = 0
	_listView.add_child(_scrollList)
	_eventsBanner = []


## a padding slot, then a slot per banner (its size + the margin, the banner on its centre)
func _syncData() -> void:
	var events := getListEventAvailable()
	_resetBanners()
	_scrollList.add_item(createSlotMilestone(0, EventConstant.LIST_EVENT_BANNER_PADDING_TOP))
	var now := TimeUtil.now()
	for event in events:
		var banner := Banner.create(int(event["id"]), now + float(event.get("time", 0)), _trackingFromFlow)
		var sz := banner.getContentSize()
		var slot := createSlotMilestone(sz.x, sz.y)
		slot.add_child(banner)
		banner.position = sz * 0.5
		_scrollList.add_item(slot)
		_eventsBanner.append(banner)
	_updateSize(events.size())


func createSlotMilestone(w: float, h: float) -> Control:
	var slot := Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.custom_minimum_size = Vector2(w, h)
	slot.size = Vector2(w, h)
	return slot


## the list fits up to 3 banners (2.5 and a scroll beyond), the popup grows with it
func _updateSize(n: int) -> void:
	var fixHeight := false
	_scrollList.scroll_enabled = n > EventConstant.MAX_BANNER
	if n > EventConstant.MAX_BANNER:
		n = EventConstant.MAX_BANNER
		fixHeight = true
	var listHeight: float = n * EventConstant.EVENT_BANNER_HEIGHT
	var popupHeight: float = EventConstant.POPUP_HEIGHT + n * EventConstant.EVENT_BANNER_HEIGHT
	if fixHeight:
		listHeight -= 125
		popupHeight -= 100
	UIUtils.setCocosHeight(_listView, listHeight)
	UIUtils.setCocosHeight(_imgPopup, popupHeight)
	_scrollList.position = Vector2.ZERO
	_scrollList.size = Vector2(_listView.size.x, listHeight)


# ──────────────────────── EventBanner ────────────────────────

## one event: its banner image, ribbon, title (image or text), "play" and the time left
class Banner extends BaseNode:
	var _eventID := 0
	var _endTime := 0.0
	var _trackingFromFlow = null
	var _ticking := false
	var _tickAcc := 0.0
	var _btnPlay: BaseButton
	var _txtPlay: Label
	var _txtTime: Label
	var _imgTitle: Control
	var _txtTitle: Label
	var _imgBanner: Control
	var _imgRibbon: Control

	## eventID, endTime (s), fromFlow
	static func create(eventID: int, endTime: float, fromFlow = null) -> Banner:
		var b := Banner.new()
		b.syncAllChild(Res.EVENT_BANNER)
		b.size = Vector2.ZERO
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		LayoutUtils.freezeAnchors(b._rootNode)
		b._bind()
		b.setTrackingFromFlow(fromFlow)
		b.setEventID(eventID)
		b.setEndTime(endTime)
		b.adjust()
		return b

	func _bind() -> void:
		_btnPlay = ui("_btnPlay")
		_txtPlay = ui("_txtPlay")
		_txtTime = ui("_txtTime")
		_imgTitle = ui("_imgTitle")
		_txtTitle = ui("_txtTitle")
		_imgBanner = ui("_imgBanner")
		_imgRibbon = ui("_imgRibbon")
		_btnPlay.pressed.connect(_onBtnPlayClicked)
		GameUtils.initPressableWidget(_imgBanner, _onBtnPlayClicked, false)
		_imgBanner.pivot_offset = _imgBanner.size * 0.5
		_txtPlay.text = Localization.text("LOGIN_PLAY_NOW")
		TextUtils.fitTextWidth(_txtPlay, _btnPlay.size.x * 0.75)

	## the banner + the list margin
	func getContentSize() -> Vector2:
		return Vector2(_imgBanner.size.x, _imgBanner.size.y + EventConstant.LIST_EVENT_BANNER_MARGIN)

	func setTrackingFromFlow(fromFlow) -> void:
		_trackingFromFlow = fromFlow if fromFlow is String and fromFlow != "" else null

	func setEventID(id: int) -> void:
		_eventID = id
		_syncView()

	func _syncView() -> void:
		_setBanner()
		_setRibbon()
		_setImgTitle()
		_setTxtTitle()
		match _eventID:
			EID.EVENT_16:
				_syncEvent16()
			EID.EVENT_28, EID.EVENT_37:  # (Event37Banner extends Event28Banner)
				_imgTitle.visible = false
				_addRibbonTitle("TXT_EVENT28", 30, Color("#FFFF00"), null, Color("#8F0500"))
			EID.EVENT_30:
				_imgTitle.visible = false
				_addRibbonTitle("TXT_EVENT30", 28, Color("#fffcaf"), Color("#19701e"), null)
			EID.EVENT_31:
				UIUtils.setPositionByPercent(_imgRibbon, 0.5, 0.95)
				UIUtils.setPositionByPercent(_imgTitle, 0.5, 1.0)
				_imgTitle.scale = Vector2(0.65, 0.65)

	func _setBanner() -> void:
		var f := getBannerFile()
		if f != "":
			Utility.reloadImageTexture(_imgBanner, f)

	func _setRibbon() -> void:
		var f := getRibbonFile()
		if f != "":
			Utility.reloadImageTexture(_imgRibbon, f)
		_imgRibbon.visible = f != ""

	func _setImgTitle() -> void:
		if _eventID in [EID.EVENT_35, EID.EVENT_36]:  # no title image: _txtTitle shows the name
			_imgTitle.visible = false
			return
		var f := getEventFileName()
		if f != "":
			Utility.reloadImageTexture(_imgTitle, f)
		UIUtils.setPositionByPercent(_imgTitle, 0.5, 1.03)

	func _setTxtTitle() -> void:
		_txtTitle.text = getEventName().to_upper()

	func getBannerFile() -> String:
		match _eventID:
			EID.EVENT_01: return Res.event_01_banner
			EID.EVENT_15: return Res.event_15_banner
			EID.EVENT_16: return "event_16_banner.png"
			EID.EVENT_22: return Res.event_22_banner
			EID.EVENT_24, EID.EVENT_27, EID.PROPHECY: return Res.event_24_banner
			EID.EVENT_28, EID.EVENT_37: return Res.event_28_banner
			EID.EVENT_30: return Res.event_30_banner
			EID.EVENT_31: return Res.event_31_banner
			EID.EVENT_33: return Res.event_33_banner
			EID.EVENT_35: return Res.event_35_banner
			EID.EVENT_36: return Res.event_36_banner
		return ""

	func getEventFileName() -> String:
		match _eventID:
			EID.EVENT_01: return "event_01_title.png"
			EID.EVENT_15: return "event_15_title.png"
			EID.EVENT_16: return Event16Manager.getInstance().getConfig().getEventBannerTitle()
			EID.EVENT_22: return "event_22_title.png"
			EID.EVENT_24, EID.EVENT_28, EID.EVENT_37, EID.EVENT_30: return "event_24_title.png"
			EID.EVENT_27, EID.PROPHECY: return "event_06_title.png"
			EID.EVENT_31: return "e31_title.png"
			EID.EVENT_33: return "event_03_title.png"
		return ""

	func getRibbonFile() -> String:
		match _eventID:
			EID.EVENT_15, EID.EVENT_22, EID.EVENT_24, EID.EVENT_28, EID.EVENT_37, EID.EVENT_31, EID.EVENT_33, EID.EVENT_36:
				return "ribbon_blue.png"
			EID.EVENT_16: return Event16Manager.getInstance().getConfig().getEventBannerRibbon()
			EID.EVENT_27, EID.PROPHECY: return "ribbon_orange.png"
			EID.EVENT_30: return "ribbon_green_1.png"
		return "ribbon_red.png"

	func getEventName() -> String:
		match _eventID:
			EID.EVENT_27: return Localization.text(Event27Manager.getInstance().getEventNameKey())
			EID.EVENT_35: return Localization.text(Event35Data.getEventNameKey())
			EID.EVENT_36: return Localization.text("TXT_EVENT36")
		return ""

	## Event16Banner._syncView: the themes without ribbon move the banner / title
	func _syncEvent16() -> void:
		var T := Event16Constants.THEME
		match Event16Manager.getInstance().getTheme():
			T.FALL:
				_imgRibbon.visible = false
				_moveY(_imgBanner, 10)
				UIUtils.setCocosY(_imgTitle, _imgBanner.size.y * 0.825)
			T.LOVE:
				_imgRibbon.visible = false
				UIUtils.setCocosPosition(_imgTitle, Vector2(_imgBanner.size.x * 0.475, _imgBanner.size.y * 0.89))
			T.QIXI_FESTIVAL:
				_moveY(_imgBanner, 15)
				_imgRibbon.visible = false
				UIUtils.setCocosPosition(_imgTitle, Vector2(_imgBanner.size.x * 0.485, _imgBanner.size.y * 0.92))
			T.LAC_VIET, T.BLACK_FRIDAY:
				_moveY(_imgBanner, 15)
				_imgRibbon.visible = false
				UIUtils.setCocosPosition(_imgTitle, Vector2(_imgBanner.size.x * 0.485, _imgBanner.size.y * 0.89))

	## node.y += dy (Cocos, y up)
	static func _moveY(node: Control, dy: float) -> void:
		node.position.y -= dy

	## Utility.createUTLabel on the ribbon at (0.5, 0.66)
	func _addRibbonTitle(key: String, fontSize: int, color: Color, outline, shadow) -> void:
		var t := Utility.createText(Localization.text(key).to_upper(), fontSize)
		LabelStyle.setTextColor(t, color)
		if outline != null:
			LabelStyle.enableOutline(t, outline, 3)
		if shadow != null:
			LabelStyle.enableShadow(t, shadow, Vector2(0, -2))
		_imgRibbon.add_child(t)
		t.size = t.get_combined_minimum_size()
		t.pivot_offset = t.size * 0.5
		UIUtils.setPositionByPercent(t, 0.5, 0.66)
		_txtTitle = t

	## the theme banners of Event35 / Event27 / Prophecy
	func adjust() -> void:
		match _eventID:
			EID.EVENT_35:
				_txtTitle.visible = true
				LabelStyle.setTextColor(_txtTitle, Color.YELLOW)
				LabelStyle.enableOutline(_txtTitle, Color("#d21a33"), 2)
			EID.EVENT_36:
				_txtTitle.visible = true
				LabelStyle.setTextColor(_txtTitle, Color.YELLOW)
				LabelStyle.enableOutline(_txtTitle, Color("#145A94"), 2)
			EID.EVENT_27:
				_adjustEvent27()
			EID.PROPHECY:
				_adjustProphecy()

	func _adjustEvent27() -> void:
		var TH := ProtoEnum.event27.Theme_
		match Event27Manager.getInstance().getData().getTheme():
			TH.HappyShark:
				_imgTitle.visible = true
				_txtTitle.visible = false
				Utility.reloadImageTexture(_imgBanner, "res://assets/markets/vn/texture/particular/dynamic-update/event_06_banner.png")
				Utility.reloadImageTexture(_imgRibbon, "ribbon_red.png")
			TH.Galaxy, TH.Samurai:
				_imgTitle.visible = false
				_txtTitle.visible = true
				var galaxy: bool = Event27Manager.getInstance().getData().getTheme() == TH.Galaxy
				Utility.reloadImageTexture(_imgBanner, Res.event_27_1_banner if galaxy else Res.event_27_2_banner)
				Utility.reloadImageTexture(_imgRibbon, "ribbon_orange.png" if galaxy else "ribbon_red.png")
				LabelStyle.setTextColor(_txtTitle, Color.WHITE)
				LabelStyle.enableOutline(_txtTitle, Color("#6A200F"), 2)
				LabelStyle.enableShadow(_txtTitle, Color("#6A200F"), Vector2(0, -1))
				_moveY(_imgBanner, 20)
				_moveY(_imgRibbon, -20)
				_moveY(_txtTitle, -20)

	func _adjustProphecy() -> void:
		_imgTitle.visible = false
		_txtTitle.visible = true
		var TH := ProtoEnum.prophecy.Theme_
		var banner := Res.prophecy_0_banner
		var ribbon := "ribbon_red.png"
		var key := "txt_prophecy"
		var stroke := Color("#562F1F")
		match ProphecyManager.getInstance().getData().getTheme():
			TH.FortuneCookies:
				banner = Res.prophecy_1_banner
				key = "txt_fortune_cookies_title"
			TH.Aladdin:
				banner = Res.prophecy_2_banner
				ribbon = "ribbon_blue.png"
				key = "txt_aladdin_title"
				stroke = Color("#4d92d9")
		Utility.reloadImageTexture(_imgBanner, banner)
		Utility.reloadImageTexture(_imgRibbon, ribbon)
		_txtTitle.text = Localization.text(key)
		LabelStyle.setTextColor(_txtTitle, Color.YELLOW)
		LabelStyle.enableOutline(_txtTitle, stroke, 2)
		LabelStyle.enableShadow(_txtTitle, stroke, Vector2(0, -1))

	## the countdown runs (every 0.5 s) under a day
	func setEndTime(endTime: float) -> void:
		_endTime = endTime
		var remain := _endTime - TimeUtil.now()
		setTextTime(remain)
		if remain <= 86400:
			_ticking = true

	func _process(dt: float) -> void:
		if not _ticking:
			return
		_tickAcc += dt
		if _tickAcc < 0.5:
			return
		_tickAcc = 0
		var remain := _endTime - TimeUtil.now()
		if remain > 0:
			setTextTime(remain)
		else:
			_ticking = false
			_txtTime.text = "00:00:00"

	func setTextTime(remain: float) -> void:
		_txtTime.text = TimeUtil.formatCountdownTime(maxf(remain, 0))
		TextUtils.fitTextWidth(_txtTime, 90)

	## opens the event, then closes the popup
	func _onBtnPlayClicked() -> void:
		match _eventID:
			EID.EVENT_01:
				AccumulatePayModule.getInstance().checkAndShowEvt01Popup()
			EID.EVENT_15:
				Event15Manager.getInstance().showPopupWithShopInfo()
			EID.EVENT_16:
				Event16Manager.getInstance().showEventLayer()
			EID.EVENT_22:
				Event22NetworkHandler.getInstance().sendEvent22EnterRequest()
			EID.EVENT_24:
				Event24Manager.getInstance().showPopup()
				Event24Manager.getInstance().sendUpdateInfo(true)
			EID.EVENT_27:
				Event27Manager.getInstance().getNetwork().sendEnterRequest()
			EID.EVENT_28:
				Event28Manager.getInstance().play()
			EID.EVENT_37:
				Event37Manager.getInstance().play()
			EID.EVENT_30:
				Event30Manager.getInstance().getNetwork().sendEnterRequest()
			EID.EVENT_31:
				Event31NetworkHandler.getInstance().sendEvent31EnterRequest()
			EID.EVENT_33:
				Event33Manager.getInstance().getNetwork().sendEnterRequest()
			EID.EVENT_35:
				Event35Manager.getInstance().showPopup()
			EID.EVENT_36:
				_showEvent36Popup()
			EID.PROPHECY:
				ProphecyManager.getInstance().showView()
		EventBus.dispatchCustomEvent(CustomEvent.HIDE_POPUP_EVENT_BANNER)

	## Event36Manager.getInstance().showPopup() — Event36 is ported by another session, looked up at run time
	static func _showEvent36Popup() -> void:
		var manager = EventManager.getEvent36Manager()
		if manager and manager.has_method("showPopup"):
			manager.showPopup()

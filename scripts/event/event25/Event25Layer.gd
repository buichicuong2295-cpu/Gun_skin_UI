## Event25Layer — ported from src/game/event/event25/view/Event25Layer.js (layout Res.EVENT25_LAYER_CCS)
## (+ Event25Slot.js, Event25Gift.js, Event25HintGift.js as inner classes): one row per day (ccui.ScrollView ->
## ScrollList), free / paid rewards, claim, the average bonus, the time left. Tapping outside closes it.
## TODO(GĐ3): the auto popup tracking (LogUtils), payment itself (OfferNodePay answers "unavailable"); Event25NotiPopup
## (only opened by an EVENT25_SHOW_NOTI_DIALOG event nothing dispatches).
class_name Event25Layer
extends PopupBehavior

var _slots: Array = []
var _isAuto := false
var _trackingFromFlow = null
var _closeCb: Callable
var _nodeHint: HintGift = null
var _list: ScrollList = null
var _imgBackground: Control
var _txtHint: Label
var _txtTimeLeft: Label
var _tickAcc := 0.0
var _nodePay: OfferNodePay = null


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Res.EVENT25_LAYER_CCS)
	_imgBackground = ui("image_background")
	_btnClose = ui("button_close")
	_txtHint = ui("label_hint")
	_txtTimeLeft = ui("label_time_left")
	_initBgr(210)
	_txtHint.text = Localization.text("txt_evt11_hint")
	Utility.reloadImageTexture(ui("image_title"), "event_25_title.png")
	_imgBackground.mouse_filter = Control.MOUSE_FILTER_STOP  # swallow touches
	_initNodePay()
	_updateRemainTime()


## the pay button under the popup (price 0.1: the smallest pack of the shop)
func _initNodePay() -> void:
	_nodePay = OfferNodePay.create()
	_nodePay.setLogCallback(func(): pass)  # Event25Manager.sendAutoPopupTracking(PopupClickPay): TODO(GĐ3)
	_nodePay.setPrice(0.1)
	_nodePay.setParentNode(self)
	_imgBackground.add_child(_nodePay)
	EventUiUtils.setLocalZOrder(_nodePay, 100)


func _ready() -> void:
	super()
	EventUiUtils.setPos(_nodePay, Vector2(_imgBackground.size.x * 0.5, -40))
	EventBus.addListenerToNode(self, CustomEvent.EVENT25_SHOW_HINT, _onShowHint)
	EventBus.addListenerToNode(self, CustomEvent.EVENT25_REMOVE_HINT, func(_d = null): _onRemoveHint())
	Event25Manager.getInstance().setPopup(self)
	var sv: Control = ui("scrollView_Milestones")
	if sv is ScrollContainer:
		(sv as ScrollContainer).vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		(sv as ScrollContainer).horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = ScrollList.new()
	_list.separation = 0
	_list.item_align = ScrollList.ItemAlign.CENTER
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(_list)
	updateList()
	updatePaymentState()
	_txtHint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # adjustFontSizeWithArea (sized in the tree)
	_txtHint.clip_text = false


func _exit_tree() -> void:
	if Event25Manager.getInstance().getPopup() == self:
		Event25Manager.getInstance().setPopup(null)


## initTouchListener: any tap outside the popup closes it
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_onBtnCloseClicked()


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnClose:
		_onBtnCloseClicked()


func _process(dt: float) -> void:
	_tickAcc += dt
	if _tickAcc >= 1.0:
		_tickAcc = 0
		_updateRemainTime()


func setCloseCallback(cb: Callable) -> void: _closeCb = cb
func setIsAuto(v: bool) -> void: _isAuto = v == true
func setTrackingFromFlow(fromFlow) -> void: _trackingFromFlow = fromFlow if fromFlow is String and fromFlow != "" else null


func updatePaymentState() -> void:
	var data := Event25Data.getInstance()
	var canPurchase := data.canPurchaseToday()
	if _nodePay:
		_nodePay.visible = canPurchase and not data.isClaimedAll() and not data.isUnlockedFullMilestone()
	if not canPurchase:
		if data.isClaimedAll():
			_txtHint.text = Localization.text("txt_e11_full")
		elif data.isUnlockedFullMilestone():
			_txtHint.text = Localization.text("txt_e11_unlocked_full")
		else:
			_txtHint.text = Localization.text("txt_evt11_comeback_tomorrow")
	elif data.isClaimedAll():
		_txtHint.text = Localization.text("txt_e11_full")
	elif data.isUnlockedFullMilestone():
		_txtHint.text = Localization.text("txt_e11_unlocked_full")


func _onBuy() -> void:
	if Event25Data.getInstance().isTransactionReady():
		if _nodePay:
			_nodePay.buyCurrentPack()
	else:
		toastNotifyMess(Localization.text("txt_evt11_comeback_tomorrow"))


func _onBtnCloseClicked() -> void:
	if _closeCb.is_valid():
		_closeCb.call()
	hide_popup()


func updateInfoResponse() -> void:
	for s in _slots:
		if is_instance_valid(s):
			s.updateInfo()
			s.playEffect()


func updateList() -> void:
	if _list == null:
		return
	var milestones := Event25Data.getInstance().getMilestones()
	_list.clear_items()
	_slots = []
	for i in milestones.size():
		var slot := Slot.create(milestones[i], self)
		var cell := Control.new()
		cell.custom_minimum_size = slot.getSize()
		cell.size = cell.custom_minimum_size
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.add_child(slot)
		slot.position = cell.size * 0.5
		_list.add_item(cell)
		_slots.append(slot)
	scrollToCurrent()
	var percent := Event25Data.getInstance().getAvgBonusPercentage()
	var txtBonus := Localization.text("TXT_LUCKY_STAR_REWARD")
	var title: Label = ui("label_bonus_title")
	title.text = txtBonus.substr(0, 1).to_upper() + txtBonus.substr(1)
	var pct: Label = ui("label_bonus_percentage")
	pct.text = str(percent) + "%"
	var w: float = (ui("imageBackgroundBonus") as Control).size.x - 10
	TextUtils.fitTextWidth(title, w)
	TextUtils.fitTextWidth(pct, w)


func getMilesWidgetByID(id: int) -> Slot:
	for s in _slots:
		if s.getID() == id:
			return s
	return null


## the first milestone that can be claimed or bought (else the last not claimed one), when past half the list
func scrollToCurrent() -> void:
	var milestones := Event25Data.getInstance().getMilestones()
	var target := -1
	for i in milestones.size():
		if milestones[i].isClaimed():
			continue
		target = i
		if milestones[i].isAvailableClaim() or milestones[i].isPurchase():
			break
	if target < 0 or milestones.is_empty():
		return
	var per := float(target + 1) / milestones.size() * 100  # bottom of the row, from the top
	if per >= 50 and _list:
		var itemH: float = _slots[0].getSize().y
		var outside := itemH * milestones.size() - (ui("scrollView_Milestones") as Control).size.y
		_list.scroll_to.call_deferred(per / 100.0 * maxf(outside, 0), 0.5)


func _updateRemainTime() -> void:
	var remain := Event25Data.getInstance().getRemainTime()
	if remain <= 0:
		_onBtnCloseClicked()
		return
	_txtTimeLeft.text = TimeUtil.formatCountdownTime(remain)
	TextUtils.fitTextWidth(_txtTimeLeft, 83)


## data: {pos: Cocos world point, itemID}
func _onShowHint(data) -> void:
	if data == null or _nodeHint != null:
		return
	var p := GameUtils.toNodeSpace(_imgBackground, data["pos"]) + Vector2(15, 100)
	_nodeHint = HintGift.create()
	_imgBackground.add_child(_nodeHint)
	EventUiUtils.setPos(_nodeHint, p)
	EventUiUtils.setLocalZOrder(_nodeHint, 100)
	_nodeHint.setInfo(data["itemID"])
	_nodeHint.runActionShow()


func _onRemoveHint() -> void:
	if is_instance_valid(_nodeHint):
		_nodeHint.queue_free()
	_nodeHint = null


func toastNotifyMess(mess: String) -> void:
	var label := Utility.createText(mess, 30)
	LabelStyle.setTextColor(label, Color8(255, 255, 255))
	LabelStyle.enableOutline(label, Color8(4, 43, 117), 3)
	add_child(label)
	var win := GameUtils.getWinSize(self)
	label.position = Vector2(win.x * 0.5, win.y * 0.45) - label.get_minimum_size() * 0.5
	var t := label.create_tween()
	t.tween_property(label, "position:y", label.position.y - 30, 0.8)
	t.tween_callback(label.queue_free)


func claimMilestones(ids: Array) -> void:
	for id in ids:
		var s := getMilesWidgetByID(int(id))
		if s:
			s.playEffect()
	updatePaymentState()


# ──────────────────────── Event25Slot ────────────────────────

class Slot extends BaseNode:
	var _slot: Event25Data.Milestone
	var _id := -1
	var _cacheStatus := Event25Data.MS_STATUS.NONE
	var _layer: Event25Layer
	var _bg: Control

	static func create(slot: Event25Data.Milestone, layer: Event25Layer) -> Slot:
		var s := Slot.new()
		s._slot = slot
		s._id = slot.getID()
		s._layer = layer
		s.syncAllChild(Res.EVENT25_SLOT_CCS)
		s.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(s._rootNode)
		s._bg = s.ui("image_background")
		(s.ui("label_free") as Label).text = Localization.text("FREE")
		(s.ui("label_receive") as Label).text = Localization.text("TXT_CLAIM")
		(s.ui("label_received") as Label).text = Localization.text("daily_received_text")
		TextUtils.fitTextWidth(s.ui("label_receive"), (s.ui("button_receive") as Control).size.x - 10)
		TextUtils.fitTextWidth(s.ui("label_received"), 102)
		(s.ui("button_receive") as BaseButton).pressed.connect(s._onBtnReceiveClicked)
		s._initData()
		return s

	## UIUtils.setContainer(this, image_background, size(0, 5))
	func getSize() -> Vector2:
		return _bg.size + Vector2(0, 5)

	func getID() -> int:
		return _slot.getID() if _slot else -1

	func _ready() -> void:
		updateSlot()
		playEffect()

	func _initData() -> void:
		(ui("label_day_title") as Label).text = Localization.text("TXT_DAY") + " " + str(_slot.getDay())
		var gifts := _slot.getGifts()
		for i in mini(gifts.size(), 3):
			var gift := Gift.create(gifts[i])
			_bg.add_child(gift)
			var marker: Control = ui("pos_gift%d" % (i + 1))
			gift.position = marker.position
			gift.scale = Vector2(1.2, 1.2)
			gift.setType(_slot.getRewardType())
			EventUiUtils.setLocalZOrder(gift, 6)

	func _onBtnReceiveClicked() -> void:
		match _slot.getStatus():
			Event25Data.MS_STATUS.Unlocked:
				Event25Manager.getInstance().getNetworkHandler().sendEvent25ClaimRequest()
			Event25Data.MS_STATUS.Purchase, Event25Data.MS_STATUS.Locked:
				_layer._onBuy()  # CUSTOM_EVENT.EVENT25_BUY

	func updateSlot() -> void:
		for n in ["black_foreground", "button_receive", "image_received", "image_reddot", "image_lock", "img_highLight", "label_free"]:
			ui(n).visible = false
		var type := _slot.getRewardType()
		var day: Label = ui("label_day_title")
		var receive: Label = ui("label_receive")
		if type == Event25Data.MS_REWARD_TYPE.Free:
			day.visible = false
			ui("label_free").visible = true
			(_bg as NinePatchRect).texture = ResMgr.getTexture("e25_frame_yellow.png")
		else:
			day.visible = true
			(_bg as NinePatchRect).texture = ResMgr.getTexture("e25_frame_blue.png")
			receive.text = Localization.text("txt_event_payment")
		match _slot.getStatus():
			Event25Data.MS_STATUS.Purchase:
				ui("button_receive").visible = true
				receive.text = Localization.text("txt_event_payment")
				ui("img_highLight").visible = true
			Event25Data.MS_STATUS.Unlocked:
				ui("button_receive").visible = true
				receive.text = Localization.text("TXT_CLAIM")
			Event25Data.MS_STATUS.Locked:
				ui("image_lock").visible = true
				ui("black_foreground").visible = true
				ui("button_receive").visible = type == Event25Data.MS_REWARD_TYPE.Paid
			Event25Data.MS_STATUS.Claimed:
				ui("image_received").visible = true
				day.visible = false
				ui("label_free").visible = false

	func updateInfo() -> void:
		var m := Event25Data.getInstance().getMilestone(_id)
		if m:
			_slot = m

	func playEffect() -> void:
		var status := _slot.getStatus()
		if _cacheStatus == status:
			return
		_cacheStatus = status
		if status == Event25Data.MS_STATUS.Claimed:
			ui("label_day_title").visible = false
			ui("button_receive").visible = false
			ui("label_free").visible = false
			var img: Control = ui("image_received")
			img.visible = true
			img.scale = Vector2(2, 2)  # ActionUtils.scalePopup(img, 2.0, 1.0)
			var t := img.create_tween()
			t.tween_property(img, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.tween_callback(func():
				updateSlot()
				ui("black_foreground").visible = true)
		elif status == Event25Data.MS_STATUS.Unlocked or status == Event25Data.MS_STATUS.Purchase:
			runActionUnlock(func():
				updateSlot()
				var btn: Control = ui("button_receive")
				btn.scale = Vector2(0.25, 0.25)  # ActionUtils.zoomPopup(btn, 0.25, 1.0)
				btn.create_tween().tween_property(btn, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
		else:
			updateSlot()

	func runActionUnlock(callback: Callable) -> void:
		var lock: Control = ui("image_lock")
		lock.visible = true
		lock.modulate.a = 1
		var t := lock.create_tween()
		t.tween_interval(0.5)
		t.tween_callback(func(): Utility.reloadImageTexture(lock, "e25_icon_unlock.png"))
		t.tween_interval(0.25)
		t.tween_property(lock, "modulate:a", 0.0, 0.25)
		t.tween_callback(callback)


# ──────────────────────── Event25Gift ────────────────────────

class Gift extends BaseNode:
	var _gift: RewardItemData

	static func create(gift: RewardItemData) -> Gift:
		var g := Gift.new()
		g._gift = gift
		g.syncAllChild(Res.EVENT25_GIFT_CCS)
		g.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(g._rootNode)
		var bg: Control = g.ui("image_background")
		var icon: Control = g.ui("image_icon")
		var cfg = ItemsManager.getInstance().getItemConfig(gift.getID())
		if cfg:
			Utility.reloadImageTexture(icon, cfg.getIcon())
		if icon.size.x > 0 and icon.size.y > 0:
			var s: float = minf((bg.size.x - 10) / icon.size.x, (bg.size.y - 10) / icon.size.y)
			if s < 1.0:
				icon.pivot_offset = icon.size * 0.5
				icon.scale = Vector2(s, s)
		# (JS reads gift.type, never set on a RewardItemData: always the ITEM format)
		(g.ui("label_num") as Label).text = GameUtils.formatTextAmountItem(gift.getID(), gift.getAmount())
		bg.mouse_filter = Control.MOUSE_FILTER_PASS
		bg.gui_input.connect(g._onBgInput)
		return g

	## touch began on the gift: hint; touch ended / cancelled: remove it (touches not swallowed)
	func _onBgInput(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				EventBus.dispatchCustomEvent(CustomEvent.EVENT25_SHOW_HINT,
					{"pos": GameUtils.getWorldPosition(ui("image_background")), "itemID": _gift.getID()})
			else:
				EventBus.dispatchCustomEvent(CustomEvent.EVENT25_REMOVE_HINT)

	func setType(type: int) -> void:
		(ui("image_background") as NinePatchRect).texture = ResMgr.getTexture(
			"e25_box_gift_yellow.png" if type == Event25Data.MS_REWARD_TYPE.Free else "e25_box_gift_blue.png")


# ──────────────────────── Event25HintGift ────────────────────────

class HintGift extends BaseNode:
	var _oldImgItemSize := Vector2.ZERO

	static func create() -> HintGift:
		var h := HintGift.new()
		h.syncAllChild(Res.EVENT25_HINT_GIFT_CCS)
		h.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(h._rootNode)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h._oldImgItemSize = (h.ui("_imgItem") as Control).size
		return h

	func setInfo(itemID: int) -> void:
		var cfg = ItemsManager.getInstance().getItemConfig(itemID)
		if not cfg:
			return
		(ui("_labelItemName") as Label).text = cfg.getName()
		(ui("_labelDescription") as Label).text = ItemHint._getHtmlDescription(cfg)  # getCommonDescription
		var img: Control = ui("_imgItem")
		Utility.reloadImageTexture(img, cfg.getIcon())
		var s: float = minf(_oldImgItemSize.x / img.size.x, _oldImgItemSize.y / img.size.y) if img.size.x > 0 else 1.0
		if s < 1.0:
			img.size *= s
		var day := 0
		if LobbyModule.getInstance().has_method("getRewardItemDay"):
			day = int(LobbyModule.getInstance().call("getRewardItemDay", itemID))
		var dayBg: Control = ui("_imgBackgroundDay")
		dayBg.visible = day > 0
		if day > 0:
			(ui("_labelDay") as Label).text = "+" + str(day) + " " + Localization.text("day_text")
		TextUtils.fitTextWidth(ui("_labelItemName"), 150)

	func runActionShow() -> void:
		var bg: Control = ui("_imgBackground")
		bg.scale = Vector2(0.1, 0.1)
		bg.modulate.a = 100.0 / 255
		var t := bg.create_tween()
		t.tween_property(bg, "scale", Vector2(1.1, 1.1), 0.2)
		t.tween_property(bg, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		bg.create_tween().tween_property(bg, "modulate:a", 1.0, 0.4)


# ──────────────────────── Event25Item (lobby/ui/EventItem.js) ────────────────────────

class Item extends EventItem:
	func _init() -> void:
		super()
		_id = EID.EVENT_25

	func getBtnFileName() -> String:
		return "Icon_NapLientucNew.png"

	func onBtnClicked(_sender = null) -> void:
		Event25Manager.getInstance().showLayer(Callable(), false)

	func adjust() -> void:
		_setBtnScale(0.85)
		var x := size.x * 0.5 + _btn.size.x * _btn.scale.x * 0.35
		var y := size.y * 0.5 + _btn.size.y * _btn.scale.y * 0.32
		_place(_reddot, x, y)

	func getDefaultSize() -> Vector2:
		return Vector2(99, 95)

## GuiAccumulatePay — ported from src/game/event/event01/ui/GuiAccumulatePay.js (layout Res.EVENT01_LAYER)
## Event 01 popup: list of pay milestones (scrolls to the first claimable / in-progress one), remaining time,
## "top up" button. Tap anywhere / back key closes once the show animation is done.
## The ccui.ListView becomes a ScrollList (cc2gd rule 9).
class_name GuiAccumulatePay
extends BaseNode

const MAX_SLOT_DISPLAY := 5
const SLOT_WIDTH := 480.0
const SLOT_HEIGHT := 96.0

var imageBgr: Control
var ListViewAccumulate: Control
var btnClose: BaseButton
var btnNap: BaseButton
var labelNap: Label
var labelRemainTimeTitle: Label
var labelRemainTime: Label
var imageTitle: Control

var _list: ScrollList = null
var _node_hint: AccumulateHintVip = null
var _hideCallback: Callable
var _animShowDone := false
var _targetIndex := -1
var _tickAcc := 0.0
var _hiding := false


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # initTouchListener: swallows every touch, closes on release
	syncAllChild(Res.EVENT01_LAYER)
	# showDisable(): the black fog (alpha 150) behind the layout; its taps go on to this layer (close on release)
	var fog := ColorRect.new()
	fog.name = "fog"
	fog.color = Color(0, 0, 0, 150 / 255.0)
	fog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fog.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(fog)
	move_child(fog, 0)
	imageBgr = ui("imageBgr")
	ListViewAccumulate = ui("ListViewAccumulate")
	btnClose = ui("btnClose")
	btnNap = ui("btnNap")
	labelNap = ui("labelNap")
	labelRemainTimeTitle = ui("labelRemainTimeTitle")
	labelRemainTime = ui("labelRemainTime")
	imageTitle = ui("imageTitle")
	imageBgr.mouse_filter = Control.MOUSE_FILTER_STOP  # setSwallowTouches(true) + setTouchEnabled(true)
	localize()
	gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			onBtnCloseClicked())


func _ready() -> void:
	# ListView.setContentSize(500, 480), kept centred where the layout put it
	UIUtils.setCocosWidth(ListViewAccumulate, 500)
	UIUtils.setCocosHeight(ListViewAccumulate, 480)
	_list = ScrollList.new()
	_list.separation = MAX_SLOT_DISPLAY  # setItemsMargin(MAX_SLOT_DISPLAY)
	_list.item_align = ScrollList.ItemAlign.CENTER
	_list.size = ListViewAccumulate.size
	ListViewAccumulate.add_child(_list)
	ListViewAccumulate.clip_contents = true
	# reloadImageTexture(imageTitle, "event_01_title_sub.png", WIDTH, imageBgr.width * 0.85) + alignTitle
	Utility.reloadImageTexture(imageTitle, "event_01_title_sub.png")
	if imageTitle.size.x > imageBgr.size.x * 0.85:
		imageTitle.scale = Vector2.ONE * (imageBgr.size.x * 0.85 / imageTitle.size.x)
	EventUiUtils.setPos(imageTitle, Vector2(imageBgr.size.x * 0.5, imageBgr.size.y * 0.88))
	if GC.DEFAULT_LANGUAGE == LangsConfig.RU:
		imageTitle.scale = Vector2(0.8, 0.8)
	updateListDisplay(true)
	updateRemainTime(0)
	_show()
	AccumulatePayModule.getInstance().setAccumulatePopup(self)


func _exit_tree() -> void:
	if AccumulatePayModule.getInstance().getAccumulatePopup() == self:
		AccumulatePayModule.getInstance().setAccumulatePopup(null)


func _process(dt: float) -> void:
	_tickAcc += dt
	if _tickAcc >= 1.0:  # schedule(updateRemainTime, 1.0)
		_tickAcc = 0
		updateRemainTime(1.0)


func _show() -> void:
	ActionGame.showPopup(_rootNode, func(): _animShowDone = true)


func _callback() -> void:
	if _hideCallback.is_valid():
		var cb := _hideCallback
		_hideCallback = Callable()
		cb.call()


func _hide() -> void:
	if _hiding:
		return
	_hiding = true
	set_process(false)
	ActionGame.scaleOut(btnClose)
	ActionGame.hidePopup(_rootNode, queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _animShowDone:
			onBtnCloseClicked()


## pos: Godot global position of the gift
func showHintItemVip(worldPos: Vector2, itemID: int, res: String) -> void:
	if _node_hint != null:
		return
	var local := imageBgr.get_global_transform().affine_inverse() * worldPos
	var p := Vector2(local.x, imageBgr.size.y - local.y) + Vector2(0, 60)  # Cocos, imageBgr space
	_node_hint = AccumulateHintVip.create()
	_node_hint.setInfo(itemID, res)
	imageBgr.add_child(_node_hint)
	_node_hint.position = Vector2(p.x, imageBgr.size.y - p.y - _node_hint.size.y)  # a cc.Layer: bottom-left at p
	EventUiUtils.setLocalZOrder(_node_hint, 100)
	_node_hint.runActionShow()


func removeHintItemVip() -> void:
	if _node_hint:
		_node_hint.queue_free()
		_node_hint = null


func updateListDisplay(isInit: bool) -> void:
	if not isInit or _list == null:
		return
	ListViewAccumulate.visible = true
	_list.clear_items()
	var data := AccumulatePayModule.getInstance().getData()
	if not data:
		return
	var n := data.nMilestoneSize
	_list.scroll_enabled = n >= MAX_SLOT_DISPLAY
	var milestoneInprogress := -1
	var maxCanClaim := -1
	for i in n:
		var cel := Control.new()
		cel.custom_minimum_size = Vector2(SLOT_WIDTH, SLOT_HEIGHT)
		cel.size = cel.custom_minimum_size
		cel.mouse_filter = Control.MOUSE_FILTER_PASS
		var m = data.milestoneList[i]
		if data.payValue < m.milestone and milestoneInprogress == -1:
			milestoneInprogress = i
		if m.status == 1:  # finished
			maxCanClaim = i
		var slot := AccumulateSlot.create()
		slot.setInfo(m, data.payValue, milestoneInprogress == i, i)
		cel.add_child(slot)
		slot.position = Vector2.ZERO
		_list.add_item(cel)
	if maxCanClaim >= 0:
		_targetIndex = maxCanClaim
	elif milestoneInprogress >= 0:
		_targetIndex = milestoneInprogress
	if n >= MAX_SLOT_DISPLAY:
		var t := create_tween()  # scheduleOnce(scroll, 0.1)
		t.tween_interval(0.1)
		t.tween_callback(scroll)


## jumpToPercentVertical so that the target slot shows
func scroll() -> void:
	var data := AccumulatePayModule.getInstance().getData()
	if not data or _targetIndex < 0:
		return
	var step := SLOT_HEIGHT + MAX_SLOT_DISPLAY
	var h := data.nMilestoneSize * step - MAX_SLOT_DISPLAY
	# Cocos item y (from the inner bottom) of the target, + / - half a slot
	var itemY := h - (_targetIndex + 1) * step + MAX_SLOT_DISPLAY
	var dh := SLOT_HEIGHT * 0.5 if _targetIndex < 3 else -SLOT_HEIGHT * 0.5
	var y := itemY + dh
	var percent := (h - y) / h
	var maxScroll: float = max(0.0, h - ListViewAccumulate.size.y)
	_list.scroll_to(percent * maxScroll, 0.0)


func updateRemainTime(_dt: float) -> void:
	var remain := AccumulatePayModule.getInstance().getRemainTime()
	if remain <= 0:
		_hide()
		return
	labelRemainTime.text = TimeUtil.formatCountdownTime(remain)


func onTouchEndEvent(sender: Control) -> void:
	if sender == btnClose:
		onBtnCloseClicked()
	elif sender == btnNap:
		_hide()
		ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)  # LobbyScene.instance.onBtnBuyGoldClicked()


func onBtnCloseClicked() -> void:
	_callback()
	_hide()


func localize() -> void:
	labelRemainTimeTitle.text = Localization.text("offer_title_remain_time")
	labelNap.text = Localization.text("shop_title_pay_now")
	TextUtils.fitTextWidth(labelNap, btnNap.size.x - 10)  # adjustFontSize(labelNap, btnNap, 10)


func setHideCallback(f: Callable) -> void:
	_hideCallback = f

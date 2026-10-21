## Event16Layer — src/game/event/event16/view/Event16Layer.js (the theme's Event16Layer layout): my fruits, the
## exchanges list (scrolls to the first one I can afford after a new fruit), the countdown, the rare pity note, buy
## (the gold shop, not ported), play now (into freemode), drop rates.
class_name Event16Layer
extends PopupBehavior

const POPUP_NAME := "EVENT16_LAYER"

var _list: ScrollList = null
var _milestoneWidgets: Array = []
var _myFruitWidgets: Array = []
var _expiredTime := 0.0
var _txtNote: CustomRichText = null
var _tick := 0.0
var _hintDelegate: ItemHintDelegate = null


static func showLayer() -> Event16Layer:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var layer := parent.get_node_or_null(POPUP_NAME) as Event16Layer
	if layer == null:
		layer = Event16Layer.new()
		layer.name = POPUP_NAME
		parent.add_child(layer)
	layer.show_popup()
	return layer


func _init() -> void:
	super()
	var mgr := Event16Manager.getInstance()
	syncAllChild(mgr.getCCS("Event16Layer"))
	mgr.retheme(self)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	var title: TextureRect = ui("_imgTitle")
	var tt := mgr.getFrame(mgr.getConfig().getEventLayerTitle())
	if tt:
		title.texture = tt
	_list = MapSagaInfoPopup._createScrollList(ui("_listViewMilestone"))
	_list.separation = 0
	_initActionButtons()
	var note: Label = ui("_txtRemainToReceiveBestToken")
	LabelStyle.setFontSize(note, 22)
	_txtNote = CustomRichText.createFromText(note)
	if hasUi("_btnHelp"):
		(ui("_btnHelp") as BaseButton).pressed.connect(_onBtnHelpClicked)
	_hintDelegate = ItemHintDelegate.new(self)
	_list.item_clicked.connect(_onListItemClicked)


var _tutorial: Event16Tutorial = null


func _onBtnHelpClicked() -> void:
	if _tutorial == null:
		_tutorial = Event16Tutorial.new()
		_tutorial.name = "tutorialLayer"
		add_child(_tutorial)
	_tutorial.show_popup()


func _ready() -> void:
	super()
	_syncData()
	for e in [Event16NetworkHandler.EVENT16_FRUIT_DROP, Event16NetworkHandler.EVENT16_CHANGE_FRUIT]:
		EventBus.addListenerToNode(self, e, func(_d = null): _syncFruitAmount())
	EventBus.addListenerToNode(self, Event16Manager.EVENT16_SHOW_ITEM_TIP, _showItemTip)


func _showItemTip(info: Dictionary) -> void:
	if is_instance_valid(info.get("node")):
		_hintDelegate.showItemHintAtNode(int(info["itemId"]), 2, info["node"], 40)


## a tap on a reward -> its tip, elsewhere in the list -> hide the tip (ListView EVENT_SELECTED_ITEM)
func _onListItemClicked(_row: Control) -> void:
	var p := get_global_mouse_position()
	for mw in _milestoneWidgets:
		for rw in mw.getRewardWidgets():
			if rw.hitTip(p):
				rw.onTap()
				return
	hideItemHint()


func hideItemHint() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()


func _onClose() -> void:
	hideItemHint()
	super()


func _initActionButtons() -> void:
	var cfg := Event16Manager.getInstance().getConfig()
	if hasUi("_btnPay"):
		(ui("_btnPay") as BaseButton).pressed.connect(func():
			hide_popup()
			PopupManager.showPopupUnavailable())  # ShopModule.openShop(SHOP_GOLD)
		var t: Label = ui("_txtPay")
		t.text = Localization.text("TXT_BUY_ITEM").replace("{ITEM_NAME}", "\n" + cfg.getEventTokenName())
		TextUtils.fitTextWidth(t, (ui("_btnPay") as Control).size.x - 10)
	if hasUi("_btnPlayNow"):
		(ui("_btnPlayNow") as BaseButton).pressed.connect(func():
			if not RoomModule.getInstance().checkGoToFreemode():
				hide_popup())
		var p: Label = ui("_txtPlayNow")
		p.text = Localization.text("TXT_SHOOT_FISH")
		TextUtils.fitTextWidth(p, (ui("_btnPlayNow") as Control).size.x * 0.85)
	if hasUi("_btnRate"):
		(ui("_btnRate") as BaseButton).pressed.connect(func():
			Event16TokenRatePopup.showPopup(RoomModule.getInstance().getCurrentGunPower() if RoomScene.instance else 0))
		var r: Label = ui("_txtRate")
		r.text = Localization.text("txt_guide")
		TextUtils.fitTextWidth(r, (ui("_btnRate") as Control).size.x * 0.9)


## txt_event16_note: "{num} more baskets to the rarest fruit"
func updateTextGacha() -> void:
	if _txtNote == null:
		return
	var s := Localization.text("txt_event16_note").replace("{num}", str(Event16Data.getInstance().getRemainToReceiveBestToken())) \
		.replace("@color@", "#ffff00").replace("{scale}", "0.4") \
		.replace("{image}", ItemUtils.getItemImage(ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET)) \
		.replace("{scale1}", "0.3").replace("{token}", ItemUtils.getItemImage(ItemConstants.ITEM_ID.EVENT16_FRUIT_05))
	_txtNote.setString(s)


func _syncData() -> void:
	var data := Event16Data.getInstance()
	_expiredTime = data.getEXP()
	for w in _myFruitWidgets:
		w.queue_free()
	_myFruitWidgets = []
	var lay: Control = ui("_layoutMyFruit")
	for fid in data.getAllFruitIds():
		var w := Event16Views.FruitAmountWidget.new(fid, data.getFruitAmount(fid))
		lay.add_child(w)
		_myFruitWidgets.append(w)
	Event16Views.MilestoneWidget._row(_myFruitWidgets, lay.size * 0.5, 110)
	_milestoneWidgets = []
	_list.clear_items()
	var current := data.getCurrentFruit()
	var ms := data.getMilestones()
	for i in ms.size():
		var mw := Event16Views.MilestoneWidget.new()
		mw.setData(ms[i], current)
		if i == 0:
			mw.setSpecialMilestone(true, false)
		_list.add_item(_wrap(mw))
		_milestoneWidgets.append(mw)
	updateTextGacha()
	_updateTime()


## a list row the size of the widget, the widget's layout (top-left origin) inside
func _wrap(w: Control) -> Control:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = w.custom_minimum_size
	row.size = w.custom_minimum_size
	row.add_child(w)
	w.position = row.size * 0.5  # alignCenter: the layout is laid around the widget origin
	return row


func show_popup() -> void:
	if not (_isShowing or _isHiding):
		_list.scroll_to_top()
	super()
	EventBus.dispatchCustomEvent(Event16Manager.EVENT16_OPEN_LAYER)
	updateTextGacha()
	var data := Event16Data.getInstance()
	if data.getJustReceivedFruit() or data.getFirstTimeOpenLayer():
		data.setJustReceivedFruit(false)
		data.setFirstTimeOpenLayer(false)
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(self):
				_scrollToExchangeableMilestone())


## TET: the layout's timeline (frames 0-45, "show") instead of the zoom in
func playShowAnimation(callback: Callable) -> void:
	if Event16Manager.getInstance().getTheme() != Event16Constants.THEME.TET or _action == null 			or not _action.has_animation("show"):
		super(callback)
		return
	var root := ovr_rootNode()
	root.modulate.a = 1.0
	root.scale = Vector2.ONE
	if _bgr:
		_bgr.modulate.a = _bgrOpacity
	playAction("show")
	get_tree().create_timer(_action.get_animation("show").length).timeout.connect(func():
		if is_instance_valid(self):
			callback.call())


func _scrollToExchangeableMilestone() -> void:
	var y := 0.0
	for w in _milestoneWidgets:
		if w.canExchange():
			_list.scroll_to(y)
			return
		y += w.custom_minimum_size.y


func _process(dt: float) -> void:
	_tick += dt
	if _tick >= 0.5:
		_tick = 0
		_updateTime()


func _updateTime() -> void:
	var remain := _expiredTime - Time.get_unix_time_from_system()
	if remain <= 0:
		if visible:
			hide_popup()
		return
	if hasUi("_txtTime"):
		var t: Label = ui("_txtTime")
		t.text = TimeUtil.formatCountdownTime(remain)
		TextUtils.fitTextWidth(t, 115)


func _syncFruitAmount() -> void:
	var data := Event16Data.getInstance()
	for w in _myFruitWidgets:
		w.setAmount(data.getFruitAmount(w.getFruitId()))
	var current := data.getCurrentFruit()
	for mw in _milestoneWidgets:
		mw.updateCurrentFruit(current)

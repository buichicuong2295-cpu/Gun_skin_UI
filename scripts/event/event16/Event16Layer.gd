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
## basket mode: the basket limit line (HtmlText in _nodeBasketLimit), the original x of the 2 buttons kept when
## the guide button hides
var _nodeBasketLimit: Control = null
var _txtBasketLimit: HtmlText = null
var _btnPayOriginX = null
var _btnPlayNowOriginX = null

## the basket limit line (basket mode); its position is set per theme in the layout (_nodeBasketLimit)
const BASKET_TEXT_FONT_SIZE := 20  # the preview text _txtBasketLimit in the csd
const BASKET_COUNT_COLOR := "#FFFF00"
const BASKET_ICON_SCALE := 0.3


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
	_initTextBasketLimit()
	_initCheatBasket()
	var note: Label = ui("_txtRemainToReceiveBestToken")
	LabelStyle.setFontSize(note, 22)
	_txtNote = CustomRichText.createFromText(note)
	ready.connect(_fitNote, CONNECT_ONE_SHOT)
	if hasUi("_btnHelp"):
		var help: Control = ui("_btnHelp")
		if help is BaseButton:
			(help as BaseButton).pressed.connect(_onBtnHelpClicked)
		else:  # a touchable panel in some themes (black friday)
			GameUtils.initPressableWidget(help, _onBtnHelpClicked)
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
	EventBus.addListenerToNode(self, CustomEvent.EVENT16_BASKET_CHANGED, func(_d = null): _updateBasketMode())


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
			ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD))
		var t: Label = ui("_txtPay")
		t.text = Localization.text("TXT_BUY_ITEM").replace("{ITEM_NAME}", "\n" + cfg.getEventTokenName())
		# meow.cc.adjustFontSize(_txtPay, _btnPay, 5): the two lines fit the button's width and height
		var btnPay: Control = ui("_btnPay")
		TextUtils.adjustFontSizeWithArea(t, btnPay.size * btnPay.scale - Vector2(10, 10))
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


## cheat (non-live): a tap on the clock adds 1 basket today, back to 0 at the max. The server answers EVENT_16_INFO
## -> onEvent16Info updates the data + dispatches EVENT16_BASKET_CHANGED
func _initCheatBasket() -> void:
	if GC.isLive() or not hasUi("_imgTimeBg"):
		return
	GameUtils.initPressableWidget(ui("_imgTimeBg"), func():
		var data := Event16Data.getInstance()
		if not data.isBasketMode():
			return
		var next := 0 if data.isBasketLimitReached() else data.getBasketToday() + 1
		CheatModule.getInstance().sendCmd("E16BASKET;" + str(next)))


## the basket limit line: _txtBasketLimit in the csd is a preview text (FrameEvent Fake, not there at run time),
## an HtmlText takes its place in _nodeBasketLimit
func _initTextBasketLimit() -> void:
	if not hasUi("_nodeBasketLimit"):
		return
	_nodeBasketLimit = ui("_nodeBasketLimit")
	if hasUi("_txtBasketLimit"):
		(ui("_txtBasketLimit") as CanvasItem).visible = false
	_txtBasketLimit = HtmlText.create(BASKET_TEXT_FONT_SIZE, HtmlText.Align.CENTER, HtmlText.Align.CENTER)
	_txtBasketLimit.setDefaultOutline(Color("#000000"), 2)
	_nodeBasketLimit.add_child(_txtBasketLimit)
	_txtBasketLimit.resized.connect(func(): _txtBasketLimit.position = -_txtBasketLimit.size * 0.5)  # at (0, 0), centered
	_nodeBasketLimit.visible = false


static func _centerX(n: Control) -> float:
	return n.position.x + n.size.x * n.scale.x * 0.5


static func _setCenterX(n: Control, x: float) -> void:
	n.position.x = x - n.size.x * n.scale.x * 0.5


## basket mode: the guide (drop rates per gun) button hides, the baskets received today show
func _updateBasketMode() -> void:
	var data := Event16Data.getInstance()
	var isBasketMode := data.isBasketMode()
	var btnRate: Control = ui("_btnRate") if hasUi("_btnRate") else null
	if btnRate:
		btnRate.visible = not isBasketMode
	# the original places (kept once the anchors are resolved in the tree), to move the 2 other buttons to the middle
	# when the guide button hides
	if btnRate and _btnPayOriginX == null and is_inside_tree() and hasUi("_btnPay") and hasUi("_btnPlayNow") 			and (btnRate.get_parent() as Control).size.x > 0:
		_btnPayOriginX = _centerX(ui("_btnPay"))
		_btnPlayNowOriginX = _centerX(ui("_btnPlayNow"))
	if btnRate and _btnPayOriginX != null:
		var btnPay: Control = ui("_btnPay")
		var btnPlayNow: Control = ui("_btnPlayNow")
		if isBasketMode:
			var center: float = (_btnPayOriginX + _centerX(btnRate)) / 2.0
			var halfGap: float = (_btnPlayNowOriginX - _btnPayOriginX) / 2.0
			_setCenterX(btnPay, center - halfGap)
			_setCenterX(btnPlayNow, center + halfGap)
		else:
			_setCenterX(btnPay, _btnPayOriginX)
			_setCenterX(btnPlayNow, _btnPlayNowOriginX)
	if _nodeBasketLimit == null:
		return
	var showLimit := isBasketMode and data.getBasketLimit() > 0
	_nodeBasketLimit.visible = showLimit
	if not showLimit:
		return
	var progress := "<font color=%s>%d/%d</font>" % [BASKET_COUNT_COLOR, data.getBasketToday(), data.getBasketLimit()]
	var icon := "<img src=\"#%s\" scale=%s/>" % [ItemUtils.getItemImage(ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET),
		str(BASKET_ICON_SCALE)]
	_txtBasketLimit.setString(Localization.text("txt_event16_basket_limit").replace("{limitProgress}", progress)
		.replace("{icon}", icon))


## setTextContentSize(_imgPopup.width, 70) around its centre: the layout's 546 px cut the line's last icon. In the tree:
## a stretched _imgPopup (Black Friday) has no width before.
func _fitNote() -> void:
	var popupW := (ui("_imgPopup") as Control).size.x
	if _txtNote == null or popupW <= 0:
		return
	var c := Vector2(_txtNote.offset_left + _txtNote.offset_right, _txtNote.offset_top + _txtNote.offset_bottom) * 0.5
	_txtNote.offset_left = c.x - popupW * 0.5
	_txtNote.offset_right = c.x + popupW * 0.5
	_txtNote.offset_top = c.y - 35
	_txtNote.offset_bottom = c.y + 35
	_txtNote.pivot_offset = Vector2(popupW, 70) * 0.5
	_txtNote.reformat()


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
	_updateBasketMode()
	_updateTime()


## a list row as wide as the list, the widget in its middle (the ListView's Align_HorizontalCenter: the Black Friday
## list is 631 wide for 585 rows, they sat on its left)
func _wrap(w: Control) -> Control:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(maxf(w.custom_minimum_size.x, (ui("_listViewMilestone") as Control).size.x),
		w.custom_minimum_size.y)
	row.size = row.custom_minimum_size
	row.add_child(w)
	w.position = row.size * 0.5  # alignCenter: the layout is laid around the widget origin
	return row


func show_popup() -> void:
	if not (_isShowing or _isHiding):
		_list.scroll_to_top()
	super()
	EventBus.dispatchCustomEvent(Event16Manager.EVENT16_OPEN_LAYER)
	updateTextGacha()
	_updateBasketMode()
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

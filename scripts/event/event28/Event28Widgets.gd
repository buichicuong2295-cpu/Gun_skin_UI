## Event28Widgets — the small Event28 widgets (src/game/event/event28/view/): GiftItemWidget (+ "2" layout),
## GoToButton, GiftOptionItem, RankingButton, Icon (Event28Icon), plus the helpers they share
## (UIUtils.alignCenterNodes, AnimationUtils.visibleThenFadeIn / fadeOutThenHide, GameUtils.animSpentItem).
## Widgets are zero-size nodes, origin = the Cocos position (UIUtils.setContainer(this, this._root)).
class_name Event28Widgets
extends RefCounted


static func _build(node: BaseNode, layout: String) -> void:
	node.syncAllChild(layout)
	node.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(node._rootNode)


## Cocos width of a widget (its container) or of a plain node
static func cocosWidth(node: Control) -> float:
	if node is BaseNode and node.has_method("getContainer"):
		var c: Control = node.getContainer()
		return c.size.x * c.scale.x * node.scale.x
	return node.size.x * node.scale.x


## UIUtils.alignCenterNodes(nodes, margin, parent): visible nodes side by side, centred in the parent
static func alignCenterNodes(nodes: Array, margin: float = 0, parent: Control = null) -> void:
	nodes = nodes.filter(func(n): return is_instance_valid(n) and n.visible)
	if nodes.is_empty():
		return
	if parent == null:
		parent = nodes[0].get_parent()
	if parent == null:
		return
	var width := margin * (nodes.size() - 1)
	for n in nodes:
		width += cocosWidth(n)
	var x := parent.size.x * 0.5 - width * 0.5
	for n in nodes:
		var w := cocosWidth(n)
		var ax := 0.5
		if not (n is BaseNode and n.has_method("getContainer")) and n.size.x > 0:
			ax = n.pivot_offset.x / n.size.x
		EventUiUtils.setX(n, x + w * ax)
		x += w + margin


static func alignCenterChildren(node: Control, margin: float = 0) -> void:
	if is_instance_valid(node):
		alignCenterNodes(node.get_children().filter(func(c): return c is Control), margin, node)


## AnimationUtils.visibleThenFadeIn (cc.fadeIn: to full opacity from the current one)
static func visibleThenFadeIn(node: CanvasItem, duration: float = 0.25) -> void:
	if not is_instance_valid(node):
		return
	node.visible = true
	node.create_tween().tween_property(node, "modulate:a", 1.0, duration)


static func fadeOutThenHide(node: CanvasItem, duration: float = 0.25, callback: Callable = Callable()) -> void:
	if not is_instance_valid(node):
		return
	var t := node.create_tween()
	t.tween_property(node, "modulate:a", 0.0, duration)
	t.tween_callback(func():
		node.visible = false
		if callback.is_valid():
			callback.call())


## GameUtils.animSpentItem + ActionUtils.spentItem: "-amount" moves 50 px down and fades. pos: Cocos, parent space
static func animSpentItem(itemID: int, itemAmount: float, parent: Control, pos: Vector2) -> void:
	var txt := GameUtils.createTextItem(itemID, itemAmount, "-")
	if not txt or not is_instance_valid(parent):
		return
	parent.add_child(txt)
	txt.position = UIUtils.cocosToLocal(parent, pos)
	txt.modulate.a = 0
	var t := txt.create_tween()
	t.tween_property(txt, "position:y", txt.position.y + 50, 0.5)
	var f := txt.create_tween()
	f.tween_property(txt, "modulate:a", 1.0, 0.05)
	f.tween_interval(0.3)
	f.tween_property(txt, "modulate:a", 0.0, 0.15)
	f.tween_callback(txt.queue_free)


# ──────────────────────── Event28GiftItemWidget(2) ────────────────────────

class GiftItemWidget extends BaseNode:
	var _itemId := 0
	var _amount: float = 0
	var _pressedCallback: Callable
	var _root: Control

	## second = Event28GiftItemWidget2 (bigger icon, touches pass through)
	static func create(second: bool = false) -> GiftItemWidget:
		var w := GiftItemWidget.new()
		Event28Widgets._build(w, Ccs.Event28GiftItemWidget2 if second else Ccs.Event28GiftItemWidget)
		Event28Textures.apply(w, "Event28GiftItemWidget2" if second else "Event28GiftItemWidget")
		w._root = w.ui("_root")
		GameUtils.initPressableWidget(w._root, w._onPressed)
		if second:
			w._root.mouse_filter = Control.MOUSE_FILTER_PASS  # setSwallowTouches(false)
		return w

	## itemMap: {itemId: amount}
	static func createFromItemMap(itemMap: Dictionary, second: bool = false) -> Array:
		var widgets := []
		for itemId in itemMap:
			var w := create(second)
			w.setData(itemId, itemMap[itemId])
			widgets.append(w)
		return widgets

	func getContainer() -> Control: return _root
	func getItemId() -> int: return _itemId
	func getID() -> int: return _itemId
	func getAmount() -> float: return _amount

	func disableTouch() -> void:
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setData(itemId: int, amount: float) -> void:
		_itemId = itemId
		_amount = amount
		var icon: Control = ui("_imgGiftIcon")
		var config = ItemsManager.getInstance().getItemConfig(itemId)
		if config:
			Utility.reloadImageTexture(icon, config.getIcon())
		EventUiUtils.fitMin(icon, 80, 80)
		(ui("_txtGiftLabel") as Label).text = GameUtils.formatTextAmountItem(itemId, amount, 5, false)

	func setPressedCallback(cb: Callable) -> void:
		_pressedCallback = cb

	func _onPressed() -> void:
		if _pressedCallback.is_valid():
			_pressedCallback.call(self)


# ──────────────────────── Event28GoToButton ────────────────────────

class GoToButton extends BaseNode:
	var _pressedCallback: Callable
	var _isEnabled := true
	var _placeCount := 0
	var _cost: float = 0
	var _root: Control

	static func adoptFrom(placeholder: Control) -> GoToButton:
		var b := GoToButton.new()
		EventUiUtils.adopt(b, placeholder)
		Event28Textures.apply(b, "Event28GoToButton")
		b._root = b.ui("_root")
		GameUtils.initPressableWidget(b._root, b._onPressed)
		return b

	func getContainer() -> Control: return _root

	func setPlaceCnt(cnt: int) -> void:
		_placeCount = cnt
		_updateUI(cnt)

	func getPlaceCnt() -> int: return _placeCount

	func setCost(cost: float) -> void:
		_cost = cost
		(ui("_txtCost") as Label).text = MeowUtils.formatNumber(cost, 13, true)  # StrUtils.formatNumber
		Event28Widgets.alignCenterNodes([ui("_txtCost"), ui("_imgToken")])

	func getCost() -> float: return _cost
	func setPressCallback(cb: Callable) -> void: _pressedCallback = cb

	func _onPressed() -> void:
		if not _isEnabled:
			return
		if _pressedCallback.is_valid():
			_pressedCallback.call(self)

	func _updateUI(cnt: int) -> void:
		var txt: Label = ui("_txtFly")
		txt.text = Localization.text("txt_event28_go_to_place").replace("{n}", str(cnt))
		var one := cnt == 1
		LabelStyle.setTextColor(txt, Color("#2D62A5") if one else Color("#C65500"))
		Utility._settings(txt).shadow_color = Color("#7CFAFE") if one else Color("#F9E140")  # setShadowColor
		(ui("_imgBtn") as NinePatchRect).texture = ResMgr.getTexture(
			"e28-train/button_1_city.png" if one else "e28-train/button_12_city.png")

	func setBtnEnabled(enabled: bool = true) -> void:
		_isEnabled = enabled


# ──────────────────────── Event28GiftOptionItem ────────────────────────

class GiftOptionItem extends BaseNode:
	var _pressedCallback: Callable
	var _data = null  # Event28Data.GiftData
	var _index := 0
	var _isSelected := false
	var _root: Control

	static func create() -> GiftOptionItem:
		var w := GiftOptionItem.new()
		Event28Widgets._build(w, Ccs.Event28GiftOptionItem)
		Event28Textures.apply(w, "Event28GiftOptionItem")
		w._root = w.ui("_root")
		GameUtils.initPressableWidget(w._root, w._onPressed)
		return w

	func getContainer() -> Control: return _root

	func setGiftData(giftData, index: int) -> void:
		_data = giftData
		_index = index
		setGifts(giftData.getItems())
		(ui("_txtSlotLabel") as Label).text = str(index + 1)

	func getGiftId() -> int: return _data.getId() if _data else -1
	func getIndex() -> int: return _index

	func setIsSelected(isSelect: bool) -> void:
		_isSelected = isSelect
		ui("_imgSlotBgSelected").visible = isSelect

	func setGifts(itemMap: Dictionary) -> void:
		var widgets := GiftItemWidget.createFromItemMap(itemMap)
		for w in widgets:
			ui("_nodeGifts").add_child(w)
			w.disableTouch()
		EventUiUtils.layoutHorizontal(widgets, Vector2.ZERO, 90)

	func setOnPressedCallback(cb: Callable) -> void: _pressedCallback = cb

	func _onPressed() -> void:
		if _pressedCallback.is_valid():
			_pressedCallback.call(self)


# ──────────────────────── Event28RankingButton ────────────────────────

class RankingButton extends BaseNode:
	var _pressedCallback: Callable

	static func adoptFrom(placeholder: Control) -> RankingButton:
		var b := RankingButton.new()
		EventUiUtils.adopt(b, placeholder)
		Event28Textures.apply(b, "Event28RankingButton")
		(b.ui("_btnRanking") as BaseButton).pressed.connect(b._onPressed)
		return b

	func getContainer() -> Control: return ui("_layoutRoot")

	func _onPressed() -> void:
		if _pressedCallback.is_valid():
			_pressedCallback.call()

	func setPressedCallback(cb: Callable) -> void: _pressedCallback = cb

	func syncData() -> void:
		var data := Event28Manager.getInstance().getData()
		var myRankIndex := data.getMyRankIndex()
		var icon := data.getIconRankStatus()
		ui("_imgReddotRanking").visible = data.hasReward()
		var txt: Label = ui("_txtRankIndex")
		txt.text = str(myRankIndex)
		txt.visible = myRankIndex > 0
		LabelStyle.enableOutline(txt, data.getTextRankStrokeStatus(), 2)
		var img: Control = ui("_imgRankStatus")
		img.visible = icon != ""
		if icon != "":
			Utility.reloadImageTexture(img, icon)


# ──────────────────────── Event28Icon (lobby) ────────────────────────

class Icon extends EventItem:
	func _init() -> void:
		super()
		_id = EID.EVENT_28

	func getBtnFileName() -> String:
		return "event28_icon.png"

	func onBtnClicked(_sender = null) -> void:
		Event28Manager.getInstance().play()

	func adjust() -> void:
		pass

	func getDefaultSize() -> Vector2:
		return Vector2(99, 99)

	func _onEarnToken() -> void:
		setRedDotVisible(Event28Manager.getInstance().getData().hasReddot())

	func setTime(remainTime: float) -> void:
		_remainTime = remainTime
		if Event28Manager.getInstance().getData().isRanking():
			_timeText.visible = true
			_timeText.text = Localization.text("room_result_title")
			return
		super(remainTime)

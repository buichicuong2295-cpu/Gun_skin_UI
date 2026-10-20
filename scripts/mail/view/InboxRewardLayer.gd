## InboxRewardLayer — ported from src/game/mail/view/InboxRewardLayer.js (layout Res.CLAIM_ITEM_LAYER_CCS)
## "You got" screen after claiming mails: items pop in on a grid (4 × 3, shrunk above 12), claim / tap / back key
## flies them away, then the profile + inventory are refreshed.
## TODO(GĐ3): ItemCell (+ EventRewardUtils.formatItemCell 100×100) and item hints from the reward module (event
##            session), destinations = LobbyScene._getItemDesNode(id), event popup delegates. MailGift stands in.
class_name InboxRewardLayer
extends BaseNode

const MAX_ITEMS := 12
const CELL_SIZE := Vector2(100, 100)

var _bgr: ColorRect = null
var _items: Array = []  # MailGift
var _itemsData: Array = []  # {"id", "amount"}
var _isShownDone := false
var _isClaiming := false
var _callback: Callable = Callable()


## InboxRewardLayer.show(items): one layer on the popup parent
static func showLayer(items: Array) -> InboxRewardLayer:
	if items.is_empty():
		return null
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("InboxRewardLayer"):
		return null
	var popup := InboxRewardLayer.new()
	popup.name = "InboxRewardLayer"
	popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	popup.setItems(items)
	popup.show_layer()
	return popup


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Res.CLAIM_ITEM_LAYER_CCS)
	_initBgr()
	ui("_btnInventory").visible = false
	ui("_btnClaim").visible = false
	(ui("_txtClaim") as Label).text = Localization.text("TXT_CLAIM")
	(ui("_txtTitle") as Label).text = Localization.text("TXT_TITLE_REWARD")  # TEXT_CONSTANT.KEY.TXT_YOU_GOT
	Utility.reloadImageTexture(ui("_imgTitle"), "ChucMung.png")
	(ui("_btnClaim") as BaseButton).pressed.connect(_onBtnClaimClicked)


## addBlackLayer(this, 225) then opacity 0.9; the layer takes every touch (meow.event.addTouchEventListener)
func _initBgr() -> void:
	_bgr = ColorRect.new()
	_bgr.color = Color.BLACK
	_bgr.modulate.a = 0.9
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	_bgr.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_onBtnClaimClicked())
	add_child(_bgr)
	move_child(_bgr, 0)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_onBtnClaimClicked()


func _onBtnClaimClicked() -> bool:
	if not _isShownDone or _isClaiming:
		return false
	_isClaiming = true
	_collectItems()
	_bgr.modulate.a = 0.5
	for n in ["_imgTitle", "_txtTitle"]:
		var node: CanvasItem = ui(n)
		node.create_tween().tween_property(node, "modulate:a", 0.0, 0.1)
	_scaleOut(ui("_btnClaim"), 0.1)
	return true


## each item flies out (GameUtils.collectItem) i * 0.2 s apart and scale-fades; hide 1.5 s after the last
func _collectItems() -> void:
	var delay := 0.0
	var win := GameUtils.getWinSize(self)
	var desNode: Control = ui("_btnInventory")
	var toPos := Vector2(win.x * 0.5, win.y)  # TODO(GĐ3): lobby destination per item
	for i in _items.size():
		var item: MailGift = _items[i]
		delay = i * 0.2
		var fromPos := GameUtils.getWorldPosition(item)
		var id := item.getID()
		var amount := item.getAmount()
		ActionUtils.collectItems(self, "", GameUtils.getAnimFrames(id),
			GameUtils._getItemAmountForCollectingAmin(id, amount), fromPos, toPos, Callable(), 1.0, null, null,
			Callable(), Callable(), delay)
		var t := item.create_tween()
		t.tween_interval(delay)
		t.tween_property(item, "scale", item.scale + Vector2(0.2, 0.2), 0.1)
		t.parallel().tween_property(item, "modulate:a", 0.0, 0.1)
	desNode.visible = false
	var tw := create_tween()
	tw.tween_interval(delay + 1.5)
	tw.tween_callback(_onItemsCollected)


func _onItemsCollected() -> void:
	hide_layer()
	LobbyModule.getInstance().sendUpdateInventory()
	LobbyModule.getInstance().sendUpdateProfileUserInfo()


func _onLoadDone() -> void:
	_isShownDone = true
	var btn: Control = ui("_btnClaim")
	btn.visible = true
	_scaleIn(btn, 0.1)


## show(): items scale in 0.1 s apart, then the claim button
func show_layer() -> void:
	var duration := 0.1
	var delay := 0.0
	for i in _items.size():
		delay = i * 0.1
		_scaleIn(_items[i], duration, delay)
	var t := create_tween()
	t.tween_interval(duration * 2 + delay)
	t.tween_callback(_onLoadDone)
	_scaleIn(ui("_imgTitle"), 0.1)
	_scaleIn(ui("_txtTitle"), 0.1)


## hide(): fade out + hidePopup on the layout, then the callback and remove
func hide_layer() -> void:
	if not _isShownDone or not is_inside_tree():
		return
	create_tween().tween_property(self, "modulate:a", 0.0, 0.2)
	ActionGame.hidePopup(_rootNode, func():
		if _callback.is_valid():
			_callback.call()
		queue_free())


func setCallback(cb: Callable) -> void:
	_callback = cb


func setItems(items: Array) -> void:
	_itemsData = items.duplicate()
	_clearItems()
	_addItems(items)


func appendItems(items: Array) -> void:
	if items.is_empty():
		return
	_itemsData.append_array(items)
	_clearItems()
	_addItems(_itemsData)


func _clearItems() -> void:
	for item in _items:
		if is_instance_valid(item):
			item.queue_free()
	_items = []


func _addItems(items: Array) -> void:
	var nItems := items.size()
	var nCol := 4
	var nRow := 3
	var nScale := 1.0
	var margin := 35.0
	var win := GameUtils.getWinSize(self)
	var width := win.x - margin * 2
	var height := win.y * 0.45
	if nItems > MAX_ITEMS:
		var multiplier := float(MAX_ITEMS) / nItems
		nCol = ceili(nCol / multiplier)
		nRow = ceili(nRow / multiplier)
		nScale = multiplier
	var dx := width / nCol
	var dy := height / nRow
	for data in items:
		var cell := MailGift.create()
		cell.setInfo(data["id"], data["amount"])
		cell.setTargetSize(CELL_SIZE)
		cell.scale *= nScale
		add_child(cell)
		_items.append(cell)
	# meow.utils.layoutGrid(items, (w * 0.5, h * 0.33), dx, dy, nCol, nRow): rows centred, first row on top
	var center := Vector2(win.x * 0.5, win.y * 0.33)
	var yFirst := center.y + (nRow - 1) / 2.0 * dy
	for r in nRow:
		var rowItems := _items.slice(r * nCol, mini(r * nCol + nCol, _items.size()))
		var n := rowItems.size()
		for k in n:
			var p := Vector2(center.x + (k - (n - 1) * 0.5) * dx, yFirst - r * dy)
			(rowItems[k] as Control).position = Vector2(p.x, win.y - p.y)


## ActionUtils.scaleIn(node, duration, delay, dscale 0.2)
func _scaleIn(node: CanvasItem, duration: float, delay: float = 0.0) -> void:
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5
	var s: Vector2 = node.scale
	node.scale = Vector2.ZERO
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_property(node, "scale", s + Vector2(0.2, 0.2), duration * 0.8)
	t.tween_property(node, "scale", s, duration * 0.2)


## ActionUtils.scaleOut(node, duration)
func _scaleOut(node: CanvasItem, duration: float) -> void:
	var s: Vector2 = node.scale
	var t := node.create_tween()
	t.tween_property(node, "scale", s + Vector2(0.2, 0.2), duration * 0.2)
	t.tween_property(node, "scale", Vector2.ZERO, duration * 0.8)

## InboxRewardLayer — ported from src/game/mail/view/InboxRewardLayer.js (layout Res.CLAIM_ITEM_LAYER_CCS)
## "You got" layer: ItemCells on a grid (4 x 3, shrunk above getMaxItems()), claim (button / tap anywhere / back
## key) flies each item to its destination (delegate.getNodeClaimGift, else the inventory button), then hides and
## refreshes inventory + profile. Base of the event reward layers (Event30RewardLayer...), which override
## _getCCSFile / getRootNode / formatItemCell / getCenterPoint / getMaxItems / getNCol / getNRow / show_layer.
## items: RewardItemData[] or {"id", "amount"} dictionaries (MailModule).
## TODO: LobbyScene._getItemDesNode(id) (lobby currency nodes) as destination.
class_name InboxRewardLayer
extends BaseNode

const MAX_ITEMS := 12

var _delegate: Object = null
var _bgr: ColorRect = null
var _bgrOpacity := 0.9
var _items: Array = []  # ItemCell[]
var _itemsData: Array = []  # RewardItemData[]
var _isShownDone := false
var _isClaiming := false
var _callback: Callable
var _hintDelegate: ItemHintDelegate = null

var _imgTitle: Control
var _txtTitle: Label
var _txtClaim: Label
var _btnClaim: BaseButton
var _btnInventory: BaseButton


static func create() -> InboxRewardLayer:
	return InboxRewardLayer.new()


## InboxRewardLayer.show(items): one layer on the popup parent
static func showLayer(items: Array) -> InboxRewardLayer:
	if items.is_empty():
		return null
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("InboxRewardLayer"):
		return null
	var popup := InboxRewardLayer.create()
	popup.setItems(items)
	popup.name = "InboxRewardLayer"
	popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)  # before show(): tweens need the tree
	popup.show_layer()
	return popup


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_init_()
	_hintDelegate = ItemHintDelegate.new(self, 100)
	_localize()


func _localize() -> void:
	if _txtClaim:
		_txtClaim.text = Localization.text("TXT_CLAIM")
	if _txtTitle:
		_txtTitle.text = Localization.text("TXT_TITLE_REWARD")
	if _imgTitle:
		Utility.reloadImageTexture(_imgTitle, "ChucMung.png")


func _init_() -> void:
	_initCCS()
	_initBgr()
	_initState()
	_initEvent()


func _getCCSFile() -> String:
	return Res.CLAIM_ITEM_LAYER_CCS


func _initCCS() -> void:
	syncAllChild(_getCCSFile())
	_imgTitle = _nodes.get("_imgTitle")
	_txtTitle = _nodes.get("_txtTitle")
	_txtClaim = _nodes.get("_txtClaim")
	_btnClaim = _nodes.get("_btnClaim")
	_btnInventory = _nodes.get("_btnInventory")


## UIUtils.addBlackLayer(this, 225) at opacity 0.9; it takes every tap (meow.event.addTouchEventListener -> claim)
func _initBgr() -> void:
	_bgr = ColorRect.new()
	_bgr.name = "_bgr"
	_bgr.color = Color.BLACK
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	_bgr.modulate.a = 0.9
	add_child(_bgr)
	move_child(_bgr, 0)


func _initEvent() -> void:
	_bgr.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			_onBtnClaimClicked())


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_onBtnClaimClicked()


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnClaim:
		_onBtnClaimClicked()


func _initState() -> void:
	if _btnInventory:
		_btnInventory.visible = false
	if _btnClaim:
		_btnClaim.visible = false


func _onBtnClaimClicked() -> bool:
	if not _isShownDone or _isClaiming:
		return false
	_isClaiming = true
	_collectItems()
	_bgr.modulate.a = 0.5
	for n in [_imgTitle, _txtTitle]:
		if n:
			RewardActions.fadeTo(n, 0.1, 0)
	RewardActions.scaleOut(_btnClaim, 0.1)
	return true


func _collectItems() -> void:
	var delay := 0.0
	for i in _items.size():
		var item: ItemCell = _items[i]
		if not item:
			continue
		var itemID := item.getID()
		var fromPos := GameUtils.getWorldPosition(item)
		var desNode: CanvasItem = getDesNodeForItemId(itemID)
		var delegate = getDelegate()
		if delegate and delegate.has_method("getNodeClaimGift"):
			desNode = delegate.getNodeClaimGift(itemID)
		if not is_instance_valid(desNode):
			desNode = _btnInventory
		if desNode == _btnInventory:
			_btnInventory.visible = true
		delay = i * 0.2
		RewardActions.collectItem(itemID, item.getAmount(), fromPos, desNode, self, delay)
		RewardActions.scaleFadeOut(item, 0.1, delay)
	var t := create_tween()
	t.tween_interval(delay + 1.5)
	t.tween_callback(_onItemsCollected)
	var d = getDelegate()
	if d and d.has_method("onEventTokenCollectedStart"):
		d.onEventTokenCollectedStart()


func getDesNodeForItemId(_itemID: int) -> CanvasItem:
	return _btnInventory  # TODO: LobbyScene.instance._getItemDesNode(itemID)


func _onItemsCollected() -> void:
	hide_layer()
	LobbyModule.getInstance().sendUpdateInventory()
	if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
		LobbyModule.getInstance().call("sendUpdateProfileUserInfo")
	var d = getDelegate()
	if d and d.has_method("onEventTokenCollected"):
		d.onEventTokenCollected()


func _onLoadDone() -> void:
	_isShownDone = true
	_btnClaim.visible = true
	RewardActions.scaleIn(_btnClaim, 0.1)


## show()
func show_layer() -> void:
	var duration := 0.1
	var delay := 0.0
	for i in _items.size():
		delay = i * 0.1
		RewardActions.scaleIn(_items[i], duration, delay, 0.2)
	var t := create_tween()
	t.tween_interval(duration * 2 + delay)
	t.tween_callback(_onLoadDone)
	if _imgTitle:
		RewardActions.scaleIn(_imgTitle, 0.1)
	if _txtTitle:
		RewardActions.scaleIn(_txtTitle, 0.1)


## the node animated by hide (this._ccs)
func getRootNodeForAnim() -> Control:
	return _rootNode


## hide(): fade out + hidePopup on the root node, then the callback and remove
func hide_layer() -> void:
	if not _isShownDone or not is_inside_tree():
		return
	create_tween().tween_property(self, "modulate:a", 0.0, 0.2)
	ActionGame.hidePopup(getRootNodeForAnim(), func():
		if _callback.is_valid():
			_callback.call()
		queue_free())


func setCallback(cb: Callable) -> void:
	_callback = cb


static func _toReward(item) -> RewardItemData:
	if item is Dictionary:
		return RewardItemData.createWithData(int(item.get("id", 0)), float(item.get("amount", 0)))
	return item


func setItems(items: Array) -> void:
	_itemsData = items.map(_toReward)
	_clearItems()
	_addItems(_itemsData)


func _clearItems() -> void:
	for item in _items:
		if is_instance_valid(item):
			item.queue_free()
	_items = []


func _addItems(items: Array) -> void:
	var nItems := items.size()
	var nCol := getNCol()
	var nRow := getNRow()
	var nScale := 1.0
	var margin := 35.0
	var win := GameUtils.getWinSize(self)
	var width := win.x - margin * 2
	var height := win.y * 0.45
	var maxItems := getMaxItems()
	if nItems > maxItems:
		var multiplier := float(maxItems) / nItems
		nCol = ceili(nCol / multiplier)
		nRow = ceili(nRow / multiplier)
		nScale = multiplier
	var dx := width / nCol
	var dy := height / nRow
	_gridArgs = [dx, dy, nCol, nRow]
	for item in items:
		if not item:
			continue
		var cell := ItemCell.create()
		cell.setID(item.getID())
		cell.setAmount(item.getAmount())
		cell.scale = Vector2(nScale, nScale)
		cell.setItemClickedCallback(func(c: ItemCell):
			_hintDelegate.showItemHintAtNode(c.getID(), 5, c.getImgItem(), 50))
		formatItemCell(cell)
		_getItemsParent().add_child(cell)
		_items.append(cell)
	_layoutItems()


var _gridArgs: Array = []


## setItems runs before the layer is in the tree (size unknown): laid out again once it is
func _layoutItems() -> void:
	if not _gridArgs.is_empty():
		EventUiUtils.layoutGrid(_items, getCenterPoint(), _gridArgs[0], _gridArgs[1], _gridArgs[2], _gridArgs[3])


func _ready() -> void:
	_layoutItems.call_deferred()


## cells are children of this layer in JS (this.addChild); the root node is full screen here
func _getItemsParent() -> Control:
	return self


func formatItemCell(cell: ItemCell) -> void:
	EventRewardUtils.formatItemCell(cell, Vector2(100, 100))


func appendItems(items: Array) -> void:
	if items.is_empty():
		return
	_itemsData.append_array(items.map(_toReward))
	_clearItems()
	_addItems(_itemsData)


## Cocos point in this layer (y up)
func getCenterPoint() -> Vector2:
	var s := _layerSize()
	return Vector2(s.x * 0.5, s.y * 0.33)


func _layerSize() -> Vector2:
	return size if size != Vector2.ZERO else GameUtils.getWinSize(self)


func getMaxItems() -> int:
	return MAX_ITEMS


func getNCol() -> int:
	return 4


func getNRow() -> int:
	return 3


func setDelegate(layer: Object) -> void:
	_delegate = layer


## JS getDelegate checks the event 22 / 27 / 30 / 33 / 35 popups first. Events register a provider here
## (Callable -> Object or null) so this layer (used by mail) does not depend on the event code.
static var eventDelegateProviders: Array[Callable] = []


static func addEventDelegateProvider(provider: Callable) -> void:
	if not eventDelegateProviders.has(provider):
		eventDelegateProviders.append(provider)


func getDelegate() -> Object:
	for p in eventDelegateProviders:
		var d = p.call()
		if is_instance_valid(d):
			return d
	return _delegate

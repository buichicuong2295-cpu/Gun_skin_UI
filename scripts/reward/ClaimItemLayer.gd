## ClaimItemLayer — ported from src/reward/view/ClaimItemLayer.js (layout Res.CLAIM_ITEM_LAYER_CCS)
## "You got" layer: items on a 5-column GridView, 25 per page; claim (button / tap anywhere / back key) flies them to
## their destination node (setDesNode) or the inventory button, then shows the next page or hides.
## Tapping an item shows its hint. On hide: callback, then inventory + profile refresh.
class_name ClaimItemLayer
extends BaseNode

const N_ROWS := 5
const N_COLS := 5
const N_CELLS := N_ROWS * N_COLS
const Z_ORDER_HINT := 100

var _cellsQueue: Array = []
var _maxCells := 25
var _nodeItems: Control = null
var _isReadyForCollect := false
var _claimEffectEnabled := true
var _desNodes := {}
var _items: Array = []  # RewardItemData[]
var _grid: GridView = null
var _bgr: ColorRect = null
var _bgrOpacity := 0.9
var _isShowing := false
var _isHiding := false
var callback: Callable
var _hintDelegate: ItemHintDelegate = null

var _imgTitle: Control
var _txtTitle: Label
var _txtClaim: Label
var _btnClaim: BaseButton
var _btnInventory: BaseButton


static func create() -> ClaimItemLayer:
	return ClaimItemLayer.new()


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_initBgr()
	_initCCS()
	_initGrid()
	_initEvents()
	_hintDelegate = ItemHintDelegate.new(_getHintParent(), Z_ORDER_HINT)
	# drawn above the popups added after it (z_index): it takes their taps too, as the Cocos zOrder
	tree_entered.connect(func(): PopupManager.keepInputAbove(self))


## the grid goes to (width * 0.5, height * 0.4) once the stretched layout has a size (out of the tree it has none)
func _ready() -> void:
	if _grid:
		_grid.position = Vector2(_rootNode.size.x * 0.5, _rootNode.size.y * 0.6)


func _getHintParent() -> Node:
	return self


func _getCCSFile() -> String:
	return Res.CLAIM_ITEM_LAYER_CCS


## UIUtils.addBlackLayer(this) at opacity 0.9; it takes every tap (meow.event.addTouchEventListener -> claim)
func _initBgr() -> void:
	_bgr = ColorRect.new()
	_bgr.name = "_bgr"
	_bgr.color = Color.BLACK
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	_bgr.modulate.a = 0.9
	_bgrOpacity = 0.9
	add_child(_bgr)


func _initCCS() -> void:
	syncAllChild(_getCCSFile())
	_imgTitle = ui("_imgTitle")
	_txtTitle = ui("_txtTitle")
	_txtClaim = ui("_txtClaim")
	_btnClaim = ui("_btnClaim")
	_btnInventory = ui("_btnInventory")
	_txtClaim.text = Localization.text("TXT_CLAIM")
	_btnInventory.visible = false
	_initNodeItems()
	_localize()


func _initNodeItems() -> void:
	_nodeItems = Control.new()
	_nodeItems.name = "_nodeItems"
	_nodeItems.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nodeItems.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_nodeItems)


func _localize() -> void:
	Utility.reloadImageTexture(_imgTitle, "ChucMung.png")
	if _txtTitle:
		_txtTitle.text = Localization.text("TXT_TITLE_REWARD")


func getBtnInventory() -> BaseButton:
	return _btnInventory


func setDesNode(node: CanvasItem, itemID: int) -> void:
	if node:
		_desNodes[itemID] = node


func _initGrid() -> void:
	_grid = GridView.create()
	_grid.setMaxColumn(N_COLS)
	_grid.setMargin(12)
	_grid.setDelegate(self)
	_rootNode.add_child(_grid)
	_grid.pivot_offset = Vector2.ZERO
	_grid.position = Vector2(_rootNode.size.x * 0.5, _rootNode.size.y * 0.6)  # (width * 0.5, height * 0.4) y up
	setMaxCells(N_CELLS)


func _initEvents() -> void:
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
	elif sender == _btnInventory:
		_onBtnInventoryClicked()


func _onBtnClaimClicked() -> void:
	if not _claimEffectEnabled:
		hide_layer()
		return
	if not _isReadyForCollect:
		_setBtnClaimVisible(false)
		_setBtnInventoryVisible(true)
		_collectItems()


func _collectItems() -> void:
	_isReadyForCollect = true
	var items := getItems()
	var delay := 0.0
	for i in items.size():
		var item = items[i]
		if not item:
			continue
		var itemID: int = item.getID()
		delay = i * 0.2
		var desNode: CanvasItem = _desNodes.get(itemID, _btnInventory)
		if not is_instance_valid(desNode):
			desNode = _btnInventory
		RewardActions.collectItem(itemID, item.getAmount(), GameUtils.getWorldPosition(item), desNode, _nodeItems, delay)
		RewardActions.scaleFadeOut(item, 0.1, delay)
	var t := create_tween()
	t.tween_interval(delay + 1.5)
	t.tween_callback(_onItemsCollected)


func _onItemsCollected() -> void:
	_setBtnInventoryVisible(false)
	if not _loadNextItems():
		hide_layer()
	_isReadyForCollect = false


func _onBtnInventoryClicked() -> void:
	pass


## items: RewardItemData[]
func setItems(items: Array) -> void:
	_items = items.duplicate()
	if items.is_empty():
		return
	_cellsQueue = []
	for item in items:
		if item:
			_cellsQueue.append(createItem(item))
	adjustItems()
	var isSuccess := _loadNextItems()
	_setBtnClaimVisible(not isSuccess)


func createItem(item: RewardItemData) -> ItemCell:
	var cell := ItemCell.create()
	cell.setID(item.getID())
	cell.setAmount(item.getAmount())
	cell.setDays(item.getDays())
	cell.setItemClickedCallback(func(c: ItemCell):
		_hintDelegate.showItemHintAtNode(c.getID(), 5, c.getImgItem(), 50))
	adjustItem(cell)
	return cell


func adjustItem(_item: ItemCell) -> void:
	pass


func adjustItems() -> void:
	pass


func setHideCallback(cb: Callable) -> void:
	callback = cb


func disableClaimEffect() -> void:
	_claimEffectEnabled = false


func _popCellsFromQueue() -> Array:
	var cells := []
	for i in _maxCells:
		if _cellsQueue.is_empty():
			break
		cells.append(_cellsQueue.pop_front())
	return cells


func _setBtnClaimVisible(v: bool) -> void:
	RewardActions.stop(_btnClaim)
	if v:
		_btnClaim.scale = Vector2.ONE
		RewardActions.scaleIn(_btnClaim, 0.1)
	elif _btnClaim.scale.x > 0:
		RewardActions.scaleOut(_btnClaim, 0.1)


func _setBtnInventoryVisible(v: bool) -> void:
	_btnInventory.visible = v


func _loadNextItems() -> bool:
	if not _grid:
		return false
	var cells := _popCellsFromQueue()
	if cells.is_empty():
		_grid.setCells(null)
		return false
	_grid.setCells(cells)
	return true


func onGridLoadCellsDone(_sender) -> void:
	_setBtnClaimVisible(true)


func setMaxCells(maxcells: int) -> void:
	_maxCells = maxcells


func getItems() -> Array:
	return _grid.getCells()


## show()
func show_layer() -> void:
	if _isShowing or _isHiding:
		return
	visible = true
	_isShowing = true
	playShowAnimation(func(): _isShowing = false)
	_bgr.modulate.a = 0
	_bgr.create_tween().tween_property(_bgr, "modulate:a", _bgrOpacity, 0.2)


func playShowAnimation(cb: Callable) -> void:
	ActionGame.showPopup(_rootNode, cb)


## hide()
func hide_layer() -> void:
	if _isShowing or _isHiding:
		return
	_isHiding = true
	ActionGame.hidePopup(_rootNode, _onHideDone)
	_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)


func _onHideDone() -> void:
	_isHiding = false
	if callback.is_valid():
		callback.call()
	sendUpdateProfile()
	queue_free()


func setTitle(title: String) -> void:
	_txtTitle.text = title


func sendUpdateProfile() -> void:
	LobbyModule.getInstance().sendUpdateInventory()
	if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
		LobbyModule.getInstance().call("sendUpdateProfileUserInfo")

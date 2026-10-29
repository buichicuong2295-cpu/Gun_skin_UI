## ItemCell — ported from src/reward-item/view/ItemCell.js (layout Res.ITEM_CELL_CCS)
## One reward item: icon + amount (+ days). UIUtils.setContainer(this, _pnlBackground): the cell takes the panel's
## size and anchor (0.5, 0.5), so this node is the Cocos node itself — zero size, its origin is the cell centre.
## Place it with position (Godot coords of the centre); getContentSize() is the Cocos width / height.
## Blind box (gun / wings, not insured): "new" tag (Ccs.BlindBoxTagNew) while InventoryManager has new skin ids;
## BLIND_BOX_INFO_UPDATE reloads the box icon (keeps its size) and the tag.
class_name ItemCell
extends BaseNode

const IID := ItemConstants.ITEM_ID

var _id: int = 0
var _amount: float = 0
var _days: int = 0
var _size = null
var _maxChar := 4

var _pnlBackground: Control
var _imgBgr: TextureRect
var _imgItem: TextureRect
var _txtDays: Label
var _txtAmount: Label
var _background: TextureRect = null
var _tagNewBlindBox: BaseNode = null


static func create() -> ItemCell:
	var cell := ItemCell.new()
	cell._initCCS()
	return cell


## ItemCell.createWithData(item, textColor, textOutline {color, size})
static func createWithData(item, textColor = null, textOutline = null) -> ItemCell:
	var cell := create()
	cell.setID(item.getID())
	cell.setAmount(item.getAmount())
	if item.has_method("getDays"):
		cell.setDays(item.getDays())
	if textColor is Color:
		LabelStyle.setTextColor(cell._txtAmount, textColor)
	if textOutline is Dictionary and textOutline.has("color"):
		LabelStyle.enableOutline(cell._txtAmount, textOutline["color"], textOutline.get("size", 1))
	cell.setItemTouched(false)
	return cell


func _initCCS() -> void:
	syncAllChild(Res.ITEM_CELL_CCS)
	size = Vector2.ZERO
	LayoutUtils.freezeAnchors(_rootNode)  # laid out before entering the tree
	_pnlBackground = ui("_pnlBackground")
	_imgBgr = ui("_imgBgr")
	_imgItem = ui("_imgItem")
	_txtDays = ui("_txtDays")
	_txtAmount = ui("_txtAmount")
	_pnlBackground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _txtAmount:
		_txtAmount.text = "x0"
	if _txtDays:
		_txtDays.visible = false
		_txtDays.text = "0d"
	_imgBgr.visible = false


func getMaxChar() -> int: return _maxChar
func setMaxChar(value: int) -> void: _maxChar = value
func getID() -> int: return _id
func getAmount() -> float: return _amount
func getDays() -> int: return _days
func getTxtAmount() -> Label: return _txtAmount
func getImgItem() -> TextureRect: return _imgItem
func getScaleIMG() -> float: return _imgItem.scale.x


## the Cocos content size (= _pnlBackground)
func getContentSize() -> Vector2:
	return _pnlBackground.size


## onEnter: CUSTOM_EVENT.BLIND_BOX_INFO_UPDATE (removed on exit)
func _enter_tree() -> void:
	EventBus.addListenerToNode(self, CustomEvent.BLIND_BOX_INFO_UPDATE, func(_v): _onBlindBoxInfoUpdate())


func reset() -> void:
	UIUtils.setCocosY(_imgBgr, _pnlBackground.size.y * 0.5)


func setID(itemID) -> void:
	_id = int(itemID) if itemID != null else 0
	_imgItem.set_meta(&"itemID", _id)
	var itemFile := ItemUtils.getItemImage(_id)
	if itemFile == "":
		return
	Utility.reloadImageTexture(_imgItem, itemFile)
	_setScaleItem(_id)
	_checkAndAddTagNewBlindBox()


func setIcon(file: String, s: float, itemID: int) -> void:
	_imgItem.scale = Vector2(s, s)
	_imgItem.set_meta(&"itemID", itemID)
	Utility.reloadImageTexture(_imgItem, file)


func updateID(itemID) -> void:
	_id = int(itemID) if itemID != null else 0
	_imgItem.set_meta(&"itemID", _id)
	setItemSize(_size)


func setItemSize(s: Vector2) -> void:
	_size = s
	var center := _pnlBackground.position + _pnlBackground.pivot_offset
	_pnlBackground.size = s
	_pnlBackground.pivot_offset = s * 0.5
	_pnlBackground.position = center - s * 0.5
	var itemSize := s * 0.87
	if ItemUtils.getItemImage(_id) == "":
		return
	_imgItem.scale = Vector2.ONE
	var k: float = min(itemSize.x / _imgItem.size.x, itemSize.y / _imgItem.size.y)
	UIUtils.setCocosWidth(_imgItem, _imgItem.size.x * k)
	UIUtils.setCocosHeight(_imgItem, _imgItem.size.y * k)
	LabelStyle.setAnchorPoint(_txtAmount, 0.5, 0.5)
	LabelStyle.setTextColor(_txtAmount, Color.WHITE)
	LabelStyle.enableOutline(_txtAmount, Color("#6a200f"), 2)
	TextUtils.fitTextWidth(_txtAmount, s.x * 0.87)
	_centerAmount(s.x * 0.5, s.y * 0.35)
	UIUtils.setCocosX(_imgItem, s.x * 0.5)
	UIUtils.setCocosY(_imgItem, s.y * 0.65)
	_syncTagNewBlindBoxLayout()


func _setScaleItem(itemId: int) -> void:
	_imgBgr.scale = Vector2.ONE
	Utility.reloadImageTexture(_imgBgr, "room_item_slot.png")
	var s := 1.0
	match itemId:
		IID.CC_MAGIC_CARD:
			s = 0.7
		IID.EVENT_24_TICKET, IID.BLIND_BOX_GUN_SKIN_FRAGMENT:
			s = 0.5
		IID.NARUTO_WINGS:
			s = 0.6
		IID.EVENT15_PIGGY_TOKEN:
			Utility.reloadImageTexture(_imgBgr, "piggy_bank_token_container.png")
			setBgrVisible(true)
			return
		_:
			if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.GUN_SKIN):
				s = 0.75
			elif ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.GUILD_MEDAL):
				s = 0.85
	_imgItem.scale = Vector2(s, s)
	_syncTagNewBlindBoxLayout()


func _onBlindBoxInfoUpdate() -> void:
	if ItemsManager.getInstance().checkItemGroup(_id, ItemConstants.GROUP.BLIND_BOX):
		# reloadImageTextureWithOldSize: setItemSize shrank the icon by its size, a reload would grow it back
		var old := _imgItem.size
		UIUtils.loadTexture(_imgItem, ItemUtils.getItemImage(_id))
		UIUtils.setCocosWidth(_imgItem, old.x)
		UIUtils.setCocosHeight(_imgItem, old.y)
	_checkAndAddTagNewBlindBox()


func _checkAndAddTagNewBlindBox() -> void:
	_removeTagNewBlindBox()
	if _id != IID.BLIND_BOX_GUN and _id != IID.BLIND_BOX_WINGS:
		return
	var info := BlindBoxManager.getInstance().getBlindBoxData()
	if info and info.getIsInsured(_id):
		return
	if InventoryManager.getInstance().getNewSkinIds().size() > 0:
		_tagNewBlindBox = BaseNode.new()
		_tagNewBlindBox.syncAllChild(Ccs.BlindBoxTagNew)
		_tagNewBlindBox.name = "BlindBoxTagNew"
		_imgItem.add_child(_tagNewBlindBox)
		_syncTagNewBlindBoxLayout()


## the tag at (80 %, top) of the icon, scaled by min(w, h) / 100
func _syncTagNewBlindBoxLayout() -> void:
	if not is_instance_valid(_tagNewBlindBox) or not is_instance_valid(_imgItem):
		return
	var sz := _imgItem.size
	_tagNewBlindBox.scale = Vector2.ONE * (minf(sz.x, sz.y) / 100.0)
	_tagNewBlindBox.position = Vector2(sz.x * 0.8, 0)  # cocos (w * 0.8, h)


func _removeTagNewBlindBox() -> void:
	if is_instance_valid(_tagNewBlindBox):
		_tagNewBlindBox.get_parent().remove_child(_tagNewBlindBox)
		_tagNewBlindBox.queue_free()
	_tagNewBlindBox = null


func setImgBgr(file: String, s: float) -> void:
	_imgBgr.visible = true
	_imgBgr.scale = Vector2(s, s)
	Utility.reloadImageTexture(_imgBgr, file)


func setAmount(itemAmount) -> void:
	_amount = float(itemAmount) if itemAmount != null else 0.0
	_txtAmount.text = GameUtils.formatTextAmountItem(_id, _amount, _maxChar)
	_txtAmount.visible = _amount > 0
	_refitAmount()


func setDays(days) -> void:
	_days = int(days) if days != null else 0
	if not is_instance_valid(_txtDays):
		return
	_txtDays.visible = _days > 0
	_txtDays.text = str(_days) + "d"


func setBgrVisible(v: bool) -> void:
	_imgBgr.visible = v


func setTxtAmountFontSize(fontSize: int) -> void:
	LabelStyle.setFontSize(_txtAmount, fontSize)
	_refitAmount()


func setItemTouched(b: bool) -> void:
	_pnlBackground.mouse_filter = Control.MOUSE_FILTER_STOP if b else Control.MOUSE_FILTER_IGNORE


## callback(cell) on tap of the icon (initPressableWidget)
func setItemClickedCallback(callback: Callable) -> void:
	if not callback.is_valid():
		return
	_imgItem.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgItem.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			callback.call(self))


## setItemTouchCallback(enable, callback(sender=_imgItem, type)): only the release is reported here
func setItemTouchCallback(enable: bool, callback: Callable) -> void:
	if not callback.is_valid():
		return
	_imgItem.set_meta(&"id", _id)
	_imgItem.mouse_filter = Control.MOUSE_FILTER_STOP if enable else Control.MOUSE_FILTER_IGNORE
	_imgItem.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			callback.call(_imgItem, 2))  # ccui.Widget.TOUCH_ENDED


func setAlignVerticalCenter() -> void:
	LabelStyle.setAnchorPoint(_txtAmount, 0.5, 0.5)
	LabelStyle.setTextColor(_txtAmount, Color.WHITE)
	LabelStyle.enableOutline(_txtAmount, Color("#6a200f"), 2)
	LabelStyle.setFontSize(_txtAmount, 26)
	_centerAmount(_pnlBackground.size.x * 0.5, _amountCocosY())

	LabelStyle.setAnchorPoint(_imgItem, 0.5, 0)
	UIUtils.setCocosY(_imgItem, _amountCocosY())
	_imgBgr.scale = Vector2.ONE

	var s := 0.55
	match _id:
		IID.GEM, IID.GOLD, IID.MEDAL:
			s = 0.5
		IID.EVT03_TOKEN:
			s = 0.7
		IID.EVT04_TOKEN:
			s = 0.6
		IID.EVENT14_TOKEN:
			s = 0.5
		IID.EVENT_21_TOKEN:
			UIUtils.setCocosY(_imgItem, _amountCocosY() - 8)
			s = 0.8
		IID.EVENT_22_TOKEN, IID.EVENT16_FRUIT_BASKET:
			s = 0.5
		IID.MEMBER_SHIP_TOKEN, IID.EVENT_36_TOKEN:
			s = 1
		IID.EVENT_27_TOKEN, IID.EVENT_32_TOKEN:
			s = 0.7
		IID.EVENT_30_TOKEN:
			s = 0.8
		IID.EVENT15_PIGGY_TOKEN:
			_imgBgr.scale = Vector2(0.7, 0.7)
			UIUtils.setCocosY(_imgBgr, _pnlBackground.size.y * 0.4)
			s = 0.35
	_imgItem.scale = Vector2(s, s)


func addBackground(file: String, s: float = 1.0) -> void:
	_background = TextureRect.new()
	_background.texture = ResMgr.getTexture(file)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _background.texture:
		_background.size = _background.texture.get_size()
	_background.pivot_offset = _background.size * 0.5
	_background.scale = Vector2(s, s)
	_background.position = _pnlBackground.size * 0.5 - _background.pivot_offset
	_background.show_behind_parent = true
	_pnlBackground.add_child(_background)
	_pnlBackground.move_child(_background, 0)


## _txtAmount.y = y (Cocos, panel space) once setAlignVerticalCenter / setItemSize centred the label
func setAmountY(y: float) -> void:
	_centerAmount(_pnlBackground.size.x * 0.5, y)


func getAmountY() -> float:
	return _amountCocosY()


## _imgItem.getContentSize()
func getImgItemSize() -> Vector2:
	return _imgItem.size


# ──────────────────────── Amount label (centred once setAnchorPoint(0.5, 0.5) ran) ────────────────────────

func _amountCocosY() -> float:
	return _pnlBackground.size.y - (_txtAmount.position.y + _txtAmount.pivot_offset.y)


## keep the amount label centred on a Cocos point of the panel while its text / font changes
func _centerAmount(x: float, y: float) -> void:
	_txtAmount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_txtAmount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_txtAmount.set_anchors_preset(Control.PRESET_TOP_LEFT)
	Utility.setCenter(_txtAmount, Vector2(x, y), _pnlBackground.size.y)
	_txtAmount.set_meta(&"_centered", true)


func _refitAmount() -> void:
	if _txtAmount.has_meta(&"_centered"):
		Utility._recenter(_txtAmount)

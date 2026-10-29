## BlindBoxInfoPopup — ported from src/game/blind-box/view/BlindBoxInfoPopup.js (layout Ccs.BlindBoxInfoPopup)
## What a blind box can give: the note ("open <box> to get one of ...", or "100% insured"), a 3-column grid of
## InventoryItemUI (secret / eternal / super mode / exp first; released secret skins not owned are added), from the
## top of the (hidden) secret card. Refreshes the note on BLIND_BOX_INFO_UPDATE.
## The "new" tag on the skins in InventoryManager's new skin ids (skin state of the inventory list), sorted first.
class_name BlindBoxInfoPopup
extends PopupBehavior

const COLS := 3
const DX := 40.0
const DY := 25.0

var _boxId := 0
var _scroll: ScrollList = null
var _cells: Array = []


func _init() -> void:
	super()
	syncAllChild(Ccs.BlindBoxInfoPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	ui("_txtSecret").visible = false
	var sv := ui("_scrollViewItem") as ScrollContainer
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.visible = false
	_scroll = ScrollList.new()
	_scroll.separation = 0
	ui("_imgPopup").add_child(_scroll)


func _ready() -> void:
	super()
	syncSecretAttribute()
	EventBus.addListenerToNode(self, CustomEvent.BLIND_BOX_INFO_UPDATE, func(_v = null): setBoxText(_boxId))


## the grid starts at the secret card's top (the card stays hidden), down to the list's bottom
func _layoutScroll() -> void:
	var sv: Control = ui("_scrollViewItem")
	var card: Control = ui("_imgSecretCard")
	var ps := (sv.get_parent() as Control).size
	var bottom := sv.anchor_top * ps.y + sv.offset_bottom
	var top := card.anchor_top * ps.y + card.offset_top
	var left := sv.anchor_left * ps.x + sv.offset_left
	_scroll.position = Vector2(left, top)
	_scroll.size = Vector2(sv.offset_right - sv.offset_left, bottom - top)


func setBoxId(boxId: int) -> void:
	_boxId = boxId
	ui("_imgSecretCard").visible = false
	_layoutScroll()
	var box := BlindBoxManager.getInstance().getBlindBoxData().getBoxInfo(boxId)
	var items := []
	var secretId := 0
	for r in (box.getRewards() if box else []):
		items.append(ItemData.create(r.getID(), r.getAmount(), r.getAmount() * 0.5 * 86400))
		if BlindBoxManager.hasAttribute(ItemsManager.getInstance().getItemConfig(r.getID()), ItemConstants.ATTRIBUTE_TYPE.SECRET_SKIN):
			secretId = r.getID()
	setBoxText(boxId)
	syncItems(items)
	if secretId:
		Utility.reloadImageTexture(ui("_imgSecret"), ItemUtils.getItemImage(secretId))


func _setRich(n: String, s: String) -> void:
	var t = ui(n)
	if t is Label:
		t = HtmlText.createFromText(t, true)
	if t != null and t.has_method(&"setString"):
		t.setString(s)


func setBoxText(boxId: int) -> void:
	var info := BlindBoxManager.getInstance().getBlindBoxData()
	if boxId in [ItemConstants.ITEM_ID.BLIND_BOX_GUN, ItemConstants.ITEM_ID.BLIND_BOX_WINGS] and info.getIsInsured(boxId):
		var tag := "<img src=#txt_100%_golden.png scale=0.9>"
		_setRich("_txtNote", "<font outline=#562F1F,2 size=24 color=#FCCE00 >%s</font>" %
			Localization.text("txt_blind_box_insured").replace("{1}", tag))
		return
	var config := ItemsManager.getInstance().getItemConfig(boxId)
	var note := Localization.text("txt_blind_box_note") \
		.replace("{1}", "<font outline=#562F1F,2 size=22 color=#FCCE00 > %s </font>" % (config.getName() if config else "")) \
		.replace("{2}", "<img src=#%s scale=0.35>" % ItemUtils.getItemImage(boxId))
	_setRich("_txtNote", note)


static func _priority(config: ItemConfigData) -> int:
	var order := [ItemConstants.ATTRIBUTE_TYPE.SECRET_SKIN, ItemConstants.ATTRIBUTE_TYPE.ETERNAL_ITEM,
		ItemConstants.ATTRIBUTE_TYPE.BONUS_USE_ITEM_SUPER_MODE, ItemConstants.ATTRIBUTE_TYPE.BONUS_EXP]
	for i in order.size():
		if BlindBoxManager.hasAttribute(config, order[i]):
			return i
	return -1


## + the released secret skins (an eternal skin in the list or owned has one) not owned; no boxes; new skins first,
## then the priority sort (stable)
static func sortItems(items: Array) -> Array:
	var im := ItemsManager.getInstance()
	var ids := items.map(func(it): return it.getId())
	var secretIds := []
	for it in items:
		var c := im.getItemConfig(it.getId())
		if BlindBoxManager.hasAttribute(c, ItemConstants.ATTRIBUTE_TYPE.ETERNAL_ITEM) and c.getSecretId() > 0:
			secretIds.append(c.getSecretId())
	for it in InventoryUtils.getItemsInventoryByGroup(ItemConstants.GROUP.CONSUMABLE):
		var c := im.getItemConfig(it.getId())
		if c == null or not c.getCategory() in [ItemConstants.CATEGORY.GUN_SKIN, ItemConstants.CATEGORY.WING]:
			continue
		if it.isAvailable() and BlindBoxManager.hasAttribute(c, ItemConstants.ATTRIBUTE_TYPE.ETERNAL_ITEM) and c.getSecretId() > 0:
			secretIds.append(c.getSecretId())
	for c in im._configs.values():
		if not BlindBoxManager.hasAttribute(c, ItemConstants.ATTRIBUTE_TYPE.SECRET_SKIN):
			continue
		var sid: int = c.getId()
		var owned := im.getItemInventory(sid)
		var has := owned != null and (owned.getAmount() > 0 or owned.getExp() > 0)
		if not has and not sid in ids and sid in secretIds:
			items.append(ItemData.create(sid, 10, 10))
	var out := items.filter(func(it):
		var c := im.getItemConfig(it.getId())
		return c != null and c.getGroup() != ItemConstants.GROUP.BLIND_BOX)
	# sort new
	var newSkinIds := InventoryManager.getInstance().getNewSkinIds()
	ItemsManager._stableSort(out, func(a, b) -> float:
		return int(b.getId() in newSkinIds) - int(a.getId() in newSkinIds))
	ItemsManager._stableSort(out, func(a, b) -> float:
		return _priority(im.getItemConfig(a.getId())) - _priority(im.getItemConfig(b.getId())))
	return out


func syncItems(items: Array) -> void:
	items = sortItems(items)
	if not _scroll.is_inside_tree():
		await ready
	_scroll.clear_items()
	_cells = []
	var cell := InventoryItemUI.SIZE
	var w := _scroll.size.x
	# CKTableViewDelegate.align: the 3 columns centred in the slot (the view's width); H_ALIGN.LEFT starts a short last
	# row at the full rows' first column
	var bx := (w - (cell.x * COLS + DX * (COLS - 1))) * 0.5 + cell.x * 0.5
	var rows := ceili(float(items.size()) / COLS)
	for r in rows:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(w, cell.y + DY)
		row.size = row.custom_minimum_size
		_scroll.add_item(row)
		for c in COLS:
			var i := r * COLS + c
			if i >= items.size():
				break
			var ui_ := InventoryItemUI.new()
			row.add_child(ui_)
			ui_.setInfo(items[i], i)
			ui_.enableTxtEternal()
			ui_.setIsNew(InventoryManager.getInstance().isNewSkin(items[i].getId()))  # customizeCell
			ui_.position = Vector2(bx + c * (cell.x + DX), DY + cell.y * 0.5)
			_cells.append(ui_)


func getCells() -> Array:
	return _cells


func syncSecretAttribute() -> void:
	var c := ItemsManager.getInstance().getItemConfig(ItemConstants.ITEM_ID.TANJIRO_SECRET_GUN)
	if c:
		_setRich("_txtSecretAttribute", InventoryUtils.getAttributesDescription(c))

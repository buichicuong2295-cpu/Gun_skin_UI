## ExchangeSkinPopup — ported from src/game/replaceItems/exchange-gun-skin/ExchangeSkinPopup.js (layout Ccs.ExchangeSkinPopup)
## + ExchangeSkinItem.js (inner class SkinItem, layout Ccs.ExchangeSkinItem)
## "Your gun skins were upgraded / exchanged": the new skins in rows of 3 (scrolling; secret, eternal, bonus gold,
## super mode, bonus exp first), each with "upgrade" / "exchange" and its old name (struck when upgraded);
## the rewards at the bottom (tap = hint); claim closes.
## TODO(GĐ4): ItemConfigData.getOldNameName (the upgraded skin's old name): the new name is shown struck instead.
class_name ExchangeSkinPopup
extends PopupBehavior

const POPUP_NAME := "ExchangeSkinPopup"
const ROW_H := 260.0

var _rewards: Array = []
var _skins: Array = []
var _scroll: ScrollList = null
var _hint: ItemHintDelegate = null


static func showPopup(upgrades: Array, exchanges: Array, rewards: Array) -> ExchangeSkinPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var p := ExchangeSkinPopup.new()
	p.name = POPUP_NAME
	p.z_index = 50
	parent.add_child(p)
	p.setInfo(upgrades, exchanges, rewards)
	p.show_popup()
	return p


func _init() -> void:
	super()
	syncAllChild(Ccs.ExchangeSkinPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_btnClaim") as BaseButton).pressed.connect(_onBtnCloseClicked)
	(ui("_txtClaim") as Label).text = Localization.text("txt_claim")
	(ui("_txtReward") as Label).text = Localization.text("txt_exchange_gun_reward")
	var note = ui("_txtNote")
	if note is Label:
		note = HtmlText.createFromText(note, true)
	if note and note.has_method(&"setString"):
		note.setString(Localization.text("txt_exchange_gun_skin"))
	var sv := ui("_scrollView") as ScrollContainer
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll = ScrollList.new()
	_scroll.size = Vector2(sv.offset_right - sv.offset_left, sv.offset_bottom - sv.offset_top)
	_scroll.custom_minimum_size = _scroll.size  # (the ScrollContainer sizes its children)
	sv.add_child(_scroll)
	_hint = ItemHintDelegate.new(ui("_imgPopup"))


func setInfo(upgrades: Array, exchanges: Array, rewards: Array) -> void:
	setRewards(ItemGiftData.createFromDataGifts(rewards))
	setSkins(upgrades, exchanges)


func setRewards(items: Array) -> void:
	for r in _rewards:
		r.queue_free()
	_rewards = []
	var box: Control = ui("_imgRewardContainer")
	for g in items:
		var cell := ItemCell.create()
		cell.setID(g.getID())
		cell.setAmount(g.getAmount())
		cell.setAlignVerticalCenter()
		cell.setItemTouchCallback(true, func(sender, _type): _onRewardTouched(sender))
		EventRewardUtils.formatItemCell(cell, Vector2(50, 50))
		box.add_child(cell)
		_rewards.append(cell)
	EventUiUtils.layoutHorizontal(_rewards, Vector2(box.size.x * 0.5, box.size.y * 0.75), 90)


func _onRewardTouched(sender: Control) -> void:
	var popup: Control = ui("_imgPopup")
	_hint.showItemHint(int(sender.get_meta(&"id", 0)), -1,
		popup.get_global_transform_with_canvas().affine_inverse() * sender.get_global_transform_with_canvas().origin, 20)


## the skins: upgrades then exchanges, sorted by attribute priority then id, 3 per row
func setSkins(upgrades: Array, exchanges: Array) -> void:
	_scroll.clear_items()
	_skins = []
	var entries := []
	for u in upgrades:
		entries.append({"info": u, "type": SkinItem.TYPE_UPGRADE})
	for e in exchanges:
		entries.append({"info": e, "type": SkinItem.TYPE_EXCHANGE})
	if entries.is_empty():
		return
	_sortEntries(entries)
	var w := _scroll.size.x
	var row: Control = null
	for i in entries.size():
		if i % 3 == 0:
			row = Control.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.custom_minimum_size = Vector2(w, ROW_H)
			row.size = row.custom_minimum_size
			_scroll.add_item(row)
		var item := SkinItem.create()
		var entry: Dictionary = entries[i]
		item.setData(ItemGiftData.createFromDataGifts([entry["info"].get("target", {})])[0],
			ItemGiftData.createFromDataGifts([entry["info"].get("source", {})])[0])
		item.setType(entry["type"])
		row.add_child(item)
		item.position = Vector2(w / 3.0 * (i % 3 + 0.5), ROW_H * 0.5)
		_skins.append(item)


func _sortEntries(entries: Array) -> void:
	var A := ItemConstants.ATTRIBUTE_TYPE
	var prio := [A.SECRET_SKIN, A.ETERNAL_ITEM, A.BONUS_GOLD, A.BONUS_USE_ITEM_SUPER_MODE, A.BONUS_EXP]
	var idx := func(e) -> int:
		var cfg := ItemsManager.getInstance().getItemConfig(int(e["info"].get("target", {}).get("itemId", 0)))
		if cfg == null:
			return -1
		var types: Array = cfg.getAttributes().map(func(a): return int(a.get("type", 0)))
		for i in prio.size():
			if types.has(prio[i]):
				return i
		return -1
	entries.sort_custom(func(a, b):
		var ia: int = idx.call(a)
		var ib: int = idx.call(b)
		if ia != ib:
			return ia < ib
		return int(a["info"].get("target", {}).get("itemId", 0)) < int(b["info"].get("target", {}).get("itemId", 0)))


func getSkins() -> Array: return _skins
func getRewards() -> Array: return _rewards


## ExchangeSkinItem: the new skin (an inventory cell with half a day per amount), "upgrade" / "exchange" mark, the old name
class SkinItem extends BaseNode:
	const TYPE_UPGRADE := 0
	const TYPE_EXCHANGE := 1

	var _newItem = null
	var _oldItem = null
	var _cell: InventoryItemUI = null

	static func create() -> SkinItem:
		var s := SkinItem.new()
		s.syncAllChild(Ccs.ExchangeSkinItem)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var placeholder: Control = s.ui("_item")
		var status: Control = s.ui("_imgStatus")
		# the layout's _item is a bare InventoryItemUI.tscn: a real InventoryItemUI takes its place, the status mark kept
		var statusPos := status.position
		status.get_parent().remove_child(status)
		status.owner = null
		s._cell = InventoryItemUI.new()
		EventUiUtils.adopt(s._cell, placeholder)
		s._cell.add_child(status)
		status.position = statusPos
		return s

	func setData(newItem, oldItem) -> void:
		_newItem = newItem
		_oldItem = oldItem
		_cell.setInfo(ItemData.create(newItem.getID(), newItem.getAmount(), newItem.getAmount() * 0.5 * 86400))

	func setType(type: int) -> void:
		Utility.reloadImageTexture(ui("_imgStatus"), "exchange_skin_icon_exchange.png" if type == TYPE_EXCHANGE else "exchange_skin_icon_upgrade.png")
		var name_ := ui("_txtOldName") as Label
		var line: Control = ui("_imgRedLine")
		var im := ItemsManager.getInstance()
		if type == TYPE_UPGRADE:
			var cfg = im.getItemConfig(_newItem.getID()) if _newItem else null
			name_.text = cfg.getName() if cfg else ""
			line.visible = true
			name_.reset_size()
			line.size.x = name_.size.x
		else:
			var cfg = im.getItemConfig(_oldItem.getID()) if _oldItem else null
			name_.text = cfg.getName() if cfg else ""
			line.visible = false

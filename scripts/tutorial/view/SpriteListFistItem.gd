## SpriteListFistItem — ported from src/game/tutorial/SpriteListFistItem.js
## The version 1 tutorial's gift items (the FREEMODE items in my inventory) in the gift popup: a grid of
## ButtonItemSkill (icon + amount) up to MAX_COL a row, 80 px apart, centred on this node (the imageEmo place);
## a tap shows the item's description in a callout, a 2nd tap on the same item hides it (no use, no auto use).
## A zero-size Control: JS positions are Cocos points around this node (y up).
class_name SpriteListFistItem
extends Control

const ITEM_SKILL_WIDTH := 70
const ITEM_SKILL_HEIGHT := 75
const MAX_COL := 5

var listItem: Array = []
var _tip: GuiCallOut = null
var _currentItemId := 0


func _init() -> void:
	name = "SpriteListFistItem"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_addTip()


func _addTip() -> void:
	_tip = GuiCallOut.create("")
	_tip.visible = false
	_tip.z_index = 1  # addChild(_tip, 100)
	add_child(_tip)


func setListItem(p_listItem: Array) -> void:
	listItem = p_listItem
	updateListSpriteItem()


func updateListSpriteItem() -> void:
	var nItem := listItem.size()
	var nCol := mini(MAX_COL, nItem)
	if nCol < 1:
		return
	var nRow := ceili(nItem / float(nCol))
	var dx := 80.0
	var dy := 80.0
	var yFirst := (nRow - 1) * dy / 2
	var xFirst := -(nCol - 1) * dx / 2
	for i in nItem:
		var item: ItemData = listItem[i]
		if item == null:
			continue
		var row := floori(i / float(nCol))
		var col := i % nCol
		var emo := ButtonItemSkill.new(item.getId(), item.getAmount())
		var pos := Vector2(xFirst + dx * col, yFirst - row * dy)
		emo.position = Vector2(pos.x, -pos.y) - emo.pivot_offset  # anchor (0.5, 0.5)
		add_child(emo)
		move_child(emo, _tip.get_index())  # under the tip
		# onTouchEndEvent / onTouchMovedEvent / onTouchCancelledEvent = no-op: drop the room's use / auto use
		for sig in [&"button_down", &"pressed", &"button_up"]:
			for c in emo.get_signal_connection_list(sig):
				emo.disconnect(sig, c["callable"])
		emo.button_down.connect(func():
			emo._scale(true)  # setPressedActionEnabled
			var itemId := emo.itemId
			if itemId == _currentItemId and _tip.visible:
				_tip.hide_callout()
			else:
				showTip(pos, itemId))
		emo.button_up.connect(func(): emo._scale(false))


## pos: the Cocos point of the item around this node
func showTip(pos: Vector2, itemId: int) -> void:
	_currentItemId = itemId
	if pos.x > 0:
		_tip.setType(GuiCallOut.TYPE_TOP_LEFT)
	else:
		_tip.setType(GuiCallOut.TYPE_TOP_RIGHT)
	_tip.position = Vector2(pos.x, -pos.y)
	var itemConfig := ItemsManager.getInstance().getItemConfig(itemId)
	var hint := itemConfig.getDescription() if itemConfig else ""  # fr.Localization.text(getDescription())
	_tip.setString(hint)
	_tip.show_callout()

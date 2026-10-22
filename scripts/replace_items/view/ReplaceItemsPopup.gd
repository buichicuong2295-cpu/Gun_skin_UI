## ReplaceItemsPopup — ported from src/game/replaceItems/replaceItemsPopup.js (layout Ccs.replaceItemsPopup)
## "These items were replaced": the old items (left) -> the new ones (right), 1 column (2 from 5 items); tap an item =
## its hint; OK: the new items fly to the inventory, then it closes. Showing it tells the server it was seen.
class_name ReplaceItemsPopup
extends PopupBehavior

var _removedWidgets: Array = []
var _rewardWidgets: Array = []
var _hint: ItemHintDelegate = null


static func showPopup(parent: Node, callback := Callable()) -> ReplaceItemsPopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var p := ReplaceItemsPopup.new()
	p.name = "replaceItemsPopup"
	p.z_index = 50
	parent.add_child(p)
	p.setHideCallback(callback)
	var m := ReplaceItemsManager.getInstance()
	if m.getItemsRemoved().is_empty() and m.getItemsReceived().is_empty():
		p._close()
		return null
	p.addItemsOld(m.getItemsRemoved())
	p.addItemsNew(m.getItemsReceived())
	m.finishedPopup()
	p.show_popup()
	return p


func _init() -> void:
	super()
	syncAllChild(Ccs.replaceItemsPopup)
	_initPopup()
	(ui("_root") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	for n in ["_txtTitle", "_txtDesc", "_txtItemsRemovedTitle", "_txtItemsNewTitle"]:
		if hasUi(n):
			var l := ui(n) as Label
			l.text = Localization.text(l.text)
	if hasUi("_txtClaim"):
		(ui("_txtClaim") as Label).text = Localization.text("txt_ok")
	GameUtils.initPressableWidget(ui("_layoutClaim"), toClose)
	_hint = ItemHintDelegate.new(ui("_root"))


func ovr_rootNode() -> Control:
	return ui("_root")


## OK: the old items fade, the new ones fly to the inventory button, then close
func toClose() -> void:
	var old: Control = ui("_itemsRemoved")
	old.create_tween().tween_property(old, "modulate:a", 0.0, 0.15)
	var lobby := ScreenMgr.getCurrScreen()
	var des: CanvasItem = lobby.ui("_btnInventory") if lobby is LobbyLayer else null
	if des:
		for w in _rewardWidgets:
			var c: Control = w
			var t := c.create_tween()
			var target: Vector2 = c.get_parent().get_global_transform_with_canvas().affine_inverse() * \
				des.get_global_transform_with_canvas().origin
			t.tween_property(c, "position", target, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			t.parallel().tween_property(c, "scale", Vector2.ONE * 0.5, 0.5)
	get_tree().create_timer(0.55).timeout.connect(func():
		if is_instance_valid(self):
			_onBtnCloseClicked())


func _onPressedItemWidget(widget: Control, itemId: int) -> void:
	var root: Control = ui("_root")
	_hint.showItemHint(itemId, -1, root.get_global_transform_with_canvas().affine_inverse() * widget.get_global_transform_with_canvas().origin)


func _addItems(grid: Control, items: Array) -> Array:
	var widgets := []
	for it in items:
		var w := ItemReward.create()
		w.setBgrVisible(false)
		w.setItem(it.getID(), it.getAmount())
		w.setPressedCallback(_onPressedItemWidget)
		grid.add_child(w)
		widgets.append(w)
	var maxCol := 2 if items.size() >= 5 else 1
	EventUiUtils.layoutGrid(widgets, Vector2(grid.size.x * 0.5, grid.size.y * 0.5), 120, 120, maxCol)
	return widgets


func addItemsOld(items: Array) -> void:
	for w in _removedWidgets:
		w.queue_free()
	_removedWidgets = _addItems(ui("_gridRemovedItems"), items)


func addItemsNew(items: Array) -> void:
	for w in _rewardWidgets:
		w.queue_free()
	_rewardWidgets = _addItems(ui("_gridNewItems"), items)


func getRemovedWidgets() -> Array: return _removedWidgets
func getRewardWidgets() -> Array: return _rewardWidgets

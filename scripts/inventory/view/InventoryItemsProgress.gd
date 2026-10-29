extends BaseNode
## InventoryItemsProgress — ported from InventoryItemsProgress.js
## The blind box piece progress of the inventory item info: "<have>/<needed>" on a bar, and the box the pieces make
## (tap: its contents, BlindBoxInfoPopup).
class_name InventoryItemsProgress

var _progressBarWidth := 0.0
var _progressBarWidthMin := 0.0
var _item: ItemCell = null
var _hint: ItemHintDelegate = null


static func create() -> InventoryItemsProgress:
	return InventoryItemsProgress.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.InventoryItemsProgress)
	var bar: Control = ui("_progressBar")
	_progressBarWidth = bar.size.x
	_progressBarWidthMin = _progressBarWidth * 0.05
	# the layout's _item is a bare ItemCell scene (its own slot frame + sample icon): an ItemCell (script) takes its
	# place, same spot (_containers (0.895, 0.57), y up) and scale (0.7)
	var holder: Control = ui("_item")
	var containers: Control = ui("_containers")
	_item = ItemCell.create()
	_item.name = "_item"
	_item.scale = holder.scale
	containers.add_child(_item)
	_item.position = Vector2(containers.size.x * holder.anchor_left, containers.size.y * holder.anchor_top)
	containers.remove_child(holder)
	holder.queue_free()
	# JS sets it on each setItemID (it replaces); a Godot connection adds up, so once here
	_item.setItemClickedCallback(_onItemPressed)
	setPercent(0)
	(ui("_txtProgress") as Label).text = ""


## setItemID(itemID): BlindBoxManager's exchange of the piece; hidden without one or without pieces
func setItemID(itemID: int) -> void:
	var exchange = BlindBoxManager.getInstance().getBlindBoxExchangeItem(itemID)
	var itemInfo := ItemsManager.getInstance().getItemInventory(itemID)
	if exchange and itemInfo and int(exchange["quantity"]) > 0:
		visible = true
		var quantity := int(exchange["quantity"])
		(ui("_txtProgress") as Label).text = "%d/%d" % [int(itemInfo.getAmount()), quantity]
		setPercent(minf(itemInfo.getAmount() / quantity, 1.0))
		_item.setID(int(exchange["boxId"]))
		_item.setAmount(0)
	else:
		visible = false


## a blind box: ItemHintDelegate opens its BlindBoxInfoPopup
func _onItemPressed(widget: ItemCell) -> void:
	if _hint == null:
		_hint = ItemHintDelegate.new(get_tree().current_scene if is_inside_tree() else self)
	_hint.showItemHintAtNode(widget.getID(), 0, widget, 50)


func setPercent(percent: float) -> void:
	percent = minf(percent, 1.0)
	var bar: Control = ui("_progressBar")
	var w := _progressBarWidth * percent
	if w < _progressBarWidthMin and percent > 0:
		w = _progressBarWidthMin
	bar.size.x = w
	bar.visible = w > 0

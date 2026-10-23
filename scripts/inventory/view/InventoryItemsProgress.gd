extends BaseNode
## InventoryItemsProgress — ported from InventoryItemsProgress.js
## The blind box piece progress of the inventory item info: "<have>/<needed>" on a bar, and the box the pieces make
## (tap: its hint).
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
	# the layout's _item is the ItemCell's place
	var holder: Control = ui("_item")
	_item = ItemCell.create()
	holder.add_child(_item)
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
		_item.setItemTouchCallback(true, func(sender: Control, _type: int): _onItemPressed(sender))
	else:
		visible = false


func _onItemPressed(sender: Control) -> void:
	if _hint == null:
		_hint = ItemHintDelegate.new(get_tree().current_scene if is_inside_tree() else self)
	_hint.showItemHintAtNode(_item.getID(), 0, sender, 50)


func setPercent(percent: float) -> void:
	percent = minf(percent, 1.0)
	var bar: Control = ui("_progressBar")
	var w := _progressBarWidth * percent
	if w < _progressBarWidthMin and percent > 0:
		w = _progressBarWidthMin
	bar.size.x = w
	bar.visible = w > 0

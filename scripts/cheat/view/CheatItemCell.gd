## CheatItemCell — ported from src/game/cheat/views/CheatMenu.js (CheatItemCell, layout Ccs.CheatItemCell)
## One cell of the cheat item picker: the item icon (an ItemCell, no amount / days / background), its name under it,
## the inventory button frame of its type (normal / secret / eternal...). The node's origin is the cell centre.
class_name CheatItemCell
extends BaseNode

var _itemCell: ItemCell = null


static func create() -> CheatItemCell:
	return CheatItemCell.new()


func _init() -> void:
	super()
	syncAllChild("res://scenes/ccs/game/cheat/ui/CheatItemCell.tscn")  # (Ccs.CheatItemCell left ccs.gd with the StudioX cheat layouts)
	_initUI()


## the layout's _itemCell is a bare ItemCell scene: an ItemCell (script) takes its place, same spot and scale
func _initUI() -> void:
	var holder: Control = ui("_itemCell")
	_itemCell = ItemCell.create()
	_itemCell.name = "itemCell"
	_itemCell.scale = holder.scale
	holder.get_parent().add_child(_itemCell)
	_itemCell.position = Vector2((ui("_root") as Control).size.x * holder.anchor_left,
		(ui("_root") as Control).size.y * holder.anchor_top)
	holder.queue_free()
	_itemCell.getTxtAmount().visible = false
	_itemCell._txtDays.visible = false
	_itemCell.setBgrVisible(false)
	_itemCell._pnlBackground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_setIgnore(self)


func _setIgnore(n: Node) -> void:
	for c in n.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_setIgnore(c)


func getID() -> int:
	return _itemCell.getID()


func setID(itemId: int) -> void:
	_itemCell.setID(itemId)
	(ui("_txtName") as Label).text = ItemUtils.getName(itemId)
	CheatMenuUtils.fitMin(_itemCell.getImgItem(), 100, 100)
	var itemConfig := ItemsManager.getInstance().getItemConfig(itemId)
	var config := InventoryUtils.getButtonType(itemConfig)
	UIUtils.loadTexture(ui("_imgBg"), config["button"])  # reloadImageTextureWithOldSize

## Inventory offline: fake inventory items -> InventoryLayer consumable tab (grid rows, sort, item info, find more,
## not-available cells), reload on INVENTORY_UPDATED, back closes.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_inventory.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var im := ItemsManager.getInstance()
	im.clear()
	var freemode := im.getItemsConfigByCategories([ItemConstants.CATEGORY.FREEMODE])
	_check("freemode item configs", freemode.size() >= 4)
	var amounts := [12, 3, 0, 150, 7, 1]
	for i in mini(freemode.size(), amounts.size()):
		var id: int = freemode[i].getId()
		im.addItemInventory(id, ItemData.create(id, amounts[i], -1), true)
	var buffs := im.getItemsConfigByCategories([ItemConstants.CATEGORY.BUFF_ITEM])
	if buffs.size() > 0:
		im.addItemInventory(buffs[0].getId(), ItemData.create(buffs[0].getId(), 2, -1), true)
	im.addItemInventory(ItemConstants.ITEM_ID.VIP_COUPON, ItemData.create(ItemConstants.ITEM_ID.VIP_COUPON, 1, -1), true)
	var items := InventoryUtils.getInventoryConsumableItems()
	_check("consumable items listed", items.size() >= 6)

	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var inv := InventoryLayer.showInventoryUI()
	await get_tree().create_timer(0.8).timeout
	_check("inventory shown", inv != null and InventoryLayer.getCurrent() == inv)
	if inv == null:
		return _fail
	var tab := inv._consumableItemTab
	var cells := tab._tab.getCurrentItemUIs()
	_check("one cell per item", cells.size() == items.size())
	_check("4 columns", tab._tab._numColumns == 4)
	var frag := ItemConstants.ITEM_ID.BLIND_BOX_GUN_SKIN_FRAGMENT
	var firstId: int = cells[0].getId() if cells.size() > 0 else 0
	_check("blind box fragment / VIP coupon sorted first", firstId == frag or firstId == ItemConstants.ITEM_ID.VIP_COUPON)
	var zero := cells.filter(func(c): return not c._isAvailable)
	_check("zero amount cells show not available", zero.size() >= 1 and zero.all(func(c): return c.ui("_frameNotAvailable").visible))
	_check("item info of the first item", tab._itemId == cells[0].getId() and (tab.ui("_txtName") as Label).text != "")
	await _shot("inventory_consumable")
	cells[2].onClicked()
	await get_tree().process_frame
	_check("tap shows its info + selection", tab._itemId == cells[2].getId() and cells[2].ui("_imgSelected").visible)
	# find more without a source -> tip
	tab.findMore()
	await get_tree().create_timer(0.3).timeout
	_check("find more tip", inv._tip.visible)
	await _shot("inventory_tip")
	# amounts change -> reload on INVENTORY_UPDATED
	var firstFree: int = freemode[0].getId()
	im.addItemInventory(firstFree, ItemData.create(firstFree, 99, -1), true)
	EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UPDATED, -1)
	await get_tree().create_timer(0.3).timeout
	var c := tab._tab.getItem(firstFree)
	_check("reload after inventory update", c != null and c._amount == 99)
	inv.hide_layer()
	await get_tree().create_timer(0.4).timeout
	_check("back closes", not is_instance_valid(inv))
	return _fail

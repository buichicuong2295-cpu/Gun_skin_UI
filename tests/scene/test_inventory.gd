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
	_check("columns = view width / (cell + 10)", tab._tab._numColumns == floori(tab._tab._scroll.size.x / (InventoryItemUI.SIZE.x + 10)))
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
	# equipable tab: owned gun skin + wings, one equipped (equipIds)
	var guns := im.getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN]).filter(func(c): return GunSkin.has(c.getId()))
	var wings := im.getItemsConfigByCategories([ItemConstants.CATEGORY.WING]).filter(func(c): return Wings.has(c.getId()))
	var gunId: int = guns[0].getId() if guns.size() > 0 else 0
	var gun2: int = guns[1].getId() if guns.size() > 1 else 0
	var wingId: int = wings[0].getId() if wings.size() > 0 else 0
	for id in [gunId, gun2, wingId]:
		if id:
			im.addItemInventory(id, ItemData.create(id, 0, 86400 * 30), true)
	ItemSet.getMine().updateFromIds([gunId, wingId])
	inv.reload()
	inv.activeTab(ItemConstants.GROUP.EQUIPABLE)
	await get_tree().create_timer(0.8).timeout
	var eq := inv._equippableItemTab
	_check("equipable tab visible", eq.visible and not tab.visible)
	_check("gun skin cells (first category)", eq.getItemsUI().size() >= (2 if gun2 else 1) 		and eq.getItemsUI().all(func(c): return c._category == ItemConstants.CATEGORY.GUN_SKIN))
	var gunCell := eq._tab.getItem(gunId)
	_check("equipped tick", gunCell != null and gunCell.ui("_imgCheck").visible)
	_check("gun skin preview + slot", eq._gunSkin.visible and not eq._slot("_gunSkinSlot").isEmpty())
	_check("wings preview", eq._wings != null and eq._wings.visible)
	await _shot("inventory_equipable")
	if gun2:
		eq._tab.getItem(gun2).onClicked()
		await get_tree().process_frame
		_check("tap owned skin equips it", ItemSet.getMine().getGunSkin().getId() == gun2 			and eq._tab.getItem(gun2).ui("_imgCheck").visible and not gunCell.ui("_imgCheck").visible)
	eq._onSlotTouched("_wingsSlot", ItemConstants.CATEGORY.WING)
	await get_tree().process_frame
	_check("slot tap unequips wings", ItemSet.getMine().getWing() == null and not eq._wings.visible)
	inv.hide_layer()
	await get_tree().create_timer(0.4).timeout
	_check("back closes", not is_instance_valid(inv))
	return _fail

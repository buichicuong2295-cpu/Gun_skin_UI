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
	# blind box pieces 3/33 -> the progress bar + the gun box with its "new" tag (a new skin pending)
	var frag0 := ItemConstants.ITEM_ID.BLIND_BOX_GUN_SKIN_FRAGMENT
	BlindBoxManager.getInstance().addBlindBoxExchangeItems({"fragmentId": frag0, "quantity": 33,
		"boxId": ItemConstants.ITEM_ID.BLIND_BOX_GUN})
	im.addItemInventory(frag0, ItemData.create(frag0, 3, -1), true)
	InventoryManager.getInstance().setNewSkinIds([1])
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
	var prog: InventoryItemsProgress = tab._progressBar
	if tab._itemId == frag:
		_check("blind box piece progress 3/33", prog != null and prog.visible
			and (prog.ui("_txtProgress") as Label).text == "3/33" and prog._item.getID() == ItemConstants.ITEM_ID.BLIND_BOX_GUN)
		if prog:
			# Cocos: the cell centre at _containers (0.895, 0.57) (y up) of the 347 x 50 panel, scale 0.7
			var cont: Control = prog.ui("_containers")
			var c0 := prog._item.get_global_transform().origin - cont.get_global_transform().origin
			_check("box cell centre at (0.895, 0.43) of the panel", c0.distance_to(Vector2(347 * 0.895, 50 * 0.43)) < 1.5)
			_check("box cell scale 0.7", is_equal_approx(prog._item.get_global_transform().get_scale().x, 0.7))
			_check("new tag on the box", is_instance_valid(prog._item._tagNewBlindBox))
			_check("no layout placeholder cell (slot frame / sample icon) under the box",
				cont.get_children().filter(func(n): return n is Control and n != prog._item and n.has_node("_pnlBackground")).is_empty())
			var icon := prog._item.getImgItem()
			var tex := icon.texture.get_size() if icon.texture else Vector2.ZERO
			# UIUtils.loadTexture: the icon takes its frame size; the tag (71 x 71) scaled by min(w, h) / 100
			_check("box icon at its frame size, tag scale min(w, h) / 100", icon.size.is_equal_approx(tex) and icon.scale == Vector2.ONE
				and is_equal_approx(prog._item._tagNewBlindBox.scale.x, minf(icon.size.x, icon.size.y) / 100.0))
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

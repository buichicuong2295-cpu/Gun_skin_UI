## Quick inventory (in-room fitting room) offline: owned gun skins / wings / gems -> QuickInventoryPopup grid (gun skin
## tab first, owned only), equipped slots from ItemSet, tap an item = equip, tap a slot = unequip, gems fill the free
## slots once, accept with a changed set closes.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_quick_inventory.gd [shot_dir]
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
	var C := ItemConstants.CATEGORY
	var guns := im.getItemsConfigByCategories([C.GUN_SKIN]).filter(func(c): return GunSkin.has(c.getId()))
	var wings := im.getItemsConfigByCategories([C.WING]).filter(func(c): return Wings.has(c.getId()))
	var gems := im.getItemsConfigByCategories([C.GEM])
	_check("configs", guns.size() >= 2 and wings.size() >= 1 and gems.size() >= 2)
	var owned := [guns[0].getId(), guns[1].getId(), wings[0].getId(), gems[0].getId(), gems[1].getId()]
	for id in owned:
		im.addItemInventory(id, ItemData.create(id, 1, -1), true)
	# exp > 0 = owned (time items: exp = expire time)
	for id in owned:
		var d := im.getItemInventory(id)
		d._exp = 99999999
	ItemSet.getMine().updateFromIds([guns[0].getId()])
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var popup := QuickInventoryPopup.showPopup(scene)
	await get_tree().create_timer(0.8).timeout
	_check("popup shown", popup != null and popup.is_inside_tree())
	var cells := popup._tab.getCurrentItemUIs()
	_check("gun skin tab: 2 owned guns", cells.size() == 2 and popup._tab._currentCategory == C.GUN_SKIN)
	_check("equipped gun in its slot", popup._slots["_slotGun"].getId() == guns[0].getId() \
		and popup._currentItemSetIds == [guns[0].getId()])
	await _shot("quick_inventory")
	# tap the second gun -> equipped
	popup._tab.selectItem(guns[1].getId())
	await get_tree().process_frame
	_check("tap equips", ItemSet.getMine().getGunSkin().getId() == guns[1].getId() and popup._slots["_slotGun"].getId() == guns[1].getId())
	# gems fill the free slots, not twice
	popup._tab.activeTabCategory(C.GEM)
	await get_tree().process_frame
	popup.onSelectItem(gems[0].getId())
	popup.onSelectItem(gems[0].getId())
	popup.onSelectItem(gems[1].getId())
	_check("gems in slots 0 and 1", popup._slots["_slotGem00"].getId() == gems[0].getId() \
		and popup._slots["_slotGem01"].getId() == gems[1].getId() and popup._slots["_slotGem02"].isEmpty())
	# unequip the gun
	popup.unequip(C.GUN_SKIN)
	await get_tree().process_frame
	_check("slot tap unequips and shows the tab", ItemSet.getMine().getGunSkin() == null and popup._slots["_slotGun"].isEmpty() \
		and popup._tab._currentCategory == C.GUN_SKIN)
	await _shot("quick_inventory_changed")
	popup._onBtnAcceptClicked()
	await get_tree().create_timer(0.6).timeout
	_check("accept closes", not is_instance_valid(popup))
	return _fail

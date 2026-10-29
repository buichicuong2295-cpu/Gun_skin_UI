## Inventory aquarium tab offline: no fish skin -> every fish with its default skin (loadDefault); owned skins ->
## reload (owned count, sort), fish selection -> skin bar (owned / selected / not owned), choose a skin -> my item set +
## fish icon + review fish, default skin -> useFishSkinDefault, background skin -> room picture; back closes.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_inventory_aquarium.gd [shot_dir]
extends Node

const FT := RoomConstants.FishType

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


func _skinCell(tab: FishSkinTabUI, id: int) -> FishSkinCellUI:
	for s in tab._skins:
		if s.getId() == id:
			return s
	return null


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	SafeArea.applyLetterbox()  # main._ready (no-op without env SAFE_AREA / a notch)
	var im := ItemsManager.getInstance()
	im.clear()
	ItemSet.getMine().resetOnLogin()
	var manager := InventoryManager.getInstance()
	var nFish := manager.getListFishConfig().size()
	_check("fish skin config loaded", nFish >= 10)
	_check("no aquarium item", InventoryUtils.getInventoryAquariumItems().is_empty())

	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var inv := InventoryLayer.showInventoryUI()
	await get_tree().create_timer(0.6).timeout
	_check("inventory shown", inv != null)
	if inv == null:
		return _fail
	# ── no fish skin: loadDefault ──
	inv.onTouchEndEvent(inv.ui("_btnAquarium"))
	await get_tree().create_timer(0.5).timeout
	var tab := inv._fishSkinTab
	_check("aquarium tab visible, others hidden", tab.visible and not inv._consumableItemTab.visible and not inv._equippableItemTab.visible)
	_check("aquarium button active", (inv.ui("_btnAquarium") as BaseButton).disabled)
	_check("one cell per fish type", tab._items.size() == nFish)
	_check("rows of 3 + bottom margin", tab._listView.get_items().size() == ceili(nFish / 3.0) + 1)
	_check("background first", tab._items[0].getFishType() == FT.BACKGROUND and tab._firstFish == FT.BACKGROUND)
	_check("background selected", tab._fishSelected == FT.BACKGROUND and tab._items[0].ui("_imgBoard").texture != null)
	var c5: FishCellUI = tab.getFishCellByType(FT.FISH_CADENLONG)
	_check("default progress 1/n", c5 != null and (c5.ui("_txtProgress") as Label).text == "1/%d" % manager.getFishSkinsWithType(FT.FISH_CADENLONG).size())
	_check("skin bar of the background (+ first margin slot)", tab._skins.size() == manager.getFishSkinsWithType(FT.BACKGROUND).size()
		and tab._listViewSkins.get_items().size() == tab._skins.size() + 1)
	_check("chosen fish title", (tab.ui("_txtFishChosen") as Label).text == Localization.text("txt_background_freemode"))
	_check("list under the room, above the table", tab._listView.position.y == tab._roomBgWidth() + 30 and tab._listView.size.y > 200)
	# the turned room picture (height = tab width) covers the top of the tab edge to edge on every screen height
	# (pivot from the 1136 px design: 30 px gap on the right, 33 px above the top on a 640x1254 safe area)
	var roomBg: Control = tab.ui("_imgRoomBg")
	var roomRect := (tab.get_global_transform().affine_inverse() * roomBg.get_global_transform()) * Rect2(Vector2.ZERO, roomBg.size)
	_check("room picture fills the top (%s, tab %s)" % [roomRect, tab.size], roomRect.position.distance_to(Vector2.ZERO) < 1.0
		and absf(roomRect.size.x - tab.size.x) < 1.0 and absf(roomRect.size.y - tab._roomBgWidth()) < 1.0)
	await _shot("aquarium_default")

	# ── owned skins ──
	var owned := [4401, 4402, 5401, 7002]
	for id in owned:
		im.addItemInventory(id, ItemData.create(id, 0, 86400 * 10), true)
	_check("aquarium items", InventoryUtils.getInventoryAquariumItems().size() == owned.size())
	inv.reload()
	await get_tree().create_timer(0.3).timeout
	_check("still on the aquarium tab", tab.visible and tab._items.size() == nFish)
	_check("background still first", tab._items[0].getFishType() == FT.BACKGROUND)
	_check("most owned skins next (ca den long 3)", tab._items[1].getFishType() == FT.FISH_CADENLONG)
	c5 = tab.getFishCellByType(FT.FISH_CADENLONG)
	_check("owned progress 3/n", (c5.ui("_txtProgress") as Label).text == "3/%d" % manager.getFishSkinsWithType(FT.FISH_CADENLONG).size())

	# ── select a fish: skin bar ──
	c5._onWidgetTouched()
	await get_tree().process_frame
	_check("fish selected", tab._fishSelected == FT.FISH_CADENLONG)
	_check("chosen fish title", (tab.ui("_txtFishChosen") as Label).text == Localization.text("fish_name_5"))
	_check("skins of the fish", tab._skins.size() == 4)
	var sDefault := _skinCell(tab, 4400)
	var s2 := _skinCell(tab, 4402)
	var s3 := _skinCell(tab, 4403)
	_check("default skin selected + first", tab._skins[0] == sDefault and sDefault._state == FishSkinCellUI.STATE.SELECTED
		and sDefault.ui("_imgCheck").visible)
	_check("owned skin normal + time", s2 and s2._state == FishSkinCellUI.STATE.NORMAL and (s2.ui("_txtTime") as Label).text != "")
	_check("not owned skin last + plus, picture behind the board", s3 and tab._skins[-1] == s3 and s3.isUnavailable()
		and s3.ui("_btnPlus").visible and s3.ui("_imgFish").show_behind_parent)
	_check("review fish", is_instance_valid(tab._fishReview) and tab._fishReview.get_parent() == tab.getRootNode())
	await get_tree().create_timer(1.0).timeout
	await _shot("aquarium_fish")

	# ── choose an owned skin (skin bar tap) ──
	var slot2: Control = s2.get_parent()
	tab._listViewSkins.item_clicked.emit(slot2)
	await get_tree().create_timer(0.4).timeout
	_check("skin equipped in my set", ItemSet.getMine().getFishSkinByType(FT.FISH_CADENLONG) == 4402)
	_check("sent on close", ItemSet.getMine().getItemIds().has(4402))
	_check("skin cell selected, default normal", s2._state == FishSkinCellUI.STATE.SELECTED and sDefault._state == FishSkinCellUI.STATE.NORMAL)
	_check("fish cell icon", c5._skinId == 4402)
	_check("review fish with the skin", is_instance_valid(tab._fishReview) and tab._fishReview.skinId == 4402)
	_check("skin name", (tab.ui("_txtFishName") as Label).text == im.getItemConfig(4402).getName())
	# a not owned skin does nothing
	tab._listViewSkins.item_clicked.emit(s3.get_parent())
	await get_tree().process_frame
	_check("not owned skin ignored", ItemSet.getMine().getFishSkinByType(FT.FISH_CADENLONG) == 4402)
	# find more of a not owned skin: tip (no source) or the inventory closes on its feature
	s3.findMore()
	await get_tree().create_timer(0.3).timeout
	_check("find more", inv._tip.visible or inv._isHiding)
	if inv._isHiding:
		return _fail
	s3.hideTip()
	# back to the default skin
	sDefault.onChooseSkin()
	await get_tree().process_frame
	_check("default skin -> useFishSkinDefault", ItemSet.getMine().getFishSkinByType(FT.FISH_CADENLONG) == -1
		and not ItemSet.getMine().getItemIds().has(4402))

	await get_tree().create_timer(0.4).timeout  # the review fish of the default skin
	# ── equip from my set (reopen): the equipped skin is selected ──
	ItemSet.getMine().addItem(im.getItemInventory(7002))
	tab.equip(ItemSet.getMine())
	await get_tree().create_timer(0.3).timeout
	_check("first fish (background) selected again", tab._fishSelected == FT.BACKGROUND)
	var bg := _skinCell(tab, 7002)
	_check("equipped background skin selected", bg != null and bg._state == FishSkinCellUI.STATE.SELECTED)
	var cfg := im.getItemConfig(7002)
	var bgIdx := cfg.getBackgroundIndex()
	_check("room picture of the background skin", bgIdx > 0 and (tab.ui("_imgRoomBg") as TextureRect).texture
		== load(RoomBackground.NORMAL_BACKGROUNDS[bgIdx - 1]))
	_check("background cell icon", tab.getFishCellByType(FT.BACKGROUND)._skinId == 7002)
	await _shot("aquarium_background")

	# ── other tabs still work ──
	inv.activeTab(ItemConstants.GROUP.CONSUMABLE)
	await get_tree().process_frame
	_check("consumable hides aquarium", not tab.visible and inv._consumableItemTab.visible)
	inv.activeTab(ItemConstants.GROUP.AQUARIUM)
	await get_tree().process_frame
	_check("aquarium again (kept loaded)", tab.visible and tab._items.size() == nFish)
	inv.hide_layer()
	await get_tree().create_timer(0.4).timeout
	_check("back closes", not is_instance_valid(inv))
	return _fail

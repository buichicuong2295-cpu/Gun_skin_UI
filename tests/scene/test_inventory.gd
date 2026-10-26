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


## a real tap: motion, press, release pushed into the viewport (GUI picks the control under it)
func _click(p: Vector2) -> void:
	var vp := get_viewport()
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	vp.push_input(m, true)
	var d := InputEventMouseButton.new()
	d.button_index = MOUSE_BUTTON_LEFT
	d.pressed = true
	d.position = p
	d.global_position = p
	vp.push_input(d, true)
	await get_tree().process_frame
	var u := d.duplicate()
	u.pressed = false
	vp.push_input(u, true)
	await get_tree().process_frame


## a cell's amount (in the cell's space, its origin the centre): one line, inside the badge horizontally (the 30 px
## text is taller than the 25 px badge, as in the layout), the badge text width + 10, right edge at x 130.06
func _checkAmountBadge(c: InventoryItemUI) -> void:
	var toCell := c.get_global_transform().affine_inverse()
	var local := func(n: Control) -> Rect2:
		var g := n.get_global_transform()
		return Rect2(toCell * g.origin, toCell.basis_xform(g.basis_xform(n.size)))
	var t: Control = c.ui("_textAmount")
	var tr: Rect2 = local.call(t)
	var fr: Rect2 = local.call(c.ui("_frameAmount"))
	var right := 130.06 - InventoryItemUI.SIZE.x * 0.5
	var ok := t is RichTextLabel and (t as RichTextLabel).get_line_count() == 1 \
		and tr.position.x >= fr.position.x - 1 and tr.end.x <= fr.end.x + 1 \
		and absf(fr.end.x - right) < 1 and absf(tr.end.x - right) < 1 \
		and absf(fr.size.x - ((t as RichTextLabel).get_content_width() + 10)) < 1
	if not ok:
		print("  amount %s: text %s badge %s" % [(t as RichTextLabel).get_parsed_text(), tr, fr])
	_check("amount %d: text inside its badge, badge right at x 130" % int(c._amount), ok)


## PIS-2594: after a reconnect the piece's info kept "{number}" (the exchange list was cleared on the disconnect /
## the login). The list is kept like the JS; one coming while the info is shown refreshes it.
func _checkPieceInfoAfterReconnect(tab: InventoryConsumableTabUI, frag: int) -> void:
	var bb := BlindBoxManager.getInstance()
	var desc := func() -> String: return (tab.ui("_txtDescription") as HtmlText).getString()
	var boxes := bb.getBlindBoxData().getBoxesInfo()
	bb.getNetwork().onDisconnect()  # Net._on_disconnected
	bb.clearOnLogin()  # LoginManager.clearDataBeforeLogin of the relogin
	bb.getBlindBoxData().setBoxesInfo(boxes)  # BLIND_BOX_INFO again (requestAfterLogin)
	tab.showItemInfo(frag)
	await get_tree().process_frame
	_check("piece info after a reconnect: the number, the progress", not desc.call().contains("{number}")
		and desc.call().contains("33") and tab._progressBar.visible)
	# no list yet when the info opens, the list comes later (BLINK_BOX_EXCHANGE_INFO): the info refreshes
	var saved = bb.getBlindBoxExchangeItem(frag)
	bb.clearBlindBoxExchange()
	tab.showItemInfo(frag)
	_check("no exchange list: {number}, no progress (as the JS)", desc.call().contains("{number}") and not tab._progressBar.visible)
	var body := Proto.encode("blind_box.ResponseBlindBoxExchangeInfo", {"blindBoxExchanges": [saved]})
	var cmd := ProtoCmd.BLINK_BOX_EXCHANGE_INFO
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	data.append_array(PackedByteArray([body.size() & 0xFF, (body.size() >> 8) & 0xFF, 0, 0]))
	data.append_array(body)
	bb.getNetwork().onGameMessage(cmd, data)
	await get_tree().process_frame
	_check("exchange list received: the shown info refreshes", not desc.call().contains("{number}")
		and desc.call().contains("33") and tab._progressBar.visible)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var im := ItemsManager.getInstance()
	im.clear()
	var freemode := im.getItemsConfigByCategories([ItemConstants.CATEGORY.FREEMODE])
	_check("freemode item configs", freemode.size() >= 4)
	# large amounts: the badge on one line (PIS-2593)
	var amounts := [2684664, 921034, 0, 20019, 7, 1]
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
	# the gun box contents (BLIND_BOX_INFO): the info popup grid on a tap of the box
	var boxSkins := im.getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN]).slice(0, 6)
	BlindBoxManager.getInstance().getNetwork().onBlindBoxInfoResponse({"boxesInfo": [{"boxId": ItemConstants.ITEM_ID.BLIND_BOX_GUN,
		"rewards": boxSkins.map(func(c): return {"itemId": c.getId(), "amount": 7})}]})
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
	# PIS-2593: x2,684,664 on one line (it wrapped ",664" under the card); x1 .. x2,684,664: the text inside its
	# badge, the badge text width + 10 with its right edge at the Cocos x 130.06 of the cell (anchor (1, 0.5); a 68 px
	# NinePatchRect min size grew "x3" past the cell)
	var withAmount := cells.filter(func(c): return c._amount > 0)
	_check("short and long amounts", withAmount.any(func(c): return c._amount < 10) and withAmount.any(func(c): return c._amount >= 1000000))
	for c in withAmount:
		_checkAmountBadge(c)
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
	if tab._itemId == frag:
		await _checkPieceInfoAfterReconnect(tab, frag)
	await _shot("inventory_consumable")
	if tab._itemId == frag and prog:
		# JS ItemHintDelegate.showItemHint: a blind box opens BlindBoxInfoPopup (its contents); a real pushed tap at the box icon
		var icon := prog._item.getImgItem()
		var at: Vector2 = icon.get_global_transform_with_canvas() * (icon.size * 0.5)
		await _click(at)
		await get_tree().create_timer(0.5).timeout
		var info := get_tree().current_scene.get_node_or_null("BlindPopupInfoPopup") as CanvasItem
		_check("tap on the box icon opens its info popup", info is BlindBoxInfoPopup and info.visible and info.getCells().size() >= 1
			and info.get_index() > inv.get_index() and info.z_index > inv.z_index + 10)  # the tabs / tip draw at inv + 1..10
		await _shot("inventory_blind_box_info")
		if info:
			# the popup takes the taps: its close button (a real tap) closes it
			var close: Control = info.ui("_btnClose")
			await _click(close.get_global_transform_with_canvas() * (close.size * 0.5))
			await get_tree().create_timer(0.5).timeout
			_check("popup close button tap closes it", get_tree().current_scene.get_node_or_null("BlindPopupInfoPopup") == null)
		# the same tap again (setItemID ran again: one callback, not one per call)
		tab.showItemInfo(frag)
		await get_tree().process_frame
		await _click(at)
		await get_tree().create_timer(0.3).timeout
		info = get_tree().current_scene.get_node_or_null("BlindPopupInfoPopup") as CanvasItem
		_check("second tap opens it again", info != null)
		if info:
			info.queue_free()
			await get_tree().process_frame
		# the "+" (find more, JS addClickEventListener) under a real tap: a piece has no source -> the tip
		var plus: Control = tab.ui("_btnFindMore")
		await _click(plus.get_global_transform_with_canvas() * (plus.size * 0.5))
		await get_tree().create_timer(0.3).timeout
		_check("real tap on + shows the find more tip", inv._tip.visible)
		inv._tip.visible = false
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

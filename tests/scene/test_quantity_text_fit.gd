## Amount / quantity texts that grow: the quick shop "x<amount>" of a cell (MedalShopItemUI.setAmount) stays one
## line, unclipped, right-aligned at the cell's (w - 15); the room item badge "amount/per" (ItemSkill._setTextQuantity)
## stays one line inside its green badge (badge 33..64 px, the font shrinks past 64 like the JS).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_quantity_text_fit.gd [shot_dir]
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


## visible lines of a Label / RichTextLabel
static func _lines(n: Control) -> int:
	if n is RichTextLabel:
		return (n as RichTextLabel).get_line_count()
	return (n as Label).get_line_count()


## the drawn text width (one line)
static func _textW(n: Control) -> float:
	if n is RichTextLabel:
		return (n as RichTextLabel).get_content_width()
	var l := n as Label
	var ls := l.label_settings
	var f: Font = ls.font if ls and ls.font else l.get_theme_font("font")
	return f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, ls.font_size if ls else 16).x


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.3, 0.6)
	bg.size = Vector2(640, 1136)
	add_child(bg)
	# quick shop cells x2 / x100 / x1.2K
	var amounts := [2, 100, 1200]
	var cells: Array = []
	for i in amounts.size():
		var c := MedalShopQuickBuyItemUI.new()
		add_child(c)
		c.position = Vector2(30 + i * 200, 60)
		c.setPrice(10, ItemConstants.ITEM_ID.MEDAL)
		c.setFactorAmount(amounts[i])
		cells.append(c)
	await get_tree().process_frame
	await get_tree().process_frame
	for i in cells.size():
		var t: Control = cells[i].ui("_textAmount")
		var btn: Control = cells[i].ui("_btnItem")
		var txt: String = t.get_parsed_text() if t is RichTextLabel else t.text
		var w := _textW(t)
		print("  quick x%d: '%s' w %.1f box %s lines %d" % [amounts[i], txt, w, t.size, _lines(t)])
		_check("quick x%d: one line" % amounts[i], _lines(t) == 1)
		_check("quick x%d: the box holds the text" % amounts[i], t.size.x >= w)
		_check("quick x%d: not clipped (the outline passes the right edge)" % amounts[i], not t.clip_contents)
		_check("quick x%d: right edge at the cell's w - 15" % amounts[i],
			absf(t.position.x + t.size.x - (btn.size.x - 15)) < 1.5)
	# room item badges
	var texts := ["1", "31", "131", "20/740", "125/740", "5.2K/740", "99.9K/1000"]
	var items: Array = []
	for i in texts.size():
		var it := ItemSkill.new(ItemConstants.ITEM_ID.FREEZE, 5)
		add_child(it)
		it.position = Vector2(40 + (i % 4) * 140, 450 + (i / 4) * 140)
		it.scale = Vector2(1.5, 1.5)
		items.append(it)
	await get_tree().process_frame
	for i in items.size():
		var it: ItemSkill = items[i]
		Utility._settings(it.labelQuantity).font_size = 20  # updateQuantity
		it._setTextQuantity(texts[i])
	await get_tree().process_frame
	for i in items.size():
		var it: ItemSkill = items[i]
		var l := it.labelQuantity
		var badge := it.imageQuantity
		var w := _textW(l)
		var lc := l.get_global_rect().get_center().x
		var bc := badge.get_global_rect().get_center().x
		print("  item '%s': text w %.1f font %d label %s badge w %.1f lines %d" % [texts[i], w,
			l.label_settings.font_size, l.size, badge.size.x, _lines(l)])
		_check("item '%s': one line" % texts[i], _lines(l) == 1)
		_check("item '%s': text inside the badge" % texts[i], w <= badge.size.x + 0.5)
		_check("item '%s': text centred on the badge" % texts[i], absf(lc - bc) < 2.0)
	await _shot("quantity_text_fit")
	for n in get_children():
		n.queue_free()
	await get_tree().process_frame
	await _roomBar()
	return _fail


## the real room bar in a super mode that costs 740 a use: "5.2K/740", "125/740", "20/740" (updateItemFactor tween)
func _roomBar() -> void:
	var ID := ItemConstants.ITEM_ID
	var lobby := LobbyModule.getInstance()
	lobby.myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12, "medal": 300}
	lobby.cmdReceiveInventory({"simpleItems": [{"itemId": ID.TRACKER, "quantity": 5200}, {"itemId": ID.FREEZE, "quantity": 125},
		{"itemId": ID.X2EXP, "quantity": 20}, {"itemId": ID.SPEED_UP, "quantity": 131}, {"itemId": ID.BOMB, "quantity": 31},
		{"itemId": ID.ANTI_BOMB, "quantity": 1}]})
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	var rm := RoomModule.getInstance()
	rm.gunList = [{"gunID": 0, "gunPower": 10}, {"gunID": 1, "gunPower": 20}]
	room.ReceiveSuperModeChange(1, 25)
	if room.myGun._superModeId <= 0:
		room.myGun._superModeId = 2  # no SUPER_MODE_INFO offline
	var mode: int = room.myGun._superModeId
	rm.superModeConfig = {"items": [ID.TRACKER, ID.FREEZE, ID.X2EXP, ID.BOMB, ID.ANTI_BOMB], "configs": [
		{"gunUnlocked": rm.getGunPowerByClientID(0), "modesUnlocked": mode, "itemNeed": 740},
		{"gunUnlocked": rm.getGunPowerByClientID(1), "modesUnlocked": mode, "itemNeed": 740}]}
	rm.superModeUseRate = {}
	room.mySuperModeChange()
	await get_tree().create_timer(0.6).timeout
	print("  super mode %d gun %d power %d per %d" % [mode, room.myGun.gunId, rm.getGunPowerByClientID(room.myGun.gunId),
		rm.getMyNumItemPerUse(ID.FREEZE)])
	# the factor again (a gun change in the mode): the tween's first text comes a frame later, the font back at 20
	# meanwhile (the label grows to the old text at 20 before it)
	for k in 3:
		room.mySuperModeChange()
		await get_tree().create_timer(0.5).timeout
	var bar := room.guiSkillItemList
	bar.addItemQuantity(ID.FREEZE, 1)
	# items built while the mode is on (bought / received in the room): the first text is laid out in the ctor
	for id in [ID.BOMB, ID.ANTI_BOMB]:
		var old := bar.getSkillById(id)
		if old:
			bar._removeSkillWidget(old)
	bar.addNewSkillItem(ID.BOMB, 5200)
	bar.addNewSkillItem(ID.ANTI_BOMB, 125)
	await get_tree().create_timer(0.2).timeout
	bar.addItemQuantity(ID.BOMB, 1)
	bar.addItemQuantity(ID.ANTI_BOMB, 1)
	await get_tree().create_timer(0.2).timeout
	# the factor animated again and again (gun changes, mode on / off) while the amounts change
	var tr := bar.getSkillById(ID.TRACKER)
	for k in 8:
		tr.item.updateItemFactor()
		await get_tree().process_frame
		tr.setQuantity(5200 + k * 100 if k % 2 == 0 else 99)
		await get_tree().create_timer(0.1).timeout
	tr.setQuantity(5200)
	await get_tree().create_timer(0.5).timeout
	# changed while the panel is collapsed (the buttons hidden), then expanded
	bar.hide_()
	await get_tree().create_timer(0.3).timeout
	room.myGun._superModeId = 0
	room.mySuperModeChange()
	await get_tree().create_timer(0.5).timeout
	room.myGun._superModeId = mode
	room.mySuperModeChange()
	bar.addItemQuantity(ID.X2EXP, 15)
	await get_tree().create_timer(0.5).timeout
	bar.show_()
	await get_tree().create_timer(0.8).timeout
	for id in [ID.TRACKER, ID.FREEZE, ID.X2EXP, ID.SPEED_UP, ID.BOMB, ID.ANTI_BOMB]:
		var s := bar.getSkillById(id)
		if s == null:
			_check("bar item %d" % id, false)
			continue
		var l := s.item.labelQuantity
		var w := _textW(l)
		print("  bar %d '%s': w %.1f font %d label %s badge w %.1f" % [id, l.text, w, l.label_settings.font_size, l.size,
			s.item.imageQuantity.size.x])
		_check("bar '%s': text inside the badge" % l.text, w <= s.item.imageQuantity.size.x + 0.5)
		_check("bar '%s': text centred on the badge" % l.text,
			absf(l.get_global_rect().get_center().x - s.item.imageQuantity.get_global_rect().get_center().x) < 2.0)
	await _shot("quantity_room_bar")
	# entering with none (the always-visible tracker at 0, no x2 exp) then buying in the quick shop: the bought items
	# land (onQuickBuyItemArrived: the amount, then the factor again) several times
	bar.getSkillById(ID.TRACKER).setQuantity(0)
	var x2 := bar.getSkillById(ID.X2EXP)
	if x2:
		bar._removeSkillWidget(x2)
	await get_tree().create_timer(0.3).timeout
	ItemsManager.getInstance().addItemInventoryAmount(ID.TRACKER, -ItemsManager.getInstance().getItemAmount(ID.TRACKER), -1, true)
	ItemsManager.getInstance().addItemInventoryAmount(ID.X2EXP, -ItemsManager.getInstance().getItemAmount(ID.X2EXP), -1, true)
	for k in 3:
		# MEDAL_SHOP_BUY_ITEM put them in the inventory; the flight end shows the inventory's count
		ItemsManager.getInstance().addItemInventoryAmount(ID.TRACKER, 1700 + k * 100, -1, true)
		ItemsManager.getInstance().addItemInventoryAmount(ID.X2EXP, 40 + k, -1, true)
		room.onQuickBuyItemArrived(ID.TRACKER, 1700 + k * 100)
		room.onQuickBuyItemArrived(ID.X2EXP, 40 + k)
		await get_tree().create_timer(0.6).timeout
	for id in [ID.TRACKER, ID.X2EXP]:
		var s := bar.getSkillById(id)
		var l := s.item.labelQuantity
		var w := _textW(l)
		var dx := l.get_global_rect().get_center().x - s.item.imageQuantity.get_global_rect().get_center().x
		print("  bought %d '%s': w %.1f font %d badge w %.1f off centre %.1f" % [id, l.text, w, l.label_settings.font_size,
			s.item.imageQuantity.size.x, dx])
		_check("bought '%s': text inside the badge" % l.text, w <= s.item.imageQuantity.size.x + 0.5)
		_check("bought '%s': text centred on the badge" % l.text, absf(dx) < 2.0)
	await _shot("quantity_room_bought")
	bar._onBtnQuickBuyClick()
	await get_tree().create_timer(0.8).timeout
	await _shot("quantity_room_quick_buy")
	var qb := room.get_node_or_null("MedalShopQuickBuyPopup")
	if qb:
		for c in qb._cells:
			var t: Control = c.ui("_textAmount")
			if t.visible:
				var w := _textW(t)
				print("  quick cell '%s' w %.1f box %s" % [t.get_parsed_text() if t is RichTextLabel else t.text, w, t.size])
				_check("room quick cell amount unclipped", t.size.x >= w and _lines(t) == 1)

extends Node

const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const Art := preload("res://scenes/event/skin_puzzle_demo/variant_art.gd")
const Catalog := preload("res://scenes/event/skin_puzzle_demo/card_demo.gd")
const Entry := preload("res://scenes/event/skin_puzzle_demo/lobby_icon.gd")
const Guide := preload("res://scenes/event/skin_puzzle_demo/touch_guide.gd")
var failures: Array[String] = []
var checks := 0
var started := Time.get_ticks_msec()
var observed_socket: WebSocketPeer

func _ready() -> void:
	Engine.time_scale = 4.0
	Engine.max_fps = 120
	Net.connected.connect(func(success: bool):
		if success:
			observed_socket = Net._client._ws)
	Net.disconnected.connect(func():
		if observed_socket:
			print("[SkinQA_TRANSPORT] closed %d %s" % [observed_socket.get_close_code(),observed_socket.get_close_reason()]))
	GC.PROTOTYPE_SERVER = "http://127.0.0.1:8791"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--qa-port="):
			GC.PROTOTYPE_SERVER = "http://127.0.0.1:%d" % argument.get_slice("=",1).to_int()
	PrototypeQA.native_cookie = ""
	PrototypeQA._session_ready = false
	Progress._shared = Progress.new(ProjectSettings.globalize_path("res://qa_logs/classic-verification-%d.cfg" % Time.get_ticks_usec()))
	Progress._shared_user_id = 1
	Catalog._catalog_intro_shown = true
	get_tree().root.add_child.call_deferred(load("res://scenes/main.tscn").instantiate())
	await _until(func(): return ScreenMgr.getCurrScreen() is LobbyLayer, "original lobby opens", 60000)
	_check(get_tree().root.find_children("SkinTouchGuide", "Control", true, false).is_empty(), "guide does not open on login")
	await _test_intro()
	await _test_grouped_collection()
	await _test_inventory_scope()
	PrototypeQA._send("bases", 0)
	PrototypeQA._send("pearls", 0)
	await _until(func(): return ItemsManager.getInstance().hasItem(30050) and Progress.shared().pearl_total() >= 1000, "original cheat grants QA inventory")
	await _test_inventory_scope()
	for collection in ["dragon", "carrot", "swords", "duck", "trickster"]:
		print("[SkinQA_PHASE] classic ", collection)
		Entry.open_collection_shop()
		var lobby := ScreenMgr.getCurrScreen()
		var catalog := lobby.get_node("SkinPuzzleCatalog")
		_check(catalog.get_script() == Catalog and catalog.catalog_only, "original catalog used for " + collection)
		catalog._touch_guide.finish_intro()
		catalog._touch_guide.refresh()
		await _guide_layout(catalog)
		catalog._open_collection(collection, 0)
		var board: CanvasLayer
		for child in catalog.get_children():
			if child is CanvasLayer and child.get_script() == Catalog:
				board = child
		_check(is_instance_valid(board), "original upgrade opens original board")
		if board == null:
			continue
		if is_instance_valid(board._entry):
			board._close_entry()
		await get_tree().process_frame
		board._touch_guide.refresh()
		_check(board._touch_guide.step in ["piece", "continue"], "guide points to a real unopened card")
		await _guide_layout(board)
		_check(board._piece_buttons.size() == 9, "nine original card buttons remain")
		_check(is_instance_valid(board._reward) and not board._forge_panel.visible, "reward remains available while the redundant forge popup stays hidden")
		board._show_forge(0)
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "forge" and board._touch_guide.target == board._seal_action and not board._forge_panel.visible, "guide points directly to forge on the ring without opening a second UI")
		await _guide_layout(board)
		var wallet: int = board._progress._pearls
		board._progress._pearls = 0
		board._refresh()
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "need_pearls" and board._touch_guide.target == board._board_sources_button, "insufficient pearls guide directly to the ring's source button")
		board._show_pearl_sources()
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "pearls" and board._touch_guide.target.get_meta("touch_guide") == "hunt", "pearl source hint points to working boss hunt")
		board._pearl_sources.hide()
		board._progress._pearls = wallet
		board._seal_selected = -1
		board._refresh()
		await _test_seal_board(board)
		board._progress.add_universal_pearls(5000, "isolated verification")
		for piece in 9:
			var attempts := 0
			while not board._progress.has_piece(0, piece) and attempts < 20:
				board._progress.forge_piece(0, piece / 3, "classic-%s-%d-%d" % [collection, piece, attempts], piece)
				attempts += 1
		_check(board._progress.count_pieces(0) == 9, "original progress completes nine pieces")
		await _until(func(): return not board._busy, "nine-card reveal finishes before reward guidance")
		board._refresh()
		_check(board._seal_progress.value == 9 and board._seal_selected == -1, "completed ring shows nine pieces without a stale selection")
		_check(board._seal_complete_glow.visible, "nine completed fragments keep the progress bar glowing")
		for button in board._piece_buttons:
			_check(button.visible and button.disabled, "completed seals stay visible and cannot be forged again")
		board._show_reward()
		await _until(func(): return board._reward.visible and board._reward_equip.visible, "unlocked-skin screen offers equip and play")
		_check(board._reward_play.visible and board._reward_play.text == "VÀO BÀN CHƠI NGAY" and not board._reward_claim.visible, "unlocked-skin screen has the equip and play-now buttons instead of the old claim button")
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "claim", "nine cards guide to the equip button of the unlocked-skin screen")
		await _guide_layout(board)
		catalog._populate_wardrobe()
		var ownership = catalog._wardrobe.find_child("CollectionSkin_%s_0" % collection,true,false).get_node("CollectionOwnership")
		_check(not ownership.opened, "completed but unclaimed skin stays locked in collection")
		board._reward_equip.pressed.emit()
		_check(ownership.opened, "equipping from the reward screen claims the skin and changes its collection badge to owned")
		_check(board._progress.owns_variant(collection, 0), "original skin claim succeeds")
		_check(board._progress.equipped_variant(collection) == 0 and board._reward_equip.text == "ĐÃ TRANG BỊ", "the unlocked skin is worn at once and the button says so")
		_check(board._reward.visible and board._variant == 0, "the reward screen stays put: no jump to the next board")
		board._touch_guide.refresh()
		_check(not board._touch_guide.visible, "the guide stays out of the way once the skin is worn")
		board._dismiss_reward()
		board._progress.equip_variant(collection, -1)  # the rest of this test starts from a skin that is owned but not worn
		Guide.event(board, "unequip", collection, 0)
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "claimed", "newly claimed skin has a direct route to its existing equipment screen")
		board._variant = 0
		board._refresh()
		_check(board._seal_complete_glow.visible, "returning to a received skin keeps its completed progress bar glowing")
		board._variant = Catalog.PLATINUM
		board._refresh()
		_check(board._seal_progress.max_value == board._progress.board_count() and board._seal_progress.value == 1, "prestige displays the real collection goal: four dragon skins or three other skins")
		_check(not board._seal_complete_glow.visible, "prestige collection milestones do not inherit the fragment completion glow")
		await _test_prestige_requirements(board)
		for button in board._piece_buttons:
			_check(button.disabled, "prestige cannot be forged as a normal fragment")
		var prestige_wallet: int = board._progress.pearl_total()
		board._seal_action.pressed.emit()
		_check(board._variant >= 0 and board._variant < board._progress.board_count() and board._progress.pearl_total() == prestige_wallet, "prestige action leads to a needed skin without spending pearls")
		board._variant = 0
		board._refresh()
		var costume := Art.spine_gun_skin(collection, 0)
		var base_id := 20997 if collection == "dragon" else Progress.gun_collection_item(collection)
		var art: Texture2D = costume.get("art", Art.DRAGONS[0])
		if costume.is_empty():
			for group in Art.GUN_SKIN_SETS:
				if group[1] == collection:
					art = Art.gun_skin_art(group[2][0][1])
		board._show_gun_skin_closeup(art, collection, -1, collection, 0)
		await _until(func(): return not board._busy, "skin preview is ready for its equipment hint")
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "equip", "owned skin guides to equipment")
		await _guide_layout(board)
		var clicked := false
		for button in board._gun_skin_closeup.find_children("*", "Button", true, false):
			if button.text == "TRANG BỊ":
				_check(button.get_theme_stylebox("normal") is StyleBoxTexture and button.get_theme_stylebox("normal").texture == Catalog.SHOP_BUY, "equip uses the existing gold game button art")
				button.pressed.emit()
				_check(button.text == "GỠ TRANG BỊ" and button.get_theme_stylebox("normal").texture == Catalog.SHOP_BLUE_BUTTON, "equipped state switches to the blue game button art")
				button.pressed.emit()
				_check(board._progress.equipped_variant(collection) == -1 and button.text == "TRANG BỊ", "styled unequip button restores the original outfit and the equip action")
				button.pressed.emit()
				clicked = true
				break
		_check(clicked and board._progress.equipped_variant(collection) == 0, "original equip button equips the earned skin")
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "ready", "equipped skin guides into the room")
		await get_tree().create_timer(.5, true, false, true).timeout
		catalog.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		_check(PrototypeQA._cheat_button.visible, "test controls return after closing the seal board")
		Engine.time_scale = 1.0
		PrototypeQA._join_room()
		await _until(func(): return is_instance_valid(RoomScene.instance) and is_instance_valid(RoomScene.instance.myGun), "original room opens", 60000)
		if not is_instance_valid(RoomScene.instance):
			print("[SkinQA_RESULT] ",JSON.stringify({"checks":checks,"failures":failures,"elapsed_ms":Time.get_ticks_msec()-started,"screen_capture":false,"ui":"classic"}))
			get_tree().quit(1)
			return
		var room := RoomScene.instance
		if collection == "dragon":
			await _test_fish_motion(room)
			await _test_playtest_resources(room)
		await _until(func(): return room.myGun.typeGunSkin == base_id, "room applies accepted equipment", 10000)
		_check(room.myGun.typeGunSkin == base_id, "original room receives equipped base")
		if costume.has("spine_skin"):
			_check(room.myGun.gun.get_costume_skin() == costume["spine_skin"], "original animated costume remains")
		else:
			_check(is_instance_valid(room.myGun.gun._event_skin_art), "original collected costume art remains")
		_check(is_instance_valid(room._skinPuzzleIcon), "original in-room skin icon remains")
		Entry.open_collection_shop()
		_check(room.has_node("SkinPuzzleCatalog"), "room opens original catalog")
		room.get_node("SkinPuzzleCatalog").queue_free()
		RoomModule.getInstance().sendIngameLeaveZone(true)
		await _until(func(): return ScreenMgr.getCurrScreen() is LobbyLayer, "return to original lobby", 15000)
		Engine.time_scale = 4.0
	print("[SkinQA_RESULT] ", JSON.stringify({"checks": checks, "failures": failures, "elapsed_ms": Time.get_ticks_msec() - started, "screen_capture": false, "ui": "classic"}))
	get_tree().quit(0 if failures.is_empty() else 1)

func _test_grouped_collection() -> void:
	var pearls: int = Progress.shared().pearl_total()
	Entry.open_collection_shop()
	var catalog := ScreenMgr.getCurrScreen().get_node("SkinPuzzleCatalog")
	_check(catalog._wardrobe_grids.is_empty(), "collection art is loaded only when the collection is opened")
	catalog._show_wardrobe()
	await get_tree().process_frame
	await get_tree().process_frame
	catalog._touch_guide.refresh()
	_check(not catalog._touch_guide.visible, "collection stays clear of unrelated tutorial text")
	_check(PrototypeQA._cheat_button.visible, "floating test controls stay available over the collection")
	_check(catalog._wardrobe_grids.size() == 5, "all five rarity groups share a single ordered collection")
	var count := 0
	for rank in 5:
		var grid: GridContainer = catalog._wardrobe_grids[rank]
		_check(grid.get_child_count() == (1 if rank == 0 else 5), "every skin appears in its correct rarity group")
		if rank > 0:
			_check(catalog._wardrobe_headers[rank].position.y > catalog._wardrobe_headers[rank-1].position.y, "collection rarity groups run from common through prestige")
		for card in grid.get_children():
			count += 1
			_check(card.get_meta("rarity_rank") == rank and card.find_children("*","Label",true,false).size() == 1, "each collection slot keeps only its skin name, with rarity supplied by its group")
			_check(card.get_node("CollectionSkinArt").self_modulate == Color.WHITE, "unowned skin illustration remains in full color")
			_check(not card.get_node("CollectionOwnership").opened and card.tooltip_text.contains("Chưa sở hữu"), "unclaimed collection skin has a lock and a clear ownership hint")
			_check(card.get_child(0).material.get_shader_parameter("rim_tint") == Catalog.GUN_SKIN_TIERS[rank][2], "slot color follows its rarity rather than ownership")
	_check(count == 21, "all twenty-one skins remain available without duplication")
	catalog._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for dimensions in [Vector2(640,1136),Vector2(375,812),Vector2(480,852)]:
		catalog._root.size = dimensions
		catalog._fit_stage()
		await get_tree().process_frame
		var scroll_rect: Rect2 = catalog._wardrobe_scroll.get_global_rect()
		for grid in catalog._wardrobe_grids:
			for card in grid.get_children():
				var bounds: Rect2 = card.get_global_rect()
				_check(bounds.position.x >= scroll_rect.position.x and bounds.end.x <= scroll_rect.end.x and bounds.size.x >= 44, "collection cards fit phone width without horizontal scrolling")
				var label: Label = card.find_children("*","Label",true,false)[0]
				_check(label.get_minimum_size().y <= label.size.y, "skin names fit the caption without clipping")
		for rank in [4,2,0]:
			catalog._wardrobe_tabs[rank].pressed.emit()
			_check(catalog._wardrobe_tabs[rank].button_pressed and catalog._wardrobe_grids.size() == 5, "rarity buttons jump within the full collection rather than hiding groups")
			var expected: float = minf(catalog._wardrobe_headers[rank].position.y,catalog._wardrobe_scroll.get_v_scroll_bar().max_value-catalog._wardrobe_scroll.get_v_scroll_bar().page)
			_check(absf(catalog._wardrobe_scroll.scroll_vertical-expected) <= 1, "rarity jump lands at the correct group")
	catalog._root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catalog._fit_stage()
	var first: Panel = catalog._wardrobe_grids[1].get_child(1)
	for button in first.find_children("*","Button",true,false):
		button.pressed.emit()
		break
	_check(is_instance_valid(catalog._gun_skin_closeup), "collection skin slots still open the original detail and equipment screen")
	_check(Progress.shared().pearl_total() == pearls, "collection browsing and rarity navigation never spend pearls")
	catalog.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _test_prestige_requirements(board: CanvasLayer) -> void:
	var wallet: int = board._progress.pearl_total()
	var total: int = board._progress.board_count()
	_check(board._prestige_cards.size() == total and board._prestige_requirement_title.text.contains(str(total)), "prestige explains the actual number of prerequisite skins")
	_check(not board._seal_board.visible and not board._seal_cost_panel.visible and not board._seal_instruction.visible, "prestige replaces fragment controls with collection requirements")
	_check(board._prestige_cards[0].get_theme_stylebox("normal").bg_color == Catalog.PRESTIGE_OWNED and board._prestige_cards[1].get_theme_stylebox("normal").bg_color == Catalog.PRESTIGE_MISSING, "green owned and purple missing cards distinguish collection progress")
	_check(board._seal_action.get_theme_stylebox("normal").texture == Catalog.SHOP_BUY and board._seal_action.get_theme_stylebox("pressed").content_margin_top > 0, "prestige action uses native gold button art with pressed feedback")
	_check(board._prestige_steps.size() == total+1 and board._prestige_milestones.visible and not board._seal_progress.visible, "four milestones show three skins plus prestige, while Dragon retains its four prerequisites plus prestige")
	_check(board._prestige_steps[0].get_meta("collection_state") == 2 and board._prestige_steps[-1].get_meta("collection_state") == 0, "received skins and locked prestige have distinct milestone states")
	board._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for dimensions in [Vector2(640,1136),Vector2(375,812),Vector2(480,852)]:
		board._root.size = dimensions
		board._fit_stage()
		await get_tree().process_frame
		var phone := Rect2(Vector2.ZERO,dimensions)
		for control in [board._prestige_preview.get_child(1),board._prestige_requirements,board._seal_progress,board._seal_action]:
			_check(phone.encloses(control.get_global_rect()), "prestige preview, condition, progress and action fit the phone")
		_check(not board._prestige_requirements.get_global_rect().intersects(board._seal_action.get_global_rect()), "large unlock explanation leaves the main action clear")
		for card in board._prestige_cards:
			_check(phone.encloses(card.get_global_rect()) and card.get_global_rect().size.x >= 44 and card.get_global_rect().size.y >= 44, "every prerequisite remains readable and tappable on the phone")
			_check(card.get_child_count() == 1 and card.get_child(0) is TextureRect and card.get_child(0).size.y == 170 and card.get_rect().encloses(Rect2(card.position+card.get_child(0).position,card.get_child(0).size)), "prerequisite cards show only larger unclipped skin art")
		_check(board._prestige_requirement_title.get_minimum_size().x <= 548, "the complete unlock condition fits on one clear line")
		for step in board._prestige_steps:
			_check(phone.encloses(step.get_global_rect()) and step.get_global_rect().size.x >= 44 and step.get_global_rect().size.y >= 44, "skin milestones fit all phone widths and remain tappable")
		_check(not board._prestige_milestones.get_global_rect().intersects(board._prestige_preview.get_child(1).get_global_rect()), "milestones leave the final skin preview unobstructed")
	board._root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board._fit_stage()
	board._prestige_steps[2].pressed.emit()
	_check(board._variant == 2 and not board._prestige_milestones.visible and board._seal_progress.visible, "a milestone opens its exact skin and restores normal fragment progress")
	board._variant = Catalog.PLATINUM
	board._refresh()
	board._prestige_cards[1].pressed.emit()
	_check(board._variant == 1 and board._seal_board.visible and not board._prestige_requirements.visible and board._seal_progress.position.y == 759, "tapping a missing skin restores its original forge board")
	_check(board._progress.pearl_total() == wallet, "opening a prerequisite does not spend pearls")
	board._variant = Catalog.PLATINUM
	board._refresh()
	var saved_claims: int = board._progress._claimed
	var saved_prestige: bool = board._progress.claimed_prestige
	board._progress._claimed = 0
	board._refresh()
	_check(board._seal_progress.value == 0 and board._prestige_cards.all(func(card): return card.get_theme_stylebox("normal").bg_color == Catalog.PRESTIGE_MISSING) and not board._collect.visible, "new collectors see every missing skin and cannot claim prestige early")
	board._progress._claimed = 1 << (total-1)
	board._refresh()
	_check(board._prestige_steps[0].get_meta("collection_state") == 0 and board._prestige_steps[total-1].get_meta("collection_state") == 2, "milestones follow the exact skins earned even when collected out of order")
	board._progress._claimed = (1 << total)-1
	board._refresh()
	_check(board._seal_board.visible and not board._prestige_requirements.visible and not board._collect.visible, "claiming every prerequisite opens the prestige forging board instead of handing the prestige skin over")
	_check(not board._progress.owns_variant(board.selected_collection, Catalog.PLATINUM), "the prestige skin is not owned until its own pieces are forged")
	_check(board._progress.forge_cost(Catalog.PLATINUM, 0) > board._progress.forge_cost(0, 0) and board._progress.forge_chance(Catalog.PLATINUM, 0) < board._progress.forge_chance(0, 0), "prestige pieces cost more and succeed less often")
	_check(not board._progress.claim_prestige(), "the prestige skin cannot be claimed before its board is complete")
	board._progress._prestige_pieces = Progress.FULL_BOARD
	board._refresh()
	_check(board._collect.visible, "a complete prestige board offers the claim action")
	board._progress._prestige_pieces = 0
	board._refresh()
	board._progress.claimed_prestige = true
	board._refresh()
	_check(not board._collect.visible and board._seal_action.visible and board._seal_action.text == "XEM / TRANG BỊ", "claimed prestige preserves the route to equipment")
	_check(board._prestige_steps.all(func(step): return step.get_meta("collection_state") == 2), "all milestones are complete only after prestige is received")
	board._progress._claimed = saved_claims
	board._progress.claimed_prestige = saved_prestige
	board._refresh()

func _test_seal_board(board: CanvasLayer) -> void:
	board._refresh()
	_check(not board._seal_complete_glow.visible, "incomplete fragment bars do not glow")
	_check(PrototypeQA._cheat_button.visible, "seal board keeps the floating test button; it can be dragged aside")
	_check(board._seal_selected == board._default_seal_slot(), "the first affordable seal, in numbered order, is selected by default")
	var original_wallet: int = board._progress.pearl_total()
	board._seal_selected = -1
	board._seal_primary()
	_check(board._progress.pearl_total() == original_wallet, "calling forge without a selection spends nothing")
	board._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for dimensions in [Vector2(640,1136), Vector2(375,812), Vector2(480,852)]:
		board._root.size = dimensions
		board._fit_stage()
		await get_tree().process_frame
		var phone := Rect2(Vector2.ZERO, dimensions)
		for i in 9:
			var button: Button = board._piece_buttons[i]
			var rect := button.get_global_rect()
			_check(phone.encloses(rect) and rect.size.x >= 44 and rect.size.y >= 44, "each seal fits the phone and has a finger-sized hit area")
			for j in range(i+1,9):
				_check(not rect.intersects(board._piece_buttons[j].get_global_rect()), "neighboring seals do not steal each other's taps")
		for control in [board._seal_action, board._board_sources_button]:
			_check(phone.encloses(control.get_global_rect()) and control.get_global_rect().size.y >= 44, "forge and pearl source buttons fit the phone and remain easy to tap")
		_check(not board._seal_board._hero.get_global_rect().intersects(board._seal_progress.get_global_rect()), "central skin does not cover the progress bar")
	board._root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board._fit_stage()
	for slot in [0,3,6]:
		board._piece_buttons[slot].pressed.emit()
		var price: int = board._progress.forge_cost(0,slot/3)
		var chance: int = board._progress.forge_chance(0,slot/3)
		_check(board._seal_selected == slot and board._seal_cost.text == "%d NGỌC" % price and board._seal_chance.text.contains(str(chance)), "selecting each color shows its real price and chance")
	_check(board._progress.pearl_total() == original_wallet, "selecting seals does not spend pearls")
	board._piece_buttons[0].pressed.emit()
	board._progress._pearls = 0
	board._refresh()
	board._seal_action.pressed.emit()
	_check(board._pearl_sources.visible and board._progress.pearl_total() == 0 and not board._busy, "insufficient pearls opens sources without a forge transaction")
	for button in board._pearl_sources.find_children("*","Button",true,false):
		if button.has_meta("qa_resources"):
			button.pressed.emit()
			_check(PrototypeQA._panel.visible and board._progress.pearl_total() == 0, "forge source screen opens test resources directly without granting anything on open")
			PrototypeQA._panel.hide()
	board._pearl_sources.hide()
	board._progress._pearls = original_wallet
	board._refresh()
	for attempt in [0,1,2]:
		var slot := 0 if attempt == 0 else 3
		var succeeds: bool = attempt != 1
		board._piece_buttons[slot].pressed.emit()
		var price: int = board._progress.forge_cost(0,slot/3)
		var chance: int = board._progress.forge_chance(0,slot/3)
		var before: int = board._progress.pearl_total()
		var count: int = board._progress.count_pieces(0)
		var predictor := RandomNumberGenerator.new()
		for candidate in range(1,10000):
			predictor.seed = candidate
			if (predictor.randi_range(1,100) <= chance) == succeeds:
				board._progress._rng.seed = candidate
				break
		board._seal_action.pressed.emit()
		board._seal_action.pressed.emit()
		_check(board._progress.pearl_total() == before-price, "one forge click spends exactly the quoted price even with a repeated tap")
		_check(not board._forge_panel.visible and board._stage.has_node("ForgePearlSpend"), "forge starts its pearl and golden effects on the board with no info popup")
		await _until(func(): return not board._busy and not board._forge_breaking and not board._forge_panel.visible, "seal forge effects settle and return to the ring", 15000)
		_check(board._progress.has_piece(0,slot) == succeeds and board._progress.count_pieces(0) == count+int(succeeds), "success opens only the selected seal and a miss preserves existing seals")
		_check(board._piece_buttons[slot].visible and board._piece_buttons[slot].disabled == succeeds, "opened seals stay visible and unopened seals can be retried")
		var saved := Progress.new(board._progress._save_path)
		saved.select_collection(board.selected_collection)
		_check(saved.pearl_total() == board._progress.pearl_total() and saved.count_pieces(0) == board._progress.count_pieces(0), "ring forge survives save reload using the existing progress format")
		board._touch_guide.refresh()
		await _guide_layout(board)

func _test_inventory_scope() -> void:
	var inventory := InventoryLayer.showInventoryUI()
	inventory.activeTab(ItemConstants.GROUP.EQUIPABLE)
	await get_tree().process_frame
	var tab: InventoryTabUI = inventory._equippableItemTab._tab
	_check(tab._infos.size() == 5 and tab._cells.size() == 5, "wardrobe shows exactly five test bases, whether owned or not")
	var ids: Array = tab._infos.map(func(item): return item.getId())
	_check(ids[0] == 30093 and ids[1] == 30050 and ids[2] in [31017,30081] and ids[3] == 20992 and ids[4] == 20997, "visible wardrobe is Duck, Divine Swords, Child Singer, Card Master and Fire Dragon")
	_check(tab._categories == [ItemConstants.CATEGORY.GUN_SKIN], "unrelated equipment category tabs are hidden in the test wardrobe")
	tab.activeTabCategory(ItemConstants.CATEGORY.WING)
	_check(tab._currentCategory == ItemConstants.CATEGORY.GUN_SKIN and tab._infos.size() == 5, "empty fitting slots cannot switch to unsupported outfits")
	var manager := ItemsManager.getInstance()
	var base := manager.getItemInventory(31017)
	var alias := manager.getItemInventory(30081)
	var base_amount: float = base.getAmount()
	var alias_amount: float = alias.getAmount()
	base.setAmount(0)
	alias.setAmount(1)
	inventory._equippableItemTab.reload(InventoryUtils.getInventoryEquipItems())
	_check(tab._infos.size() == 5 and tab._infos[2].getId() == 30081, "owned legacy Singer base appears once and remains usable")
	base.setAmount(base_amount)
	alias.setAmount(alias_amount)
	inventory.queue_free()
	await get_tree().process_frame

func _test_fish_motion(room: RoomScene) -> void:
	await _until(func(): return room.fishManager.liveFish.size() >= 7, "fish room starts populated on the new native routes")
	var paths := {}
	var before := {}
	for fish in room.fishManager.liveFish:
		_check(not fish.mover.listPoints.is_empty() and not fish.isMovingDone, "all initial fish have a valid live route")
		var points: PackedVector2Array = fish.mover.listPoints
		paths[str(points[0])+str(points[points.size()/2])+str(points[-1])] = true
		before[fish.hordeId] = fish.position
	_check(paths.size() >= 6, "actual client uses multiple paths instead of piling fish onto one orbit")
	var clock: float = room.fishManager.currentTime
	for a in room.fishManager.liveFish:
		for b in room.fishManager.liveFish:
			if a.hordeId >= b.hordeId:
				continue
			var near := 0.0
			for sample in 25:
				var pa: Vector2 = a.mover.getSmoothPose(clock+sample*.25)[0]
				var pb: Vector2 = b.mover.getSmoothPose(clock+sample*.25)[0]
				var inside := Rect2(0,100,640,960).has_point(pa) and Rect2(0,100,640,960).has_point(pb)
				near = near+.25 if inside and pa.distance_to(pb)<35 else 0.0
				_check(near < 1.5, "native client trajectories do not swim stuck together")
	Engine.time_scale = 1.0
	await get_tree().create_timer(.4,true,false,true).timeout
	var moving := 0
	for fish in room.fishManager.liveFish:
		_check(is_finite(fish.position.x) and is_finite(fish.position.y), "rendered fish positions stay finite")
		if before.has(fish.hordeId) and fish.position.distance_to(before[fish.hordeId]) > 1:
			moving += 1
	_check(moving >= 5, "live fish visibly advance along their paths")
	Engine.time_scale = 4.0

func _test_playtest_resources(room: RoomScene) -> void:
	await _until(func(): return MedalShopData.getInstance().getQuickBuyItems().size() == 4, "prototype supplies all four in-room shop items")
	var inventory := ItemsManager.getInstance()
	var before: float = inventory.getItemInventory(10006).getAmount() if inventory.getItemInventory(10006) else 0.0
	var shells: float = LobbyModule.getInstance().getMyUserInfo().get("medal",0)
	room.guiSkillItemList.btnQuickBuy.pressed.emit()
	await _until(func(): return is_instance_valid(MedalShopQuickBuyPopup.getCurrent()) and MedalShopQuickBuyPopup.getCurrent()._cells.size() == 4, "real plus button opens a populated quick shop")
	var shop := MedalShopQuickBuyPopup.getCurrent()
	var cell := shop.getItemWidgetById(10006)
	_check(cell != null and cell.getItemId() == 10006, "quick shop renders the existing tracker icon and item")
	if cell == null:
		return
	cell.ui("_btnItem").button_down.emit()
	cell.ui("_btnItem").button_up.emit()
	await _until(func(): return inventory.getItemInventory(10006) != null and inventory.getItemInventory(10006).getAmount() == before+1, "actual quick-buy button adds exactly one item")
	_check(LobbyModule.getInstance().getMyUserInfo().get("medal",0) == shells-20, "quick shop deducts the displayed shell price")
	shop.hide_popup()
	var pearls: int = Progress.shared().pearl_total()
	var kit_clicked := false
	for button in PrototypeQA._panel.find_children("*","Button",true,false):
		if button.text == "CHUẨN BỊ TEST ĐẦY ĐỦ":
			button.pressed.emit()
			kit_clicked = true
			break
	_check(kit_clicked, "playtest preparation is available through the real cheat menu")
	await _until(func(): return inventory.getItemInventory(10007) != null and inventory.getItemInventory(10007).getAmount() >= 50 and Progress.shared().pearl_total() == pearls+1000, "preparation grants ammunition budget, support items, bases and forge materials")
	for id in [10006,10005,10007,10010]:
		_check(room.guiSkillItemList.getSkillById(id).getAmount() >= 50, "server inventory reaches the original in-room item bar")
	var tracker := room.guiSkillItemList.getSkillById(10006)
	var quantity: float = tracker.getAmount()
	tracker.useItem(false)
	await _until(func(): return tracker.isUsing() and tracker.getAmount() == quantity-1, "bought tracker activates and consumes exactly one item")
	room.guiSkillItemList.getSkillById(10007).useItem(false)
	await _until(func(): return room.isFreeze, "bought freeze item stops the room")
	room.guiSkillItemList.getSkillById(10010).useItem(false)
	await _until(func(): return not room.isFreeze, "bought defrost item resumes the room")
	PrototypeQA._send("boss",0)
	await get_tree().create_timer(.6,true,false,true).timeout
	var boss_pearls: int = Progress.shared().pearl_total()
	PrototypeQA._send("defeat_boss",0)
	await _until(func(): return Progress.shared().pearl_total() > boss_pearls, "test boss defeat reaches the existing pearl reward flow",12000)

func _test_intro() -> void:
	Entry.open_collection_shop()
	var catalog := ScreenMgr.getCurrScreen().get_node("SkinPuzzleCatalog")
	await get_tree().process_frame
	var guide: Control = catalog._touch_guide
	guide.refresh()
	_check(is_instance_valid(guide.intro) and guide.intro.visible, "feature starts a short visual preview")
	_check(not is_instance_valid(catalog._entry_guide), "automatic flow does not reopen the full text poster")
	var before: int = Progress.shared().pearl_total()
	await _guide_layout(catalog)
	guide.finish_intro()
	guide.refresh()
	_check(guide.step == "collection" and is_instance_valid(guide.target), "first hint points to an existing collection banner")
	await _guide_layout(catalog)
	for child in guide.target.get_children():
		if child is Button:
			child.pressed.emit()
			break
	guide.refresh()
	_check(guide.step == "upgrade" and is_instance_valid(guide.target), "touching banner advances to original upgrade button")
	await _guide_layout(catalog)
	catalog._show_guide(catalog._stage)
	guide.refresh()
	_check(not guide.visible and is_instance_valid(catalog._entry_guide), "question-mark poster remains available without overlapping touch guide")
	Guide.restart(catalog)
	await get_tree().process_frame
	guide.refresh()
	_check(guide.visible, "touch guidance can be replayed from the poster")
	guide.finish()
	_check(not guide.visible and not guide.journey.active, "skip hides the guidance")
	_check(Progress.shared().pearl_total() == before, "preview and skipping never spend or grant pearls")
	var saved := ConfigFile.new()
	saved.load(guide.journey.save_path)
	_check(bool(saved.get_value("guide", "finished", false)), "skip is remembered per profile")
	saved.set_value("guide", "finished", false)
	saved.save(guide.journey.save_path)
	guide.journey.active = true
	guide.journey.intro_seen = true
	catalog.queue_free()
	await get_tree().process_frame

func _guide_layout(catalog: CanvasLayer) -> void:
	catalog._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for dimensions in [Vector2(640,1136), Vector2(375,812), Vector2(480,852)]:
		catalog._root.size = dimensions
		catalog._fit_stage()
		await get_tree().process_frame
		var guide: Control = catalog._touch_guide
		guide.refresh()
		await get_tree().process_frame
		var panel: Control = guide.intro if is_instance_valid(guide.intro) and guide.intro.visible else guide.bubble
		var bounds := panel.get_rect()
		_check(Rect2(Vector2.ZERO, Vector2(640,1136)).encloses(bounds), "guide stays inside phone stage " + str(dimensions))
		var physical := panel.get_global_rect()
		_check(physical.position.x >= -1 and physical.end.x <= dimensions.x+1 and physical.end.y <= dimensions.y+1, "guide stays inside phone viewport " + str(dimensions))
		for label in panel.find_children("*", "Label", true, false):
			_check(label.size.y + 1 >= label.get_minimum_size().y, "guide labels fit without clipping")
		for button in panel.find_children("*", "Button", true, false):
			if button.visible:
				_check(button.get_global_rect().size.y >= 43, "guide buttons remain easy to tap on a phone")
		if panel == guide.bubble and is_instance_valid(guide.target):
			_check(not bounds.intersects(guide.focus_rect), "guide bubble does not cover its action")
		for image in panel.find_children("*", "TextureRect", true, false):
			_check(image.expand_mode == TextureRect.EXPAND_IGNORE_SIZE and image.size.y < 500, "guide art respects its display frame")
		_check(guide.mouse_filter == Control.MOUSE_FILTER_IGNORE, "guidance leaves the original controls interactive")
	catalog._root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catalog._fit_stage()

func _until(predicate: Callable, description: String, timeout_ms := 8000) -> void:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(bool(predicate.call()), description)

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		push_error("[SkinQA] " + description)

## Event16 (festival fruits) offline: the info reply (exchanges, fruits per gun power), enter (my fruits), drop rates
## (super mode guns with the same rates merged), a fruit drop (kept for the boss board), exchange checks, the theme
## (frames / layouts / fish spine of the theme); "Đổi" tapped on a blind box row (eternal frame) -> the exchange, the
## claim layer, the box open / quick open popups above it (lobby + room).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event16.gd [shot_dir]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const F := Event16Constants.FRUIT_IDS
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var net := Event16NetworkHandler.getInstance()
	var mgr := Event16Manager.getInstance()
	var data := Event16Data.getInstance()
	data.clearLogin()
	net.onEvent16Info({"endTime": Time.get_unix_time_from_system() + 3600, "tokenPrice": 1000, "tokenUnit": 1,
		"exchanges": [
			{"id": 1, "requires": [{"fruitId": F[0], "amount": 2}, {"fruitId": F[1], "amount": 1}], "rewards": [{"itemId": -2, "amount": 5000}]},
			{"id": 2, "requires": [{"fruitId": F[2], "amount": 3}], "rewards": [{"itemId": 10007, "amount": 1}]}],
		"ingameDrops": [{"gunValue": 100, "fruitIds": [F[0], F[1]]}, {"gunValue": 1000, "fruitIds": [F[2]]}],
		"rarePityRemain": 7})
	_check("enabled + exchanges (reversed)", data.isEnabled() and data.getMilestones().size() == 2 and data.getMilestones()[0].getMilestoneId() == 2)
	_check("fruits per gun", data.getFruitsWithGunId(100) == [F[0], F[1]] and data.getFruitsWithGunId(5) == [] and data.getAllFruitIds() == [F[0], F[1], F[2]])
	_check("milestone rewards", data.getMilestones()[1].getRewards()[0].getID() == -2 and data.getMilestones()[1].hasItem(-2))
	net.onEvent16Enter({"fruits": [{"fruitId": F[0], "amount": 3}, {"fruitId": F[1], "amount": 1}]})
	_check("enter: my fruits", data.getFruitAmount(F[0]) == 3 and data.getFruitAmount(F[2]) == 0)
	_check("exchange 1 x1 ok, x2 not", data.tryMultiple(1, 1) and not data.tryMultiple(1, 2) and not data.tryMultiple(2, 1))
	_check("red dot", data.hasReddot())
	var got := []
	EventBus.addListenerToNode(self, Event16NetworkHandler.EVENT16_FRUIT_DROP, func(d): got.append(d))
	net.onEvent16FruitDrop({"fruitId": F[2], "amount": 2})
	_check("fruit drop: added, event, kept once", data.getFruitAmount(F[2]) == 2 and got.size() == 1 \
		and data.getDropFruitInfo().getID() == F[2] and data.getDropFruitInfo() == null)
	net.onEvent16DropRate({"dropRates": [
		{"gunValue": 50000, "rates": [{"fruitId": F[0], "rate": 10, "amount": 1}]},
		{"gunValue": 20000, "rates": [{"fruitId": F[0], "rate": 5, "amount": 1}]},
		{"gunValue": 100, "rates": [{"fruitId": F[0], "rate": 10, "amount": 1}]}]})
	var rates := data.getTokenRate()
	_check("drop rates: super mode guns merged", rates.size() == 2 and rates[0].gunMin == 20000 and rates[0].gunMax == 50000)
	# theme: the fruit icon of the theme sheet, the layouts of the theme folder, the fish spine
	mgr.setTheme(Event16Constants.THEME.XMAS)
	var tex := mgr.getFrame(Event16Constants.getFruitImageFromId(F[0]))
	_check("theme frame", tex != null and tex.resource_path.contains("event16-xmas"))
	_check("theme layout", mgr.getCCS("Event16Layer").ends_with("Event16Layer.tscn") and ResourceLoader.exists(mgr.getCCS("Event16Layer")))
	_check("theme fish spine", mgr.getFishSpineAtlas() == Res.spine_Tiencalehoi_xmas)
	mgr.setTheme(Event16Constants.THEME.BLACK_FRIDAY)
	_check("BLACK_FRIDAY: theme frame / layout / spine", mgr.getFrame(Event16Constants.getFruitImageFromId(F[0])) != null 		and mgr.getCCS("Event16Layer").contains("black-friday") and mgr.getFishSpineAtlas() == Res.spine_Tiencalehoi_black_friday)
	mgr.setTheme(Event16Constants.THEME.FRUIT)
	await _layer(data)
	await _basket(net, data)
	await _room(net, data)
	await _exchangeBlindBox(data)
	data.clearLogin()
	return _fail


## captures the exchange requests (the reply is given by the test)
class StubNet extends Event16NetworkHandler:
	var sent: Array = []
	func sendExchangeRequest(milestoneId: int, multiple: int) -> void:
		sent.append([milestoneId, multiple])


## captures the box open / quick open requests
class StubBlindBoxNet extends BlindBoxManager.Network:
	var opens: Array = []
	var quickOpens: Array = []
	func sendOpenBlindBox(boxId: int, boxAmount: int) -> void:
		BlindBoxManager.getInstance().setPendingOpenBlindBox(true)
		opens.append([boxId, boxAmount])
	func sendQuickOpenBlindBox(boxes: Array) -> void:
		quickOpens.append(boxes)


## the control the GUI gives a press at p (Godot input goes by the tree order, not z_index)
func _hoveredAt(p: Vector2) -> Control:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	get_viewport().push_input(m, true)
	await get_tree().process_frame
	return get_viewport().gui_get_hovered_control()


func _tapAt(p: Vector2) -> void:
	await _hoveredAt(p)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		get_viewport().push_input(e, true)
		await get_tree().process_frame


static func _centre(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


static func _within(c: Control, root: Node) -> bool:
	return c != null and (c == root or root.is_ancestor_of(c))


## "Đổi" on the rows giving a blind box (the first row, the eternal frame + glow over the row): a real tap on the
## button sends the exchange (the frame, PASS once in the list, took the press), then the server's replies: the claim
## layer, the gun / wings box opened at once (BLIND_BOX_OPEN -> the gacha popup), the normal box quick opened after
## the inventory list (BLIND_BOX_QUICK_OPEN -> the reward popup), each above the Event16 layer, in the lobby and a room
func _exchangeBlindBox(data: Event16Data) -> void:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var im := ItemsManager.getInstance()
	var eternal = null
	for c in im._configs.values():
		if EndlessBossUtils.isEternalConfig(c) and not im.checkItemGroup(c.getId(), ItemConstants.GROUP.BLIND_BOX):
			eternal = c.getId()
			break
	var skins := im.getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN])
	var gift := {"itemId": skins[0].getId() if skins.size() > 0 else -2, "amount": 1}
	var net0 := Event16NetworkHandler._inst
	var stub := StubNet.new()
	Event16NetworkHandler._inst = stub
	var bb := BlindBoxManager.getInstance()
	var bbNet0 := bb._network
	var bbStub := StubBlindBoxNet.new()
	bb._network = bbStub
	var tm := TutorialManager.getInstance()
	var loggedIn0 := Net.getIsLoggedIn()
	var firstLoad0 = tm._firstLoadResDone
	var screen0 = ScreenMgr._current
	var scene0 := get_tree().current_scene
	Net.setIsLoggedIn(false)  # (offline: no packets) the quick open gate is ScreenMgr's screen + the lobby loaded
	tm._firstLoadResDone = true
	var cases := [[ItemConstants.ITEM_ID.BLIND_BOX_GUN, "lobby"], [ItemConstants.ITEM_ID.BLIND_BOX_WINGS, "lobby"],
		[ItemConstants.ITEM_ID.BLIND_BOX_WHITE, "lobby"], [ItemConstants.ITEM_ID.BLIND_BOX_GUN, "room"],
		[ItemConstants.ITEM_ID.BLIND_BOX_WHITE, "room"]]
	for cs in cases:
		var box: int = cs[0]
		var where: String = cs[1]
		var tag := "%d %s" % [box, where]
		var screen: Control
		if where == "room":
			LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 500000, "avatar": "", "level": 30}
			RoomModule.getInstance().myUserId = 1
			var room := RoomScene.new()
			get_tree().root.add_child(room)
			var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
			z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 500000, "gunPower": 100, "level": 30}]
			room.onZoneInfo(z)
			screen = room
		else:
			screen = Control.new()
			screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			get_tree().root.add_child(screen)
		get_tree().current_scene = screen
		ScreenMgr._current = screen
		stub.sent = []
		var rewards := [{"itemId": box, "amount": 1}, {"itemId": ItemConstants.ITEM_ID.GEM, "amount": 59900},
			{"itemId": ItemConstants.ITEM_ID.GOLD, "amount": 99900}]
		var exchanges := [{"id": 9, "requires": [{"fruitId": F[0], "amount": 50}, {"fruitId": F[1], "amount": 26},
			{"fruitId": F[2], "amount": 10}, {"fruitId": F[3], "amount": 4}, {"fruitId": F[4], "amount": 2}], "rewards": rewards}]
		if eternal != null:
			exchanges.append({"id": 8, "requires": [{"fruitId": F[0], "amount": 1}], "rewards": [{"itemId": eternal, "amount": 1}]})
		stub.onEvent16Info({"endTime": Time.get_unix_time_from_system() + 3600, "tokenPrice": 1000, "tokenUnit": 1,
			"exchanges": exchanges, "ingameDrops": [{"gunValue": 100, "fruitIds": F}]})
		data.setCurrentFruit({F[0]: 60, F[1]: 30, F[2]: 20, F[3]: 10, F[4]: 5})
		var layer := Event16Manager.getInstance().showEventLayer()
		await get_tree().create_timer(1.0).timeout
		var rows := {}
		for w in layer._milestoneWidgets:
			rows[w.getMilestoneId()] = w
		var row: Event16Views.MilestoneWidget = rows.get(9)
		var btn: Control = row.ui("_btnExchange") if row else null
		_check("%s: box row affordable, eternal frame shown" % tag, row != null and row.canExchange() \
			and (row.ui("_frameEternal1") as Control).visible)
		var hov: Control = await _hoveredAt(_centre(btn))
		_check("%s: the press at the exchange button reaches it (not the eternal frame)" % tag, _within(hov, btn))
		if shots != "" and box == ItemConstants.ITEM_ID.BLIND_BOX_GUN and where == "lobby":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join("event16_exchange_box_row.png"))
		await _tapAt(_centre(btn))
		_check("%s: tap -> exchange sent" % tag, stub.sent == [[9, 1]])
		# a tap on the box reward reaches the list's tap (through the IGNORE image), on the reward -> the box contents
		# (Event16Layer hit-tests get_global_mouse_position: the real cursor, not the pushed press, so onTap here)
		if where == "lobby":
			var rw = row.getRewardWidgets()[0]
			var rp: Vector2 = rw._img.get_global_rect().get_center()
			var listTaps := [0]
			var onListTap := func(_r): listTaps[0] += 1
			layer._list.item_clicked.connect(onListTap)
			await _tapAt(rp)
			layer._list.item_clicked.disconnect(onListTap)
			rw.onTap()
			await get_tree().create_timer(0.5).timeout
			var info := screen.get_node_or_null("BlindPopupInfoPopup")
			_check("%s: tap on the box reward -> the list's tap on it, its info popup" % tag, listTaps[0] == 1 \
				and rw.hitTip(rp) and info != null)
			if info:
				info.queue_free()
				await get_tree().process_frame
		if rows.has(8):
			var b8: Control = rows[8].ui("_btnExchange")
			await _tapAt(_centre(b8))
			_check("%s: eternal row (glow): tap -> exchange sent" % tag, stub.sent == [[9, 1], [8, 1]])
		# the server: the exchange reply, then the box comes into the inventory
		stub.onEvent16Exchange({"resultCode": Event16Constants.EXCHANGE.SUCCESS, "rewards": rewards,
			"fruits": [{"fruitId": F[0], "amount": 10}]})
		await get_tree().process_frame
		var claim: ClaimItemLayer = null
		for c in screen.get_children():
			if c is ClaimItemLayer:
				claim = c
		_check("%s: claim layer shown above the Event16 layer" % tag, claim != null and claim.get_index() > layer.get_index() \
			and claim.z_index >= layer.z_index and data.getFruitAmount(F[0]) == 10)
		var opensBefore := bbStub.opens.size()
		Net.setIsLoggedIn(true)  # the quick open gate (offline: a packet sent shows the lost connection popup)
		if im.checkItemCategory(box, ItemConstants.CATEGORY.BB_NORMAL):
			LobbyModule.getInstance().cmdReceiveInventory({"simpleItems": [{"itemId": box, "quantity": 1}]})
			await get_tree().create_timer(0.1).timeout
			_check("%s: normal box: quick open sent" % tag, bbStub.quickOpens.size() == 1 \
				and bbStub.quickOpens[0] == [{"boxId": box, "boxAmount": 1}])
			bbStub.quickOpens = []
			bbStub.onQuickOpenBlindBoxResponse({"boxes": [{"boxId": box, "boxAmount": 1}], "rewards": [gift]})
		else:
			im.addItemInventoryAmount(box, 1)
			_check("%s: gun / wings box: opened at once" % tag, bbStub.opens.size() == opensBefore + 1 and bbStub.opens[-1] == [box, 1])
			bbStub.onOpenBlindBoxResponse({"boxId": box, "rewards": [gift]})
		await get_tree().create_timer(1.0).timeout
		if shots != "" and where == "lobby":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join("event16_exchange_box_%d.png" % box))
		var pop: Control = screen.get_node_or_null("BlindBoxRewardPopup" if im.checkItemCategory(box, ItemConstants.CATEGORY.BB_NORMAL) \
			else "BlindBoxOpenPopup")
		_check("%s: box popup shown, drawn and taken above the claim layer + Event16 layer" % tag, pop != null and pop.visible \
			and pop.get_index() > layer.get_index() and pop.get_index() > claim.get_index() and pop.z_index >= claim.z_index)
		hov = await _hoveredAt(get_viewport().get_visible_rect().get_center())
		_check("%s: a press at the centre goes to the box popup" % tag, _within(hov, pop))
		if pop is BlindBoxOpenPopup:
			(pop as BlindBoxOpenPopup)._onSkipGachaPressed()
			await get_tree().create_timer(2.5).timeout
			(pop as BlindBoxOpenPopup).collectItems()
		elif pop is BlindBoxRewardPopup:
			var cb: Control = (pop as BlindBoxRewardPopup)._btnClaim
			await get_tree().create_timer(1.0).timeout
			await _tapAt(_centre(cb))
		await get_tree().create_timer(3.0).timeout
		_check("%s: box flow done, queue free" % tag, not is_instance_valid(pop) \
			and not RewardOpeningQueueManager.getInstance().isBusy() and not bb.isPendingOpenBlindBox())
		# the claim layer: its button, then closed (the offline lost connection popup, on the system popup layer above
		# everything, out of the way)
		var lost := PopupManager.getPopupLayer().get_node_or_null("POPUP_DISCONNECTED")
		if lost:
			lost.free()
		if is_instance_valid(claim):
			hov = await _hoveredAt(_centre(claim._btnClaim))
			_check("%s: claim button takes the press" % tag, _within(hov, claim._btnClaim))
			await _tapAt(_centre(claim._btnClaim))
			await get_tree().create_timer(2.5).timeout
		Net.setIsLoggedIn(false)
		lost = PopupManager.getPopupLayer().get_node_or_null("POPUP_DISCONNECTED")
		if lost:
			lost.free()  # it outlives the screen now
		layer.hide_popup()
		await get_tree().create_timer(0.5).timeout
		screen.queue_free()
		await get_tree().process_frame
	Net.setIsLoggedIn(loggedIn0)
	tm._firstLoadResDone = firstLoad0
	ScreenMgr._current = screen0
	get_tree().current_scene = scene0
	bb._network = bbNet0
	Event16NetworkHandler._inst = net0


func _room(net: Event16NetworkHandler, data: Event16Data) -> void:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 500000, "avatar": "", "level": 30}
	var rm := RoomModule.getInstance()
	rm.myUserId = 1
	rm.gunList = [{"gunID": 0, "gunPower": 100}, {"gunID": 1, "gunPower": 1000}]
	rm.curGunChannel = [{"gunPower": 100, "isActive": true}, {"gunPower": 1000, "isActive": true}]
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 500000, "gunPower": 100, "level": 30}]
	room.onZoneInfo(z)
	room.myGun.changeGun(0)
	await get_tree().create_timer(0.3).timeout
	_check("event16 icon in the column", room._iconEvent16 != null and room.getFeatureLayout().getNodes().has(room._iconEvent16))
	var orbit: int = OrbitConfig.orbitList.keys()[0]
	var n := OrbitConfig.getOrbitById(orbit).size()
	room.addFishToWave({"hordeId": 701, "fishId": RoomConstants.FishType.FESTIVAL_FISH, "orbitId": orbit, "appearSecond": -n / 60.0 * 0.5,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}})
	await get_tree().create_timer(1.3).timeout
	var ff: Fish = room.fishManager.getFishByHordeId(701)
	_check("festival fish: theme spine + fruit bubble of my gun (100)", ff != null and ff.spineSkin != null and ff._imgBubble != null 		and ff._fruitPool == [F[0], F[1]] and ff._imgFruit.texture != null)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("event16_fish.png"))
	room.myGun.changeGun(1)
	EventBus.dispatchCustomEvent(CustomEvent.ON_GUN_CHANGED)
	_check("fruit follows my gun (1000)", ff._fruitPool == [F[2]])
	# I catch it: the fruit drop comes, my festival board shows the theme title + the fruit; it flies to the icon after
	net.onEvent16FruitDrop({"fruitId": F[2], "amount": 3})
	room.onResponseFire({"userId": 1, "hordeId": 701, "amountDead": 1, "reward": 300000, "goldBonus": 0, "gold": 800000,
		"exp": 10, "prize": 0, "hitRate": 0, "jackpotReward": 0})
	await get_tree().create_timer(0.5).timeout
	var board: ShareBoard = null
	for c in room.get_children():
		if c is ShareBoard and c.boardClass == "FestivalFishBoard":
			board = c
	_check("festival board: theme title, avatar placed, fruit", board != null and board._roles["_title"].texture != null 		and board._roles["_avatar"].position != Vector2.ZERO and board.getAttachedItemData() != null and board._board.has_node("_imgFruit"))
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("event16_board.png"))
	var flying := [false]
	var spy := func():
		if room.get_children().any(func(c): return c is Sprite2D and c.texture and c.texture.resource_path.contains("fruit_icon")):
			flying[0] = true
	get_tree().process_frame.connect(spy)
	await get_tree().create_timer(4.5).timeout
	get_tree().process_frame.disconnect(spy)
	_check("fruit flies to the event16 icon after the board", flying[0])
	room.queue_free()
	await get_tree().process_frame


## basket mode (basketLimit > 0): every gun drops the basket, nothing once today's limit is reached; the layer hides the
## guide button (the 2 others centred) and shows "N/limit <basket>", the tutorial step 2 + the limit hint
func _basket(net: Event16NetworkHandler, data: Event16Data) -> void:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var basket := ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET
	var changed := [0]
	EventBus.addListenerToNode(self, CustomEvent.EVENT16_BASKET_CHANGED, func(_d = null): changed[0] += 1)
	net.onEvent16Info({"endTime": Time.get_unix_time_from_system() + 3600, "tokenPrice": 1000, "tokenUnit": 1,
		"exchanges": [{"id": 1, "requires": [{"fruitId": F[0], "amount": 2}], "rewards": [{"itemId": -2, "amount": 5000}]}],
		"ingameDrops": [{"gunValue": 100, "fruitIds": [F[0], basket]}], "basketToday": 2, "basketLimit": 5,
		"festivalMermaidPrize": 1234})
	_check("basket: mode on, progress, prize, event", data.isBasketMode() and data.getBasketToday() == 2 		and data.getBasketLimit() == 5 and data.getFestivalMermaidPrize() == 1234 and changed[0] == 1)
	_check("basket: drop pool = the basket, the basket is no fruit id", data.getInGameDropPool(100) == [basket] 		and data.getAllFruitIds() == [F[0]] and Event16Constants.getFruitImageFromId(basket) != "")
	net.onEvent16FruitDrop({"fruitId": F[0], "amount": 1, "fromBasket": true, "basketToday": 5, "basketLimit": 5})
	_check("basket: limit reached -> nothing to drop", data.isBasketLimitReached() and data.getInGameDropPool(100) == [] 		and changed[0] == 2)
	data.setBasketProgress(3, 5)
	var mgr := Event16Manager.getInstance()
	var theme0 := mgr.getTheme()
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene0 := get_tree().current_scene
	get_tree().root.add_child.call_deferred(screen)
	await get_tree().process_frame
	get_tree().current_scene = screen
	for theme in [Event16Constants.THEME.BLACK_FRIDAY, Event16Constants.THEME.FALL]:
		mgr.setTheme(theme)
		var layer := Event16Layer.new()
		screen.add_child(layer)
		layer.show_popup()
		await get_tree().create_timer(0.8).timeout
		var tag := "black_friday" if theme == Event16Constants.THEME.BLACK_FRIDAY else "fall"
		var btnRate: Control = layer.ui("_btnRate") if layer.hasUi("_btnRate") else null
		_check(tag + ": guide hidden, buttons centred", btnRate == null or (not btnRate.visible 			and is_equal_approx(Event16Layer._centerX(layer.ui("_btnPlayNow")) - Event16Layer._centerX(layer.ui("_btnPay")),
				layer._btnPlayNowOriginX - layer._btnPayOriginX)))
		_check(tag + ": basket limit line", layer._nodeBasketLimit == null or (layer._nodeBasketLimit.visible 			and layer._txtBasketLimit.getPlainString().contains("3/5")))
		if shots != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join("event16_basket_%s.png" % tag))
		layer._onBtnHelpClicked()
		await get_tree().create_timer(1.8).timeout
		_check(tag + ": tutorial basket hint", layer._tutorial._txtBasketLimitHint.visible 			and layer._tutorial._txtCallout02.getPlainString() != "")
		if shots != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join("event16_basket_tut_%s.png" % tag))
		layer.queue_free()
		await get_tree().process_frame
	data.setBasketProgress(0, 0)
	mgr.setTheme(theme0)
	get_tree().current_scene = scene0
	screen.queue_free()
	# back to the fruits of the first info
	net.onEvent16Info({"endTime": Time.get_unix_time_from_system() + 3600, "tokenPrice": 1000, "tokenUnit": 1,
		"exchanges": [
			{"id": 1, "requires": [{"fruitId": F[0], "amount": 2}, {"fruitId": F[1], "amount": 1}], "rewards": [{"itemId": -2, "amount": 5000}]},
			{"id": 2, "requires": [{"fruitId": F[2], "amount": 3}], "rewards": [{"itemId": 10007, "amount": 1}]}],
		"ingameDrops": [{"gunValue": 100, "fruitIds": [F[0], F[1]]}, {"gunValue": 1000, "fruitIds": [F[2]]}]})
	_check("basket mode off again", not data.isBasketMode() and data.getInGameDropPool(100) == [F[0], F[1]])


## the exchange layer: my fruits, one row per exchange, the multiple, exchange enabled when affordable
func _layer(data: Event16Data) -> void:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene0 := get_tree().current_scene
	get_tree().root.add_child.call_deferred(screen)
	await get_tree().process_frame
	get_tree().current_scene = screen
	data.setCurrentFruit({F[0]: 5, F[1]: 2, F[2]: 2})
	var layer := Event16Manager.getInstance().showEventLayer()
	await get_tree().create_timer(0.8).timeout
	if TapProbe.enabled():
		await TapProbe.run(self, layer, "event16")
		return
	_check("layer: my fruits + exchange rows", layer != null and layer._myFruitWidgets.size() == 3 and layer._milestoneWidgets.size() == 2)
	var ex1: Event16Views.MilestoneWidget = null
	var ex2: Event16Views.MilestoneWidget = null
	for w in layer._milestoneWidgets:
		if w.getMilestoneId() == 1: ex1 = w
		if w.getMilestoneId() == 2: ex2 = w
	_check("exchange 1 affordable x2, exchange 2 not", ex1 != null and ex1.canExchange() and ex1._maxMultiple == 2 		and ex2 != null and not ex2.canExchange())
	ex1._adjustMultiple(1)
	_check("multiple x2", ex1._multiple == 2 and (ex1.ui("_txtExchange") as Label).text.ends_with("x2"))
	ex1._adjustMultiple(5)
	_check("multiple capped at the max", ex1._multiple == 2)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("event16_layer.png"))
	# item tip: a tap on a reward (with an item config) shows the hint, a tap elsewhere hides it
	var tipRw = null
	for mw in layer._milestoneWidgets:
		for rw in mw.getRewardWidgets():
			if tipRw == null and rw.hitTip(rw._img.get_global_rect().get_center()) 					and not ItemsManager.getInstance().checkItemGroup(rw._itemId, ItemConstants.GROUP.BLIND_BOX):
				tipRw = rw
	if tipRw == null:
		print("SKIP item tip: no reward with an item config")
	else:
		tipRw.onTap()
		await get_tree().create_timer(0.4).timeout
		var hint: ItemHint = layer._hintDelegate.getHint()
		_check("item tip shown", hint != null and hint.visible and hint.getCurrentItemID() == tipRw._itemId)
		layer.hideItemHint()
		await get_tree().create_timer(0.4).timeout
	# help: the tutorial steps pop in; rates: one row per gun (super mode range merged), my gun's row
	layer._onBtnHelpClicked()
	await get_tree().create_timer(1.8).timeout
	var tut: Event16Tutorial = layer._tutorial
	_check("tutorial shown, steps in", tut != null and tut.visible and tut._stepNodes.size() == 4 and tut._stepNodes[3].scale.x > 0.9)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("event16_tutorial.png"))
	tut.hide_popup()
	await get_tree().create_timer(0.5).timeout
	var rp := Event16TokenRatePopup.showPopup(100)
	await get_tree().create_timer(1.0).timeout
	_check("rate popup: a row per gun", rp != null and rp._milestones.size() == data.getTokenRate().size() and rp._milestones.size() == 2)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("event16_rates.png"))
	rp.hide_popup()
	await get_tree().create_timer(0.5).timeout
	data.setCurrentFruit({F[0]: 1})
	EventBus.dispatchCustomEvent(Event16NetworkHandler.EVENT16_CHANGE_FRUIT)
	_check("fruits change: exchange 1 no longer affordable", not ex1.canExchange() and ex1._multiple == 1)
	layer.hide_popup()
	await get_tree().create_timer(0.5).timeout
	# TET: the layout's "show" timeline plays instead of the zoom in
	var mgr := Event16Manager.getInstance()
	var theme0 := mgr.getTheme()
	mgr.setTheme(Event16Constants.THEME.TET)
	var tet := Event16Manager.getInstance().showEventLayer()
	await get_tree().create_timer(0.3).timeout
	_check("TET: show timeline playing", tet != null and tet._action != null and tet._action.is_playing() 		and tet._action.current_animation == "show" and tet._isShowing)
	await get_tree().create_timer(1.0).timeout
	_check("TET: shown", not tet._isShowing and tet.visible)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("event16_tet.png"))
	tet.hide_popup()
	await get_tree().create_timer(0.5).timeout
	mgr.setTheme(theme0)
	get_tree().current_scene = scene0
	screen.queue_free()

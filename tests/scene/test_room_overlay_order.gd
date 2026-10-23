## The overlays of a catch, all at once, drawn in the JS order. In the JS the running scene (RoomScene: cc.Scene)
## holds RoomLayer (z 0), then the broadcast layer (z 0, added next), then the popups (PopupManager.getParentForPopup
## = the running scene: inform z 0, showPopupInform 2999, Event22RewardLayer 10...); inside RoomLayer the layout
## (HUD + game frame) is z 0 and its children sort by localZOrder: fish hint / level up 0, popupUnlockGuns 1, toast 101,
## chat 102, fox / summon effects 103, others' boards 198, my board 199, item / token flies 200, interact popup 200,
## unlock gun 201, result 2999. Godot draws by (z_index summed down the tree, tree order) over the whole canvas:
## drawnOver(a, b) below computes it, and every pair is checked against the JS order.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_overlay_order.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


## the z the canvas sorts a CanvasItem by: its z_index plus its parents' while relative (clamped like the renderer)
static func effectiveZ(ci: CanvasItem) -> int:
	var z := 0
	var chain: Array[CanvasItem] = []
	var n: Node = ci
	while n is CanvasItem:
		chain.push_front(n)
		if not (n as CanvasItem).z_as_relative:
			break
		n = n.get_parent()
	for c in chain:
		z = clampi((z + c.z_index) if c.z_as_relative else c.z_index, RenderingServer.CANVAS_ITEM_Z_MIN,
			RenderingServer.CANVAS_ITEM_Z_MAX)
	return z


## true when a is drawn over b: a higher z, or the same z and later in the tree (pre-order: a child after its parent)
static func drawnOver(a: CanvasItem, b: CanvasItem) -> bool:
	var za := effectiveZ(a)
	var zb := effectiveZ(b)
	if za != zb:
		return za > zb
	return a.is_greater_than(b)


## the highest z drawn in a subtree
static func _maxZ(ci: Node, skip: Node = null) -> int:
	var m := effectiveZ(ci) if ci is CanvasItem else -100000
	for c in ci.get_children():
		if c != skip:
			m = maxi(m, _maxZ(c, skip))
	return m


func _over(top: String, a: Variant, bottom: String, b: Variant) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b):
		_check("%s over %s (missing %s)" % [top, bottom, top if not is_instance_valid(a) else bottom], false)
		return
	_check("%s over %s (z %d / %d)" % [top, bottom, effectiveZ(a), effectiveZ(b)], drawnOver(a, b))


func _shot(shots: String, file: String) -> void:
	if shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join(file))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var room := RoomScene.new()
	# the room is the running scene, like the game (popups go to PopupManager.getParentForPopup = current_scene)
	get_tree().root.add_child.call_deferred(room)  # (the root is busy while the runner starts)
	await get_tree().process_frame
	get_tree().current_scene = room
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.BOTTOM_RIGHT, "gold": 90000, "gunPower": 1, "level": 30, "userName": "Other"}]
	room.onZoneInfo(z)
	await get_tree().create_timer(0.3).timeout
	var me: GuiUserInRoom = room.myGun
	var other: GuiUserInRoom = null
	for p in room.listPlayers:
		if p != me and p.userInfo != null:
			other = p
	_check("two seats", me != null and other != null)
	var hudButton: CanvasItem = room.btnQuit
	var mySeat: CanvasItem = me

	# 1. another player's jackpot board, then my big fish board, then another player's big fish board
	var jackpotBoard := ShareBoardUtils.showShareBoard(room, other, RoomConstants.FishType.JACKPOT, 2000000)
	var myBoard := ShareBoardUtils.showShareBoard(room, me, RoomConstants.FishType.DRAGON, 5000000)
	var otherBoard := ShareBoardUtils.showShareBoard(room, other, RoomConstants.FishType.DRAGON, 3000000)
	# 2. level up, the fish hint, the toast, a skill effect, the chat board
	var rm := RoomModule.getInstance()
	rm.showGuiLevelUp(13)
	var levelUp: CanvasItem = rm.guiLevelUp
	room.showHint(null, "hint", 5.0)
	var hint: CanvasItem = room._hint
	room.toastNotifyMess("toast", null, 30.0)
	var toast: CanvasItem = room.find_children("label", "Label", false, false).back() if room.find_children("label", "Label", false, false).size() else null
	var fx := Sprite2D.new()
	fx.name = "testSkillFx"
	fx.texture = ResMgr.getFrame("xu1.png")
	room.addSkillEffect(fx)
	# 3. item / token flies
	room.collectItem({"id": ItemConstants.ITEM_ID.SPEED_UP, "amount": 2})
	room.collectEventToken("xu1.png", 3, Vector2(320, 568))
	await get_tree().process_frame
	var flies := room.find_children("collect_item", "Sprite2D", true, false)
	var fly: CanvasItem = flies.back() if flies.size() else null
	# 4. the unlock gun popup (level up -> the next locked gun)
	var keepGuns := rm.gunByLevel
	rm.gunByLevel = {500: 13, 1000: 40}
	rm.nextGunPowerUnlock = 500
	rm.checkUnlockGun(13)
	var unlockGun: CanvasItem = rm.guiUnlockGun
	rm.gunByLevel = keepGuns
	await get_tree().create_timer(0.5).timeout
	_check("all room overlays shown", jackpotBoard and myBoard and otherBoard and levelUp and hint and toast and fly and unlockGun)

	print("-- overlay z (effective, tree index under the room)")
	for pair in [["layout root", room.getRootNode()], ["fish layer", room._fishLayer], ["my seat", mySeat],
			["HUD button", hudButton], ["level up", levelUp], ["fish hint", hint], ["toast", toast], ["skill fx", fx],
			["jackpot board", jackpotBoard], ["my board", myBoard], ["other board", otherBoard], ["item fly", fly],
			["unlock gun", unlockGun]]:
		if pair[1]:
			print("   %-14s z %5d" % [pair[0], effectiveZ(pair[1])])

	# the band: the whole layout under RoomLayer's z 0 children, all of RoomLayer under the broadcast / popups
	var layoutMax := _maxZ(room.getRootNode(), room._skillEffectLayer)  # (the skill effects: RoomLayer 103)
	_check("layout insides under RoomLayer's children (max z %d < %d)" % [layoutMax, RoomScene.layerZ(0)],
		layoutMax < RoomScene.layerZ(0))
	var bandMax := -100000
	for c in room.get_children():
		if c is CanvasItem and c.name != "broadcastLayer":
			bandMax = maxi(bandMax, _maxZ(c))
	_check("RoomLayer under the broadcast (max z %d < %d)" % [bandMax, RoomScene.Z_BROADCAST], bandMax < RoomScene.Z_BROADCAST)
	_check("level up: same frame as before (imageBgr = the room)",
		room.imageBgr.get_global_rect().is_equal_approx(room.get_global_rect()))
	# the JS order inside RoomLayer
	_over("my board", myBoard, "jackpot board", jackpotBoard)
	_over("my board", myBoard, "other's later board", otherBoard)
	_over("other's later board", otherBoard, "jackpot board", jackpotBoard)
	_over("jackpot board", jackpotBoard, "level up", levelUp)
	_over("jackpot board", jackpotBoard, "fish hint", hint)
	_over("jackpot board", jackpotBoard, "toast", toast)
	_over("jackpot board", jackpotBoard, "skill fx", fx)
	_over("skill fx", fx, "toast", toast)
	_over("toast", toast, "level up", levelUp)
	_over("toast", toast, "fish hint", hint)
	_over("level up", levelUp, "HUD button", hudButton)
	_over("fish hint", hint, "HUD button", hudButton)
	_over("HUD button", hudButton, "my seat", mySeat)
	_over("item fly", fly, "my board", myBoard)
	_over("unlock gun", unlockGun, "item fly", fly)
	_over("unlock gun", unlockGun, "my board", myBoard)
	await _shot(shots, "overlay_boards.png")

	# 5. the chat board (102) and the interact popup (200)
	rm.showGuiChat()
	var chat: CanvasItem = rm.guiChat
	_over("chat", chat, "toast", toast)
	_over("jackpot board", jackpotBoard, "chat", chat)
	rm.hideGuiChat()
	rm.showGuiUseItem(other.userInfo if other.userInfo is Dictionary else {"userId": 2})
	var interact: CanvasItem = rm.guiUseItem
	await get_tree().create_timer(0.3).timeout
	_over("interact popup", interact, "my board", myBoard)
	_over("unlock gun", unlockGun, "interact popup", interact)
	await _shot(shots, "overlay_interact.png")
	rm.hideGuiUseItem()

	# 6. the result, the broadcast, an event reward popup, an inform popup: the scene's layers over RoomLayer
	var result: CanvasItem = room.showGuiResultEndGame(100000, 500, 0, 0, 0)
	var broadcast: CanvasItem = room.get_node_or_null("broadcastLayer")
	var reward: CanvasItem = Event22RewardLayer.showLayer([{"id": ItemConstants.ITEM_ID.GEM, "amount": 3}])
	var popup: CanvasItem = PopupManager.inform("popup over the room")
	await get_tree().create_timer(0.4).timeout
	_over("result", result, "unlock gun", unlockGun)
	_over("result", result, "my board", myBoard)
	_over("result", result, "fish hint", hint)
	_over("broadcast", broadcast, "result", result)
	_over("broadcast", broadcast, "my board", myBoard)
	_over("broadcast", broadcast, "toast", toast)
	_over("event reward popup", reward, "broadcast", broadcast)
	_over("event reward popup", reward, "result", result)
	_over("inform popup", popup, "broadcast", broadcast)
	_over("inform popup", popup, "result", result)
	_over("inform popup", popup, "my board", myBoard)
	_over("inform popup", popup, "unlock gun", unlockGun)
	_over("inform popup", popup, "fish hint", hint)
	_over("inform popup", popup, "toast", toast)
	_over("inform popup", popup, "skill fx", fx)
	await _shot(shots, "overlay_popups.png")
	if result and is_instance_valid(result):
		result.queue_free()
	if reward and is_instance_valid(reward):
		reward.queue_free()
	if popup and is_instance_valid(popup):
		popup.queue_free()
	await get_tree().create_timer(0.2).timeout
	await _shot(shots, "overlay_after_popups.png")
	get_tree().current_scene = null
	room.queue_free()
	await get_tree().process_frame
	return _fail

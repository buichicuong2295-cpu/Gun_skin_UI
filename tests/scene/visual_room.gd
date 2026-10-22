## Visual review flow of the fishing room (offline, the setups of test_room_begin / test_share_boards /
## test_jackpot_target / test_megalot / test_buff_items / test_room_interact / test_room_chat / test_unlock_gun /
## test_popup_rule): a screenshot + tests/tools/visual_lint.gd at each step.
## Run (needs a window): RUNNER_WINDOW=450x800 godot --path . res://tests/runner.tscn -- res://tests/scene/visual_room.gd <out_dir>
## Writes <out_dir>/room_<w>x<h>/<step>.png and <step>.jsonl (the lint records). Headless runs return OK at once.
extends Node

const VisualLint := preload("res://tests/tools/visual_lint.gd")
const ID := ItemConstants.ITEM_ID
const B := RoomConstants.BuffId
const FT := RoomConstants.FishType

var _dir := ""
var _lint = null
var _room: RoomScene
var _summary := {}


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _step(step: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(step + ".png"))
	var out := _dir.path_join(step + ".jsonl")
	if FileAccess.file_exists(out):
		DirAccess.remove_absolute(out)
	var recs: Array = _lint.run(step, out)
	if recs.is_empty():
		FileAccess.open(out, FileAccess.WRITE).close()
	# env VISUAL_AT="x,y;x,y" (screenshot pixels): what draws there -> <step>.at.txt
	var at := OS.get_environment("VISUAL_AT")
	if at != "":
		var f := FileAccess.open(_dir.path_join(step + ".at.txt"), FileAccess.WRITE)
		var k := 640.0 / get_window().size.x
		for p in at.split(";", false):
			var xy := p.split(",")
			var pt := Vector2(float(xy[0]), float(xy[1])) * k
			f.store_line("== %s (canvas %s)" % [p, pt])
			for row in _lint.describeAt(pt):
				f.store_line(str(row))
		f.close()
	var bugs := recs.filter(func(r): return r["verdict"] == "bug").size()
	_summary[step] = [bugs, recs.size() - bugs]
	print("STEP %-22s bug %d check %d" % [step, bugs, recs.size() - bugs])


func _fishData(hordeId: int, fishId: int, orbitId: int, part: float = 0.5) -> Dictionary:
	var n := OrbitConfig.getOrbitById(orbitId).size()
	var t0: float = _room.fishManager.currentTime if _room else 0.0  # the wave clock
	return {"hordeId": hordeId, "fishId": fishId, "orbitId": orbitId, "appearSecond": t0 - n / 60.0 * part,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}


func _orbits() -> Array:
	var out := []
	for id in OrbitConfig.orbitList:
		var pts: PackedVector2Array = OrbitConfig.orbitList[id]
		if pts.size() > 300:
			var m := pts[pts.size() / 2]
			if m.x > 150 and m.x < 490 and m.y > 300 and m.y < 800:
				out.append(id)
	return out


func _fire(userId: int, hordeId: int, reward: float, gold: float) -> void:
	_room.onResponseFire({"userId": userId, "hordeId": hordeId, "amountDead": 1, "reward": reward, "goldBonus": 0,
		"gold": gold, "exp": 20, "prize": 0, "hitRate": 0, "jackpotReward": 0, "lionHordeId": 0})


func _freeAll(pred: Callable) -> void:
	for n in _room.find_children("*", "", true, false):
		if is_instance_valid(n) and pred.call(n):
			n.queue_free()
	await get_tree().process_frame


func run() -> int:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() < 2:
		return 0
	var ws := get_window().size
	_dir = args[1].path_join("room_%dx%d" % [ws.x, ws.y])
	DirAccess.make_dir_recursive_absolute(_dir)
	_lint = VisualLint.new()

	# ---- the data a session has before the room (test_room_items / test_buff_items / test_room_interact)
	var lobby := LobbyModule.getInstance()
	lobby.myUserInfo = {"userId": 1, "gold": 5000000, "avatar": "", "level": 12, "userName": "Ngư dân 1"}
	lobby.cmdReceiveInventory({"simpleItems": [{"itemId": ID.FREEZE, "quantity": 3}, {"itemId": ID.X2EXP, "quantity": 2},
		{"itemId": ID.SPEED_UP, "quantity": 5}, {"itemId": ID.ANTI_BOMB, "quantity": 1}, {"itemId": ID.BOMB, "quantity": 4}]})
	lobby.onItemInfoResponseNew({"inventories": [
		{"itemId": ID.FREEZE, "skill": {"time": 6, "cooldown": 3}}, {"itemId": ID.X2EXP, "skill": {"time": 30, "cooldown": 2}},
		{"itemId": ID.SPEED_UP, "skill": {"time": 27, "cooldown": 2}}, {"itemId": ID.ANTI_BOMB, "skill": {"time": 20, "cooldown": 2}}]})
	var im := ItemsManager.getInstance()
	for id in [ID.BUFF_EXP, ID.BUFF_ITEM_COST, ID.BUFF_MERMAID, ID.BUFF_PEGASUS]:
		im._inventoryItems[id] = ItemData.create(id, 5, -1)
	lobby._listGameItems = [{"itemId": ID.ROSE, "goldReceivedByChannel": 100}, {"itemId": ID.BRICK, "goldReceivedByChannel": 50},
		{"itemId": ID.CASH, "goldReceivedByChannel": 300}, {"itemId": ID.SHIT, "goldReceivedByChannel": 20}]
	var rm := RoomModule.getInstance()
	rm.updateGunByLevel({1: 1, 10: 5, 13: 9, 20: 13, 50: 13, 100: 20, 200: 30})

	# ---- the room as the game mounts it (ScreenMgr: the current scene, popups go to it)
	_room = RoomScene.createForScreen(ScreenMgr.SCREEN_ID.ROOM_NORMAL)
	get_tree().root.add_child.call_deferred(_room)
	await get_tree().process_frame
	get_tree().current_scene = _room
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 5000000, "gunPower": 1, "level": 12, "userName": "Ngư dân 1"},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 900000, "gunPower": 1, "level": 3, "userName": "bob"},
		{"userId": 3, "seat": RoomUtil.CHAIR.TOP_LEFT, "gold": 120000, "gunPower": 1, "level": 30, "userName": "carol"},
		{"userId": 4, "seat": RoomUtil.CHAIR.BOTTOM_RIGHT, "gold": 77000, "gunPower": 1, "level": 7, "userName": "dave"}]
	_room.onZoneInfo(z)
	await _wait(2.2)

	# ---- 01 seats: buffs + items on my seat and the others
	var me := _room.myGun
	var bob := _room.getUserById(2)
	var dave := _room.getUserById(4)
	EffectEatPhoenix.create(_room, me, Vector2(320, 700), me.havePhoenixBuff())
	me.activeSkill(B.PHOENIX, 0)
	_room.activePhoenixSkill(1, 30, 30)
	EffectEatAura.fox(_room, bob)
	bob.activeSkill(B.FOX, 0)
	_room.activeBossSkill(B.FOX, 2, 30)
	dave.activeSkill(B.PIRANHA, 0)
	_room.activeBossSkill(B.PIRANHA, 4, 30)
	var eq := RoomPackets.IngameEquipmentsResponse.new()
	eq.UserEquip = [{"userID": 1, "listItem": [20916, 20602, 10071, 10072, 20004]}, {"userID": 2, "listItem": [ID.VIP_GOLD_HUD]}]
	rm.onIngameEquiments(eq)
	_room.activeItem(1, ID.X2EXP)
	_room.activeItem(4, ID.ANTI_BOMB)
	await _wait(4.5)
	await _step("01_seats_buffs")

	# ---- 02 normal fish + a normal catch (reward label, coins to the cannon)
	var orbits := _orbits()
	var fishTypes := [FT.FISH_NEMO, FT.FISH_CAXANH, FT.FISH_CACHIM, FT.FISH_RUA, FT.GOLDFISH, FT.FISH_CADUOI, FT.KOI_FISH]
	for i in fishTypes.size():
		_room.addFishToWave(_fishData(100 + i, fishTypes[i], orbits[i % orbits.size()], 0.35 + 0.05 * i))
	await _wait(1.0)
	await _step("02_normal_fish")
	_fire(1, 103, 4500, 5004500)
	await _wait(0.35)
	await _step("02b_normal_catch")

	# ---- 03 a big fish catch with its share board
	_room.addFishToWave(_fishData(200, FT.FISH_TIENCAVANG, orbits[0], 0.5))
	await _wait(0.6)
	_fire(1, 200, 3000000, 8004500)
	await _wait(0.8)
	await _step("03_big_catch_board")
	await _wait(3.0)

	# ---- 04 a jackpot during a board: bob's golden carp board, then I catch the crab jackpot
	var info := JackpotInfo.getInstance()
	info.setSkin(JackpotInfo.SKIN.CRAB)
	info.setId(888)
	info.setTime(30)
	info.setReward(1000000)
	info.setAppearTime(JackpotInfo.now() - 1)
	_room.updateShowJackpot()
	await _wait(2.5)
	await _step("04a_jackpot_alive")
	_room.addFishToWave(_fishData(300, FT.GOLDEN_CARP, orbits[0], 0.5))
	_room.addFishToWave(_fishData(301, FT.OCTOPUS_MERMAID, orbits[0], 0.45))
	await _wait(0.5)
	print("  boss fish: ", _room.fishManager.getFishByHordeId(300) != null, " ", _room.fishManager.getFishByHordeId(301) != null)
	_fire(2, 300, 2000000, 2900000)
	_fire(1, 301, 1500000, 7504500)
	await _wait(0.5)
	_room.onResponseFire({"userId": 1, "hordeId": 888, "amountDead": 1, "reward": 1000000, "goldBonus": 0,
		"gold": 9004500, "exp": 0, "prize": 0, "hitRate": 0, "jackpotReward": 0, "lionHordeId": 0})
	await _wait(0.9)
	await _step("04b_jackpot_over_board")
	await _wait(4.0)

	# ---- 05 level up (13: one gun unlocks -> the unlock gun popup comes too, as in the game)
	var lu := RoomPackets.CmdReceiveIngameLevelUp.new()
	lu.isIngame = true
	lu.userId = 1
	lu.newLevel = 13
	rm.cmdReceiveIngameLevelUp(lu)
	await _wait(0.8)
	await _step("05_level_up")
	await _wait(1.0)
	await _step("06_unlock_gun")
	await _wait(4.0)

	# ---- 07 item drops + token flies
	_room.collectGuildLeagueTokens(5, Vector2(320, 560))
	_room.collectCardCollectionBossFreeChestReward({"id": ID.GEM, "amount": 3})
	_room.collectItem({"id": ID.SPEED_UP, "amount": 2})
	await _wait(0.6)
	await _step("07_item_drops")
	await _wait(3.0)

	# ---- 08 the megalot jelly boss: its appear, then the gold board
	_room.addFishToWave(_fishData(7400, FT.MEGALOT, orbits[0], 0.5))
	rm.onMegalotCheckJellyResponse({"hasJelly": true})
	rm.onMegalotBossStartResponse({})
	await _wait(1.2)
	await _step("08a_megalot_appear")
	await _wait(3.0)
	rm.onMegalotBossInfoResponse({"info": {"totalGold": 5000000, "totalUser": 30, "remainTime": 27000, "totalTime": 60000,
		"users": [{"userID": 1, "gold": 100, "userName": "me"}, {"userID": 2, "gold": 50, "userName": "bob"}]}})
	await _wait(1.0)
	await _step("08b_megalot_board")

	# ---- 09 the interact popup over the room (tap bob's avatar)
	rm.onPlayerProfileResponse({"userId": 2, "permanentSkins": [30001, 30002], "rankingMedal": {10022: 3}, "streakLevel": 7})
	bob.onBtnAvatarTouched()
	await _wait(0.8)
	await _step("09_interact_popup")
	if rm.guiUseItem:
		rm.guiUseItem.hide_()
	await _wait(0.6)

	# ---- 10 chat: the board, then a bubble + emoticons at the seats
	_room.onTouchEndEvent(_room.btnChat)
	await _wait(0.8)
	await _step("10a_chat_board")
	if rm.guiChat:
		rm.guiChat._onEmoClicked(3)
	var c := RoomPackets.CmdReceiveIngameChat.new()
	c.userName = "bob"
	c.userId = 2
	c.content = "xin chao ca nha, ban nao ban ca vang chua?"
	rm.cmdReceiveIngameChat(c)
	var e := RoomPackets.CmdReceiveIngameChatEmo.new()
	e.userId = 1
	e.emo = "3"
	rm.cmdReceiveIngameChatEmo(e)
	e.userId = 4
	e.emo = "7"
	rm.cmdReceiveIngameChatEmo(e)
	await _wait(1.0)
	await _step("10b_chat_bubbles")
	await _wait(3.5)

	# ---- 11 the bankrupt flow: out of gold on a shot -> the offer (test_popup_rule's seeded shop + offers)
	var pr: Node = load("res://tests/scene/test_popup_rule.gd").new()
	pr._seedShop()
	OfferData.getInstance().clearOnLogin()
	OfferData.getInstance().setCurrType(OfferConstant.TYPE.FREEMODE)
	OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, pr._packet(OfferConstant.TYPE.FREEMODE))
	PopupRuleManager.clearOnLogin()
	pr._setServerIds([ProtoEnum.popup.PopupID.OFFER_INVERSE, ProtoEnum.popup.PopupID.OFFER_PREMIUM], 2)
	PopupRuleManager.startSession()
	DailyModule.getInstance().remainTimeSupport = 0
	me.userInfo["gold"] = 0
	me.totalBuffGold = 0  # the phoenix board's gold counts as mine too
	_room.totalBuffGold = 0
	me.setPegasusGold(0)
	me.updateGoldText(0)
	_room.onBankrupt()
	_room._checkGoldBeforeFire(true)
	print("  bankrupt: flow ", PopupRuleManager.isPopupFlowRunning(), " queue ", PopupRuleManager._funcsQueue.size(),
		" inverse ", OfferData.getInstance().getOffersByGroup(OfferConstant.GROUP.INVERSE).size(),
		" ids ", PopupRuleManager._popupIds, " support ", DailyModule.getInstance().canReceiveGoldSupport(),
		" gun ", _room.getGunIdEnoughCurrGold(1), " gold ", me.getCurrentTotalUserGold(), " power ", me.getPower())
	await _wait(1.0)
	print("  bankrupt: room children ", _room.get_children().map(func(x): return str(x.name)).slice(-6))
	await _step("11_bankrupt_offer")
	pr.free()
	await _freeAll(func(x): return x is PopupBehavior or x.name.begins_with(OfferManager.POPUP_OFFER) or x.name == "popup_out_of_gold")
	PopupRuleManager.clearSession()
	me.userInfo["gold"] = 5000000
	me.updateGoldText(5000000)
	await _wait(0.5)

	# ---- 12 the result of the session (leave)
	FreemodeData.getInstance().catchFish(FT.FISH_TIENCAVANG, 1)
	FreemodeData.getInstance().catchFish(FT.JACKPOT, 1)
	FreemodeData.getInstance().collectItem(ID.GEM, 3)
	_room.showGuiResultEndGame(1234567, 300, 50, 10, 0)
	await _wait(1.5)
	await _step("12_result_end_game")

	print("SUMMARY ", JSON.stringify(_summary))
	_lint.dispose()
	_room.queue_free()
	await get_tree().process_frame
	return 0

## Touch feedback offline: the touch bubble grows and fades back into its pool; out of gold in super mode,
## auto aim cancels the mode once, a touch every time; a blocked bomb plays EffectAntiBombLayer.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_touch.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var lobby := LobbyModule.getInstance()
	lobby.myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var F := UnlockFeatureData.FEATURE_ID
	UnlockFeatureData.getInstance().setListLevelFeature([{"featureId": F.SHOP, "level": 13}, {"featureId": F.WHEEL, "level": 20}])
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 9000, "gunPower": 1, "level": 3}]
	room.onZoneInfo(z)
	await get_tree().create_timer(0.5).timeout
	var c := room._createTouchBubble(Vector2(640, 360), 0.4, 0.65)
	_check("touch bubble", c != null and c.get_parent() == room.imageInGame)
	await get_tree().create_timer(0.3).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("touch_bubble.png"))
	await get_tree().create_timer(0.4).timeout
	_check("bubble back in the pool", c.get_parent() == null and room._touchCirclePool.size() == 1)
	var c2 := room._createTouchBubble(Vector2(100, 100), 0.4, 0.65)
	_check("pooled bubble reused", c2 == c)
	# out of gold in super mode: auto aim sends the cancel once, a touch every time
	var me := room.myGun
	me.userInfo["gold"] = 0
	me._superModeId = 1
	room.autoFireAndNotEnoughGold = 0
	room._checkGoldBeforeFire(false)
	room._checkGoldBeforeFire(false)
	_check("auto aim cancels super mode once", room.autoFireAndNotEnoughGold == 1)
	room._checkGoldBeforeFire(true)
	_check("touch still refused", not room._checkGoldBeforeFire(true))
	# the x1 drop is one INGAME_CHANGE_GUN (gun x mode), the HUD gun waits for the server when the mode changes
	var fake := _FakeClient.new()
	var oldNet := [Net._client, Net._isConnected, Net._loginSuccess]
	Net._client = fake
	Net._isConnected = true
	Net._loginSuccess = true
	var gunBefore := me.gunId
	room._checkGoldBeforeFire(true)
	_check("out of gold in super mode: one INGAME_CHANGE_GUN, HUD gun kept", fake.count(ProtoCmd.INGAME_CHANGE_GUN) == 1
		and me.gunId == gunBefore)
	me._superModeId = 0
	_check("same gun + mode: nothing sent", not RoomModule.getInstance().doChangeGun(me.gunId)
		and fake.count(ProtoCmd.INGAME_CHANGE_GUN) == 1)
	Net._client = oldNet[0]
	Net._isConnected = oldNet[1]
	Net._loginSuccess = oldNet[2]
	# bob's bomb was blocked by anti-bomb shields
	room.onReceiveBombExploreBlocked(2)
	var fx := room.imageBgr.get_node_or_null("effectLayer") as EffectAntiBombLayer
	_check("anti bomb layer", fx != null and fx._layoutBomb.scale == Vector2(-1, -1))
	await get_tree().create_timer(0.9).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("anti_bomb_layer.png"))
	await get_tree().create_timer(2.0).timeout
	_check("anti bomb layer gone", not is_instance_valid(fx))
	# the next feature icon beside my seat; the level up to 13 opens it, then it shows the next one (Lv. 20)
	await get_tree().create_timer(2.0).timeout
	var icon := room.getIconUnlockFeature()
	_check("next feature icon", icon != null and icon._txtInfo.text == "Lv. 13" and icon._imgFeature.texture != null)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("unlock_feature_icon.png"))
	lobby.myUserInfo["level"] = 13
	RoomModule.getInstance().checkUnlockFeature()
	_check("feature unlocking", icon != null and icon.isUnlocking())
	await get_tree().create_timer(2.0).timeout
	_check("next feature after the unlock", room.getIconUnlockFeature() == icon and icon._txtInfo.text == "Lv. 20")
	lobby.myUserInfo["level"] = 12
	# an owned skin with BONUS_ATTACKS_SPEED 25 shoots 1 / 1.25 as often
	var im := ItemsManager.getInstance()
	var skinCfg := im.getItemConfig(ItemConstants.ITEM_ID.VIP_GOLD_HUD)
	if skinCfg:
		skinCfg.addAttribute(ItemConstants.ATTRIBUTE_TYPE.BONUS_ATTACKS_SPEED, 25)
		im._inventoryItems[ItemConstants.ITEM_ID.VIP_GOLD_HUD] = ItemData.create(ItemConstants.ITEM_ID.VIP_GOLD_HUD, 1, 100)
		room.updateAttackSpeed()
	_check("item attack speed", skinCfg != null and is_equal_approx(room.attackSpeed, RoomUtil.BASE_ATTACK_SPEED / 1.25))
	if skinCfg:
		skinCfg.clearAttributes()
		im._inventoryItems.erase(ItemConstants.ITEM_ID.VIP_GOLD_HUD)
		room.updateAttackSpeed()
	# electric eel: the hit fish + the fish around get lines and the electrocuted flash
	var T := RoomConstants.FishType
	var orbitId := _orbitAcrossTable()
	for i in 4:
		room.addFishToWave(_fishData(3300 + i, T.FISH_NEMO, orbitId, 0.45 + 0.02 * i))
	await get_tree().create_timer(0.3).timeout
	var hit: Fish = room.fishManager.getFishByHordeId(3300)
	var ids := room.getEffectedFishes(3300, hit.getPos(), SkillInfo.createElectric(3, 0.25, 1)) if hit else []
	_check("eel spreads to the fish around", ids.size() >= 3 and ids[0] == 3300)
	var lines := room._effectLayer.get_children().filter(func(c): return c.name.begins_with("line"))
	_check("electric lines", lines.size() == ids.size() - 1)
	var near: Fish = room.fishManager.getFishByHordeId(ids[1]) if ids.size() > 1 else null
	_check("fish electrocuted", near != null and near.effectElectrocuted != null and near.effectElectrocuted.visible)
	if shots != "":
		await get_tree().create_timer(0.1).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("eel_lines.png"))
	await get_tree().create_timer(0.8).timeout
	_check("lines gone", room._effectLayer.get_children().filter(func(c): return c.name.begins_with("line")).is_empty())
	# small frame fish have a dark shadow, pushed away from the light at the board origin
	room.addFishToWave(_fishData(3401, T.FISH_NEMO, orbitId, 0.5))
	await get_tree().create_timer(0.2).timeout
	var nemo: Fish = room.fishManager.getFishByHordeId(3401)
	if nemo and nemo.spineSkin:  # play it as a frame fish (another market): the shadow comes with the frame sprite
		nemo.spineSkin.queue_free()
		nemo.spineSkin = null
		nemo.spriteFish.visible = true
		nemo._initShadow()
		await get_tree().create_timer(0.2).timeout
	var sh := nemo.spriteShadow if nemo else null
	var away: Vector2 = Vector2.ZERO
	if sh:
		var g := sh.global_position - nemo.global_position
		var dirScreen: Vector2 = nemo.global_position - room.imageInGame.get_global_transform() * room.toView(Vector2.ZERO)
		away = Vector2(g.dot(dirScreen), 0)
	# (the vn small fish are spine skins: like the JS, no shadow then; a frame fish would get one)
	_check("fish shadow only without a spine skin", nemo != null and ((nemo.spineSkin != null and sh == null) 		or (nemo.spineSkin == null and sh != null and sh.texture == nemo.spriteFish.texture and away.x > 0)))
	# the gold toad hit (not dead): a coin jumps out and my gold goes up; a big catch: the fire burst under the fish
	room.addFishToWave(_fishData(3400, T.FISH_COC, orbitId, 0.5))
	await get_tree().create_timer(0.2).timeout
	var toad: Fish = room.fishManager.getFishByHordeId(3400)
	var g0: float = room.myGun.userInfo["gold"]
	room.onResponseFire({"userId": 1, "hordeId": 3400, "amountDead": 0, "reward": 500, "goldBonus": 0, "gold": g0 + 500,
		"exp": 0, "prize": 0, "hitRate": 0, "jackpotReward": 0})
	_check("gold toad coin", toad != null and room.imageBgr.get_children().any(func(c): return c is Sprite2D and c.name.begins_with("item")))
	_check("gold toad gold", room.myGun.userInfo["gold"] == g0 + 500)
	_check("no shadow on the toad", toad.spriteShadow == null)
	_check("toad aura, toad at 1.4", toad.spriteAura != null and is_equal_approx(absf(toad.spriteFish.scale.y), 1.4))
	room.onResponseFire({"userId": 1, "hordeId": 3400, "amountDead": 1, "reward": 10000000, "goldBonus": 0, "gold": g0 + 10000500,
		"exp": 10, "prize": 0, "hitRate": 0, "jackpotReward": 0})
	_check("big reward fire burst", room.imageInGame.get_children().any(func(c): return c is CCParticleSystem and c.name == "particle"))
	if shots != "":
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("gold_toad.png"))
	# EVENT_SUN bullets: a ParticleSun trail, a star_net particle where they hit
	room.myGun.bulletVIPType = ItemConstants.ITEM_ID.EVENT_SUN
	var sb := room.genBullet(room.myGun, Vector2(320, 700), true)
	_check("sun trail", sb.trailList.size() == 1 and sb.trailList[0] is CPUParticles2D)
	await get_tree().create_timer(0.3).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("sun_trail.png"))
	room.spawnNet(sb, null)
	_check("star net", room._effectLayer.get_node_or_null("starNet") is CCParticleSystem)
	# a frame-by-frame VIP trail on a speed-up (x2) bullet: the clone 0.4 bullet behind, the trail at its clone anchor
	room.myGun.bulletVIPType = ItemConstants.ITEM_ID.HEART_TRAIL
	var hb := room.genBullet(room.myGun, Vector2(320, 700), true)
	var trailSprite: Sprite2D = hb.trailList[0].get_node("sprite") if not hb.trailList.is_empty() else null
	var off0: Vector2 = trailSprite.offset if trailSprite else Vector2.ZERO
	hb.xBullet()
	var clone := hb.get_node_or_null("bulletClone") as Sprite2D
	var w := hb.imageBullet.texture.get_size().x if hb.imageBullet and hb.imageBullet.texture else 0.0
	_check("clone 0.4 behind", clone != null and is_equal_approx(clone.position.x, -w * 0.4))
	_check("clone trail anchor", trailSprite != null and trailSprite.offset != off0)
	room.myGun.bulletVIPType = -1
	# a dragon caught waits for its BoardInfo: the board gets that horde id, my gold = the server total
	room.cacheShareBoardHordeId(1, RoomConstants.FishType.DRAGON, 7000, 4401)
	room.cacheShareBoardHordeId(1, RoomConstants.FishType.DRAGON, 8000, 4402)
	room.myGun.userInfo["gold"] = 1000
	var bi := RoomPackets.BoardInfoResponse.new()
	bi.userID = 1
	bi.fishID = RoomConstants.FishType.DRAGON
	bi.boardType = RoomModule.BOARD_TYPE.DRAGON_BIG
	bi.reward = 8000
	bi.totalGold = 9000
	RoomModule.getInstance().onBoardInfoResponse(bi)
	_check("dragon board horde id", room._shareBoardHordeIdCache.size() == 1 and room._shareBoardHordeIdCache[0]["hordeId"] == 4401)
	_check("server total after the board", room.myGun.userInfo["gold"] == 9000)
	# a friend's call accepted while my gold buff runs: wait (no leave yet)
	var rmod := RoomModule.getInstance()
	_check("room module subscribed to calls", InviteFriendToBoardModule.getInstance().getSubscribersOnAnswerAccept().has(rmod))
	room.myGun.haveBuffGold = true
	rmod.onInvitationToFreemodeAnswerAccept(InviteFriendToBoardModule.JoinRoomInfo.new())
	_check("called room waits for the buff", rmod._freeModeRoomInfoBeingCall != null and room.myGun.haveBuffToWaitWhenBeingCallToAnotherRoom())
	rmod._freeModeRoomInfoBeingCall = null
	room.myGun.haveBuffGold = false
	# an item in use blocks the super mode: the confirm popup, OK turns the items off, the gun / mode change follows
	# the reply; a newer request while the popup is open replaces the older one
	if get_tree().current_scene == null:
		get_tree().current_scene = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
	UserData.setBoolFromKey(RoomModule._dontAskKey(), false)
	var older := {"gunId": room.myGun.gunId, "modeId": 2, "toast": ""}
	var newer := {"gunId": room.myGun.gunId, "modeId": 1, "toast": ""}
	rmod.showSuperModeChangeConfirmPopup(func(): rmod._pendingGunTransition = older)
	await get_tree().create_timer(0.5).timeout
	var smp := SuperModeConfirmPopup.getCurrent()
	_check("super mode confirm popup", smp != null and smp.is_inside_tree())
	rmod.showSuperModeChangeConfirmPopup(func(): rmod._pendingGunTransition = newer)
	_check("one popup for both requests", SuperModeConfirmPopup.getCurrent() == smp)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("super_mode_confirm.png"))
	if smp:
		smp.onTouchEndEvent(smp.ui("btnOk"))
	_check("the newest change waits for the items off", rmod._pendingGunTransition == newer)
	rmod.onGameMessage(PacketId.INGAME_INACTIVE_ALL_ITEM, PackedByteArray())
	_check("change sent after the reply", rmod._pendingGunTransition == null)
	await get_tree().create_timer(0.5).timeout
	# the seat's info button: the super mode tutorial, closed by a tap once "tap to close" shows
	room.myGun.onTouchEndEvent(room.myGun.ui("btnInfo"))
	await get_tree().create_timer(0.3).timeout
	var tut := get_tree().current_scene.get_node_or_null("GuiSuperModeTutorial") as GuiSuperModeTutorial
	_check("super mode tutorial", tut != null and tut.isShowing())
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("super_mode_tut.png"))
	await get_tree().create_timer(1.6).timeout
	if tut:
		tut.touchEnd()
	await get_tree().process_frame
	_check("tutorial closed by a tap", not is_instance_valid(tut))
	# a megalot winner from another room: their board, flying off the top
	var ob := ShareBoardUtils.showShareBoardOther(room, 999, "Ngư dân xa", RoomConstants.FishType.MEGALOT, 5000000)
	_check("other room winner board", ob != null and ob.get_parent() == room)
	await get_tree().create_timer(0.6).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("board_other_room.png"))
	# the catch bubble follows the catcher's VIP bullet (FishBubbleFiles): sun = additive bubble_sun_*
	room.addFishToWave(_fishData(3402, T.FISH_NEMO, orbitId, 0.4))
	await get_tree().create_timer(0.2).timeout
	var bf: Fish = room.fishManager.getFishByHordeId(3402)
	var vip0 := room.myGun.bulletVIPType
	room.myGun.bulletVIPType = 20003
	if bf:
		room.fishManager.removeFish(bf)
		bf.performEffectCatch(room.myGun.pointFrom, 10, room.toView, bf.queue_free, 1.0, room.myGun)
	_check("VIP catch bubble", bf != null and bf.spriteBubble != null and bf.spriteBubble.texture != null 		and bf.spriteBubble.material is CanvasItemMaterial and bf.spriteBubble.texture.resource_path.contains("bubble_sun"))
	room.myGun.bulletVIPType = vip0
	room.queue_free()
	return _fail


func _orbitAcrossTable() -> int:
	for id in OrbitConfig.orbitList:
		var pts: PackedVector2Array = OrbitConfig.orbitList[id]
		if pts.size() > 300:
			var m := pts[pts.size() / 2]
			if m.x > 150 and m.x < 490 and m.y > 300 and m.y < 800:
				return id
	return 107


func _fishData(hordeId: int, fishId: int, orbitId: int, along: float) -> Dictionary:
	var n := OrbitConfig.getOrbitById(orbitId).size()
	# `along` of the path from now (the room clock runs on: a fish past its path end is removed, as in the JS)
	var now: float = RoomScene.instance.fishManager.currentTime if RoomScene.instance else 0.0
	return {"hordeId": hordeId, "fishId": fishId, "orbitId": orbitId, "appearSecond": now - n / 60.0 * along,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}


## the connection: keeps the packets sent (never on the wire)
class _FakeClient extends GsnClient:
	var sent: Array = []

	func send(packet: OutPacket) -> void:
		sent.append(packet)

	func poll() -> void:
		pass

	func count(cmdId: int) -> int:
		return sent.filter(func(p): return p.getCmdId() == cmdId).size()

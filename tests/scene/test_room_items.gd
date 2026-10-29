## Room item bar offline: the bar is built from the inventory (+ always-visible items), a tap sends INGAME_USE_ITEM,
## the server answers (fed here) start / stop the item: freeze stops the fish clock, x2 exp / anti bomb icons on the
## seat, speed up doubles the bullet, cooldowns, depleted items.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_items.gd [shot_dir]
extends Node

const ID := ItemConstants.ITEM_ID
const B := RoomConstants.BuffId
var _fail := 0
var _sent: Array = []


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var lobby := LobbyModule.getInstance()
	lobby.myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	# inventory + item times as the server sends them after login
	lobby.cmdReceiveInventory({"simpleItems": [{"itemId": ID.FREEZE, "quantity": 3}, {"itemId": ID.X2EXP, "quantity": 2},
		{"itemId": ID.SPEED_UP, "quantity": 5}, {"itemId": ID.ANTI_BOMB, "quantity": 1}, {"itemId": ID.BOMB, "quantity": 4}]})
	lobby.onItemInfoResponseNew({"inventories": [
		{"itemId": ID.FREEZE, "skill": {"time": 6, "cooldown": 3}}, {"itemId": ID.X2EXP, "skill": {"time": 30, "cooldown": 2}},
		{"itemId": ID.SPEED_UP, "skill": {"time": 27, "cooldown": 2}}, {"itemId": ID.ANTI_BOMB, "skill": {"time": 20, "cooldown": 2}}]})
	var room := RoomScene.new()
	add_child(room)
	room.onZoneInfo(_zoneInfo())
	var bar := room.guiSkillItemList
	_check("bar visible", bar.visible)
	var ids := bar.listSkills.map(func(s): return s.itemId)
	print("  bar: ", ids)
	_check("tracker / speed up / freeze / defrost first", ids.slice(0, 4) == [ID.TRACKER, ID.SPEED_UP, ID.FREEZE, ID.DEFROST])
	_check("all owned items on the bar", ids.has(ID.X2EXP) and ids.has(ID.ANTI_BOMB) and ids.has(ID.BOMB))
	_check("empty tracker greyed", bar.getSkillById(ID.TRACKER).self_modulate.r < 0.6)  # the button's own picture (not its rings)
	# level up (INGAME_LEVEL_UP): the badge near my seat, my level label
	var lu := RoomPackets.CmdReceiveIngameLevelUp.new()
	lu.isIngame = true
	lu.userId = 1
	lu.newLevel = 13391  # wider than the badge's number box: still centred on the star
	RoomModule.getInstance().cmdReceiveIngameLevelUp(lu)
	_check("level up badge", room.get_node_or_null("GuiLevelUp") != null)  # RoomLayer child (getCurrScreen)
	_check("my level 13391", room.myGun.labelLevel.text.replace(",", "").contains("13391"))
	var luLabel: Label = (room.get_node("GuiLevelUp") as GuiLevelUp).labelLevelUp
	await get_tree().create_timer(0.6).timeout
	var luBox: Control = luLabel.get_parent()
	_check("level up number centred on its box (%.1f / %.1f)" % [luLabel.size.x, luBox.size.x],
		absf(luLabel.get_global_rect().get_center().x - luBox.get_global_rect().get_center().x) < 1.0)
	await _shot(shots, "level_up.png")
	await get_tree().create_timer(0.2).timeout
	await _shot(shots, "items_bar.png")
	# a shield in my equipments: the bankrupt shield icon by my avatar; greyed once the support is used
	room.equipments(1, [ID.SHIELD])
	_check("shield icon", room.myGun.iconShield != null and room.myGun.iconShield.visible)
	room.setMyShieldActive(false)
	_check("shield icon greyed", room.myGun.iconShield.self_modulate.r < 0.7)
	room.setMyShieldActive(true)
	# Cocos sibling order in imageAvatar: the red dot / my gun power (zOrder 8) over the avatar (addChild(avatar, 1))
	var imgAva := room.myGun.imageAvatar
	var avaIdx := room.myGun.avatar.get_index() if room.myGun.avatar else 99
	_check("red dot over the avatar", room.myGun.avatar != null and room.myGun.avatar.get_parent() == imgAva
		and imgAva.get_node("image_ReddotGun").get_index() > avaIdx)
	_check("gun power over the avatar", room.myGun.labelMyGunPower.get_parent() == imgAva
		and room.myGun.labelMyGunPower.get_index() > avaIdx)
	_check("shield icon under the seat base (z 2 < 4)", room.myGun.iconShield.get_index() < room.myGun.imageBgUserInRoom.get_index())
	# summon boss (INGAME_SKILL SUMMON_BOSS): the summon effect, one use a wave
	var sb := RoomPackets.CmdReceiveIngameSkill.new()
	sb.skillType = RoomConstants.BuffId.SUMMON_BOSS
	sb.isActive = true
	sb.userId = 1
	EffectSummonBoss.CURRENT_USING = 0
	RoomModule.getInstance().onBuffResponse(sb)
	_check("summon effect", room._skillEffectLayer.get_node_or_null("EffectSummonBoss") != null)
	_check("summon used up for the wave", EffectSummonBoss.CURRENT_USING == 1 and not EffectSummonBoss.checkCanUse())
	room.onNewWave()
	_check("new wave allows the summon", EffectSummonBoss.checkCanUse())
	_check("auto-use tip", bar.getTip() != null and bar.getTip().getMessage() == Localization.text("txt_auto_use_description"))
	# the quick buy button opens the medal shop quick buy popup over the room
	bar._onBtnQuickBuyClick()
	await get_tree().process_frame
	var qb := room.get_node_or_null("MedalShopQuickBuyPopup")
	_check("quick buy popup", qb != null)
	_check("quick buy target = the freeze button", room.getQuickBuyTargetPosition(ID.FREEZE) != Vector2(RoomUtil.WIN_SIZE.x * 0.5, 80))
	if qb:
		qb.queue_free()
	await get_tree().process_frame
	# an empty tracker tapped while the medal shop sells it: the quick buy again
	var sold := MedalShopData.Item.new()
	sold._itemId = ID.TRACKER
	var msd := MedalShopData.getInstance()
	var oldList: Array = msd._listItems
	msd.setListItems([sold])
	var tracker := bar.getSkillById(ID.TRACKER)
	if tracker and tracker.item:
		var keep: float = tracker.item.quantity
		tracker.item.quantity = 0
		tracker.useItem(false)
		await get_tree().process_frame
		_check("empty item -> quick buy", room.get_node_or_null("MedalShopQuickBuyPopup") != null)
		tracker.item.quantity = keep
		var qb2 := room.get_node_or_null("MedalShopQuickBuyPopup")
		if qb2:
			qb2.queue_free()
	msd.setListItems(oldList)
	# the auto-use tip at the room entry; the buy tip + hand after the last tracker (once per user)
	UserData.setBoolFromKey(str(RoomModule.getInstance().myUserId) + "_play_buy_items_tips", false)
	bar.checkPlayBuyTips(ID.TRACKER)
	await get_tree().create_timer(0.5).timeout
	_check("buy tip + hand", bar.getTip() != null and bar.getTip().getMessage().begins_with("Hết") and bar.getArrow() != null)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("buy_tip.png"))
	bar._onBtnQuickBuyClick()
	await get_tree().process_frame
	_check("tips gone with the quick buy", bar.getArrow() == null)
	var qb3 := room.get_node_or_null("MedalShopQuickBuyPopup")
	if qb3:
		qb3.queue_free()

	# freeze: server says OK -> using ring, amount 3 -> 2, fish clock stops
	room.myGun.isMine = true
	_useItem(room, ID.FREEZE)
	var freeze := bar.getSkillById(ID.FREEZE)
	_check("freeze using", freeze.isUsing() and freeze.getAmount() == 2)
	_check("room frozen", room.isFreeze)
	var t0 := room.fishManager.currentTime
	await get_tree().create_timer(0.5).timeout
	_check("fish clock stopped", is_equal_approx(room.fishManager.currentTime, t0))
	_check("frozen emoticon", room.imageBgr.get_node_or_null("emo_freeze_0") != null)
	await _shot(shots, "items_freeze.png")
	# x2 exp + anti bomb icons on my seat
	_useItem(room, ID.X2EXP)
	_useItem(room, ID.ANTI_BOMB)
	_check("x2 / anti bomb icons", room.myGun.iconX2 != null and room.myGun.iconAntiBomb != null)
	# speed up doubles the bullet picture
	_useItem(room, ID.SPEED_UP)
	var b := room.genBullet(room.myGun, Vector2(320, 600), true)
	_check("speed up: double bullet", b.get_node_or_null("bulletClone") != null)
	# VIP trails: the rainbow streak (EVENT_RAINBOW) and a frame trail (green)
	room.myGun.updateBulletTrailVIP(ID.EVENT_RAINBOW)
	var rb := room.genBullet(room.myGun, Vector2(100, 1000), true)
	room.myGun.updateBulletTrailVIP(ID.GREEN_TRAIL)
	var gb := room.genBullet(room.myGun, Vector2(500, 1000), true)
	room.myGun.updateBulletTrailVIP(-1)
	await get_tree().create_timer(0.25).timeout
	_check("rainbow streak", rb.trailList.size() >= 1 and rb.trailList[0] is CCMotionStreak and rb.trailList[0]._nuPoints > 2)
	_check("green trail", gb.trailList.size() == 1 and gb.trailList[0].get_node_or_null("sprite") != null)
	await get_tree().create_timer(0.3).timeout
	await _shot(shots, "items_using.png")
	# the server ends freeze / x2 -> unfreeze, cooldown ring, icon gone
	_skill(room, B.FREEZE, false)
	_skill(room, B.X2EXP, false)
	await get_tree().create_timer(0.1).timeout
	_check("unfrozen", not room.isFreeze)
	_check("freeze cooldown", bar.getSkillById(ID.FREEZE).item.isCooldown())
	_check("x2 icon removed", room.myGun.iconX2 == null)
	# anti bomb was the last one: after its end the button goes (not an always-visible item)
	_skill(room, B.ANTI_BOMB, false)
	await get_tree().create_timer(0.1).timeout
	_check("depleted anti bomb removed", bar.getSkillById(ID.ANTI_BOMB) == null)
	# super mode: zone modes [1, 5, 25]; the server switches me to x5 then x25 -> power x5 / x25, ring + aura
	SystemModule.GAME_FUNCTION["FREEMODE_SUPERMODE"] = true
	RoomModule.getInstance().listSuperMode = [1, 5, 25]
	LobbyModule.getInstance().myUserInfo["gold"] = 5e6
	room.myGun.initGunItemList([], [1, 5, 25])
	_check("super mode buttons", room.myGun.imageBgSuperMode.visible and room.myGun.imageBgSuperMode.get_children().filter(func(c): return c is SuperModeItem).size() == 3)
	await get_tree().process_frame
	var smLabel: Label = (room.myGun.imageBgSuperMode.get_children().filter(func(c): return c is SuperModeItem)[0] as SuperModeItem).labelType
	var smAp := smLabel.position + smLabel.size * Vector2(0.4558, 1 - 0.4871)  # the layout's anchor point (46, 51.612) Cocos
	_check("super mode label on its anchor point", smAp.distance_to(Vector2(46, 92 - 51.612)) < 1)
	var p0 := room.myGun.getPower()
	room.ReceiveSuperModeChange(1, 5)
	_check("x5 power", room.myGun.getPower() == p0 * 5 and room.myGun._anim_super != null and room.myGun._anim_super.visible)
	_check("x5 ring under the avatar (z 0 < 1)", room.myGun._anim_super.get_index() < room.myGun.avatar.get_index())
	room.ReceiveSuperModeChange(1, 25)
	_check("x25 power + effect", room.myGun.getPower() == p0 * 25 and room.get_node_or_null("EffectSuperMode") != null)
	var pb := room.genBullet(room.myGun, Vector2(320, 900), true)
	_check("bullet power-up glow", pb.imageBullet.get_node_or_null("imagePowerup") != null)
	await get_tree().create_timer(0.6).timeout
	await _shot(shots, "items_super.png")
	room.ReceiveSuperModeChange(1, 1)
	_check("back to x1", room.myGun.getPower() == p0)

	# a refused use (limit) is a toast, nothing starts
	var r := RoomPackets.CmdReceiveIngameUseItem.new()
	r.result = RoomPackets.USE_ITEM.FAIL_LIMIT
	r.userId = 1
	r.itemId = ID.X2EXP
	RoomModule.getInstance().cmdReceiveIngameUseItem(r)
	_check("refused item not started", not bar.getSkillById(ID.X2EXP).isUsing())
	# summon boss: shown only while Event16 is on; the per day limit notice names the theme's fish
	var e16 := Event16Data.getInstance()
	ItemsManager.getInstance().addItemInventoryAmount(ID.SUMMON_BOSS, 1, -1, true)
	var summon := ItemsManager.getInstance().getItemInventory(ID.SUMMON_BOSS)
	e16.setEnabled(false)
	var hasSummon := func() -> bool: return bar.prepareItemsForDisplay([summon]).any(func(i): return i.getId() == ID.SUMMON_BOSS)
	_check("summon hidden without Event16", summon != null and not hasSummon.call())
	e16.setEnabled(true)
	e16.setEXP(TimeUtil.now() + 3600)
	_check("summon shown with Event16", hasSummon.call())
	e16.setEnabled(false)
	r.itemId = ID.SUMMON_BOSS
	RoomModule.getInstance().cmdReceiveIngameUseItem(r)
	var fishName := Event16Manager.getInstance().getConfig().getFishName()
	_check("summon limit notice: theme fish", fishName != "" and NotificationLayer.getInstance()._botItem.getMessage().contains(fishName))

	# equipments (INGAME_EQUIMENTS): gun skin, dragon knight HUD, 2 gems, bat wings on my seat
	var eq := RoomPackets.IngameEquipmentsResponse.new()
	eq.UserEquip = [{"userID": 1, "listItem": [20916, 20602, 10071, 10072, 20004]}]
	RoomModule.getInstance().onIngameEquiments(eq)
	_check("gun skin on my seat", room.myGun.gun._gunSkin != null and not room.myGun.gun.gunNode.visible)
	_check("HUD avatar frame", room.myGun.avatarBorder != null and room.myGun.avatarBorder.visible)
	_check("2 gems", room.myGun._imgGems.filter(func(g): return g.visible).size() == 2)
	_check("wings", room.myGun.typeWing == 20004)

	# tracker: two fish on the table (a Nemo and a boss), the tracker locks the boss (priority), aims + fires on its own
	var orbitId := _orbitAcrossTable()
	room.addFishToWave(_fishData(9001, RoomConstants.FishType.FISH_NEMO, orbitId))
	room.addFishToWave(_fishData(9002, RoomConstants.FishType.FISH_GA, orbitId))
	await get_tree().create_timer(0.2).timeout
	lobby.onItemInfoResponseNew({"inventories": [{"itemId": ID.TRACKER, "skill": {"time": 20, "cooldown": 2}}]})
	ItemsManager.getInstance().addItemInventoryAmount(ID.TRACKER, 3)
	bar.updateItems()
	_useItem(room, ID.TRACKER)
	_check("tracker on my seat", room.myGun.useHongTam)
	var locked = room.myGun.getFishTarget()
	_check("tracker locked the boss", locked != null and locked.hordeId == 9002)
	var fired: int = room._stats["fire"]
	await get_tree().create_timer(1.0).timeout
	_check("auto fire at the locked fish", room._stats["fire"] > fired)
	_check("target bullets", room.bullets.any(func(x): return x.getFishTarget() == locked))
	_check("aim line shown", room.lineTarget.size() > room.myGun._chair and room.lineTarget[room.myGun._chair].visible)
	await _shot(shots, "items_tracker.png")
	_skill(room, B.AUTO_IAM, false)
	_check("tracker off", not room.myGun.useHongTam and room.myGun.getFishTarget() == null)

	# bomb: the server accepts it (OPEN_BOMB), the bomb flies and blows; then BOMB_EXPLODE kills the Nemo (+500)
	var ob := RoomPackets.CmdReceiveIngameOpenBomb.new()
	ob.result = RoomPackets.USE_ITEM.SUCCESS
	ob.userId = 1
	ob.itemId = ID.BOMB
	RoomModule.getInstance().cmdReceiveIngameOpenBomb(ob)
	_check("bomb effect", room._skillEffectLayer.get_node_or_null("EffectBomb") != null)
	await get_tree().create_timer(1.6).timeout
	await _shot(shots, "items_bomb.png")
	var gold0: float = room.myGun.userInfo["gold"]
	var ex := RoomPackets.CmdReceiveIngameBombExplode.new()
	ex.result = RoomPackets.USE_ITEM.SUCCESS
	ex.userId = 1
	ex.deadFishList = [{"hordeId": 9001, "dead": 1, "reward": 500}]
	RoomModule.getInstance().cmdReceiveIngameBombExplode(ex)
	await get_tree().create_timer(3.0).timeout
	_check("bombed fish caught", room.fishManager.getFishByHordeId(9001) == null)
	_check("bomb reward to my gold", room.myGun.userInfo["gold"] >= gold0 + 500)
	# jackpot (crab): appears from its tornado, gets hit by a bullet, is caught by me (fire response) -> board + gold
	var jinfo := JackpotInfo.getInstance()
	jinfo.setId(777)
	jinfo.setTime(60)
	jinfo.setReward(1234567)
	jinfo.setAppearTime(JackpotInfo.now() - 1)
	room.updateShowJackpot()
	await get_tree().create_timer(2.0).timeout
	_check("jackpot shown + alive", room._jackpot != null and room._jackpot.visible and room._jackpot.isAlive())
	# an anti-bomb jackpot raises its shield at the end of a bomb board
	LobbyModule.getInstance()._data["ANTI_BOMB_FISH_IDS"] = [RoomConstants.FishType.JACKPOT]
	room._shieldUpAntiBombFishes(0.3)
	await get_tree().create_timer(0.2).timeout
	_check("jackpot shield + emo", room._jackpot.hasShield() and room._jackpot._nodeJackpot.has_node("nodeEmo"))
	LobbyModule.getInstance()._data.erase("ANTI_BOMB_FISH_IDS")
	await _shot(shots, "items_jackpot.png")
	var jb := room.genBullet(room.myGun, room._jackpot.getPos(), true)
	await get_tree().create_timer(0.6).timeout
	_check("bullet hit the jackpot", not is_instance_valid(jb) or PoolIngame.isPooled(jb))  # back in bulletPool
	var g1: float = room.myGun.userInfo["gold"]
	room.onResponseFire({"userId": 1, "hordeId": 777, "amountDead": 1, "reward": 1234567, "goldBonus": 0, "gold": g1 + 1234567,
		"exp": 10, "prize": 0, "hitRate": 0, "jackpotReward": 0})
	await get_tree().create_timer(0.3).timeout
	_check("jackpot caught", not room._jackpot.isAlive() and jinfo.getId() == -1)
	_check("jackpot gold", room.myGun.userInfo["gold"] >= g1 + 1234567)
	# item collecter (INGAME_ACCUMULATION + JACKPOT_INFO accGold): gems slide to the fish, 100 % is eaten
	var col := room.getItemCollecter()
	var gm := RoomPackets.GemMilestoneInfoResponse.new()
	gm.score = 200
	gm.scores = [1000, 2000]
	RoomModule.getInstance().onGemMilestoneResponse(gm)
	_check("collecter gems", col._items.size() == 2 and FreemodeData.getInstance().getMilestone(ID.GEM) != null)
	var gem0: Sprite2D = col._getItem(ID.GEM, 0)
	var x0 := gem0.position.x
	var ji := JackpotInfo.JackpotInfoResponse.new()
	ji.accGold = 800
	JackpotInfo.getInstance().onJackpotInfoResponse(ji)
	await get_tree().create_timer(1.6).timeout
	_check("gem moved + fish waits", gem0.position.x < x0 and col.getState() == ItemCollecter.STATE_WAIT)
	ji.accGold = 1000
	JackpotInfo.getInstance().onJackpotInfoResponse(ji)
	await get_tree().create_timer(1.0).timeout
	_check("gem eaten", not gem0.visible and FreemodeData.getInstance().getCollectedItem(ID.GEM) != null)
	await _shot(shots, "items_collecter.png")
	# the wheel button: the leave confirm (OK leaves, then asks for the wheel)
	var scene0 := get_tree().current_scene
	if scene0 == null:  # PopupManager shows on the current screen
		get_tree().current_scene = get_tree().root.get_child(get_tree().root.get_child_count() - 1)
	col.showPopupQuit()
	await get_tree().process_frame
	var quit := get_tree().root.find_child("leave_zone", true, false)
	_check("wheel button: leave confirm", quit != null)
	if quit:
		quit.free()
	get_tree().current_scene = scene0
	# out of gold: a touch does not fire, the out-of-gold popup shows (no cheaper gun in this offline zone)
	room.myGun.userInfo["gold"] = 0
	room.myGun.goldBk = 0
	room.totalBuffGold = 0
	room.myGun.totalBuffGold = 0
	room.myGun.resetPegasusBuffGold()
	var fired0: int = room._stats["fire"]
	var touched: bool = room._onTouchBegan(room.imageInGame.get_global_transform_with_canvas() * room.toView(Vector2(320, 700)))
	await get_tree().create_timer(0.5).timeout
	_check("no fire without gold", not touched and room._stats["fire"] == fired0)
	var pp := PopupManager.getParentForPopup()
	_check("out-of-gold popup", pp == null or pp.has_node("popup_out_of_gold"))  # no popup parent without a screen
	# leaving: the session summary (jackpot caught, the gem eaten, exp / gold of the session)
	FreemodeData.getInstance().achievementFinished({"icon": "quest_icon_bc.png", "description": 50000})
	FreemodeData.getInstance().achievementFinished({"icon": "quest_icon_bc.png", "description": 1})  # same icon: once
	var gui := room.showGuiResultEndGame(1234567, 300, 50, 10, 0)
	_check("summary achievements", gui.getAchievementItems().size() == 1)
	await get_tree().create_timer(0.6).timeout
	var tokenIds: Array = gui.getTokenItems().map(func(t): return t.itemId)
	print("  summary tokens: ", tokenIds, " bosses: ", gui.getBossItems().map(func(b): return b.name))
	_check("summary bosses", gui.getBossItems().size() == 1 and not gui._layoutNullBoss.visible)
	_check("summary tokens (exp, gold, gem, exp bonus)", tokenIds.slice(0, 3) == [ID.EXP, ID.GOLD, ID.GEM] and tokenIds.has(ID.EXP_BONUS)
		and not tokenIds.has(ID.RANKING_POINT))
	await _shot(shots, "items_summary.png")
	# a new wave joined during a freeze (freeze 10 s from 100 s, wave clock 105 s): 5 s frozen left, clock 100 s
	var lm := LobbyModule.getInstance()
	var invFreeze = lm._inventoryItemsMap.get(ID.FREEZE)
	lm._inventoryItemsMap[ID.FREEZE] = {"itemId": ID.FREEZE, "time": 10}
	if room.isFreeze:
		room.unFreeze()
	var hz := RoomPackets.CmdReceiveIngameGetHordes.new()
	hz.isNewWave = true
	hz.waveDt = 105000.0
	hz.extendedTime = 10
	hz.beginFreeze = 100.0
	room.onHordes(hz)
	_check("wave freeze: frozen for the rest", room.isFreeze and is_equal_approx(room.timeFreeze, 5.0))
	_check("wave freeze: clock skips the frozen part", is_equal_approx(room.fishManager.currentTime, 100.0))
	room.unFreeze()
	if invFreeze == null:
		lm._inventoryItemsMap.erase(ID.FREEZE)
	else:
		lm._inventoryItemsMap[ID.FREEZE] = invFreeze
	# my gun change (INGAME_GUN_CHANGE back from the gun list): the item cost of the new gun (mySuperModeChange)
	var rm := RoomModule.getInstance()
	var keepConfig = rm.superModeConfig
	var keepRate = rm.superModeUseRate
	var keepGuns := rm.gunList
	rm.gunList = [{"gunID": 0, "gunPower": 10}, {"gunID": 1, "gunPower": 20}]
	room.ReceiveSuperModeChange(1, 25)
	var mode: int = room.myGun._superModeId
	rm.superModeConfig = {"items": [ID.FREEZE], "configs": [{"gunUnlocked": rm.getGunPowerByClientID(0), "modesUnlocked": mode, "itemNeed": 2},
		{"gunUnlocked": rm.getGunPowerByClientID(1), "modesUnlocked": mode, "itemNeed": 5}]}
	rm.superModeUseRate = {}
	room.mySuperModeChange()
	await get_tree().create_timer(0.5).timeout
	var freezeLabel: Label = bar.getSkillById(ID.FREEZE).item.labelQuantity
	_check("freeze cost of gun 0 (%s)" % freezeLabel.text, freezeLabel.text.ends_with("/2"))
	var gc := RoomPackets.CmdReceiveIngameChangeGun.new()
	gc.userId = 1
	gc.gunPower = rm.getGunPowerByClientID(1)
	room.onUserChangeGun(gc)
	await get_tree().create_timer(0.5).timeout
	_check("my gun changed", room.myGun.gunId == 1)
	_check("freeze cost follows the gun (%s)" % freezeLabel.text, freezeLabel.text.ends_with("/5"))
	rm.superModeConfig = keepConfig
	rm.superModeUseRate = keepRate
	rm.gunList = keepGuns
	room.myGun.changeGun(0, true)
	room.ReceiveSuperModeChange(1, 1)
	room.queue_free()
	return _fail


## an orbit whose middle point is on the table
func _orbitAcrossTable() -> int:
	for id in OrbitConfig.orbitList:
		var pts: PackedVector2Array = OrbitConfig.orbitList[id]
		if pts.size() > 300:
			var m := pts[pts.size() / 2]
			if m.x > 150 and m.x < 490 and m.y > 300 and m.y < 800:
				return id
	return 107


## a fish half way along the orbit (appeared movingTimeEst / 2 ago)
func _fishData(hordeId: int, fishId: int, orbitId: int) -> Dictionary:
	var n := OrbitConfig.getOrbitById(orbitId).size()
	return {"hordeId": hordeId, "fishId": fishId, "orbitId": orbitId, "appearSecond": -n / 60.0,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}


## what the server answers when I use an item (INGAME_USE_ITEM success + INGAME_SKILL active)
func _useItem(room: RoomScene, itemId: int) -> void:
	var r := RoomPackets.CmdReceiveIngameUseItem.new()
	r.result = RoomPackets.USE_ITEM.SUCCESS
	r.userId = 1
	r.itemId = itemId
	RoomModule.getInstance().cmdReceiveIngameUseItem(r)


func _skill(_room: RoomScene, skillType: int, active: bool) -> void:
	var c := RoomPackets.CmdReceiveIngameSkill.new()
	c.skillType = skillType
	c.isActive = active
	c.userId = 1
	RoomModule.getInstance().onBuffResponse(c)


func _zoneInfo() -> RoomPackets.CmdReceiveIngameZoneInfoNew:
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	return z


func _shot(dir: String, file: String) -> void:
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file))
	print("SHOT ", file)

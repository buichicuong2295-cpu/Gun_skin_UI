## Map saga offline: fake MAP_SAGA_INFO data -> lobby carousel + MapSagaInfoPopup (conditions, fishes, next / prev).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_map_saga.gd [shot_dir]
## (screenshots only with a window)
extends Node

const RT := RoomConstants.ROOM_TYPE
const C := MapSagaConstants.CONDITION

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


static func _condition(id: int, current: float, unlock: float, price: float = 0) -> MapSagaCondition:
	var c := MapSagaCondition.new()
	c.setCondition(id)
	c.setCurrentValue(current)
	c.setUnlockValue(unlock)
	var cur := MapSagaCondition.UnlockCurrency.new()
	cur.price = price
	c.setUnlockCurrency(cur)
	return c


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var module := MapSagaModule.getInstance()
	module.reset()
	FishConfigManager.getInstance().loadConfig()
	_check("fish config loaded", FishConfigManager.getInstance().getListConfig().size() > 50)

	# what a MAP_SAGA_INFO would set: aquarium locked (1 quest), dragon locked (2 quests), vip gold membership
	module.getMapData(RT.AQUARIUM).setConditions([_condition(C.CATCH_WEALTH_FISH, 3, 10, 500)])
	var dragon := module.getMapData(RT.DRAGON_PALACE)
	dragon.setConditions([_condition(C.CATCH_DRAGON, 1, 5), _condition(C.CATCH_KING_DRAGON, 0, 1)])
	dragon.setInfo([{"id": RoomConstants.FishType.METAL_DRAGON, "value": 300}, {"id": RoomConstants.FishType.WOOD_DRAGON, "value": 100}])
	var vip := module.getMapData(RT.VIP_GOLD)
	vip.setConditions([_condition(C.CATCH_BOSS_LION, 2, 2)])
	vip.setRoomType(MapSagaConstants.ROOM_TYPE.MEMBER_SHIP)
	module.setTrialMapId(0)
	FishConfigManager.getInstance().filterConfig()
	_check("map ids", MapSagaUtils.getMapIds().size() == 4)
	_check("dragon best/worst", dragon.getBestDragon() == RoomConstants.FishType.METAL_DRAGON and dragon.getWorstDragon() == RoomConstants.FishType.WOOD_DRAGON)
	_check("aquarium locked, vip unlocked but needs membership", not module.getMapData(RT.AQUARIUM).isUnlocked() \
		and vip.isUnlocked() and not vip.canJoinNow())

	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(0.6).timeout
	var lobby: LobbyLayer = get_tree().current_scene
	_check("carousel buttons", lobby._mapBtns.size() == 4)
	var aqBtn: MapSagaButton = lobby._getMap(RT.AQUARIUM)
	_check("aquarium button locked state", aqBtn._isLocked and (aqBtn.ui("_btnMap") as BaseButton).disabled)
	await _shot("map_saga_lobby")

	# trial map: the locked aquarium as the trial one -> the tooltip + the glow running around it
	module.setTrialMapId(RT.AQUARIUM)
	lobby._onBtnMapClicked(RT.AQUARIUM)
	await get_tree().create_timer(0.6).timeout
	lobby.updateTrialMap()
	_check("trial tooltip + glow", lobby.ui("_imgToolTipTrial").visible and lobby._trialGlowEffect != null \
		and lobby._trialGlowEffect.visible and lobby._trialGlowEffect._glowOut4 != null)
	await get_tree().create_timer(0.4).timeout  # the tooltip text fades in
	await _shot("map_saga_trial")
	module.setTrialMapId(0)
	lobby._onBtnMapClicked(RT.NORMAL)
	await get_tree().create_timer(0.6).timeout

	# Pegasus out on the dragon palace: its icon there, one broadcast per appearance, Pegasus fish -> that map
	var ld: Dictionary = LobbyModule.getInstance()._data
	ld["PEGASUS_ID"] = RoomConstants.FishType.PEGASUS_SKY
	ld["PEGASUS_MAP_ID"] = RT.DRAGON_PALACE
	ld["PEGASUS_NEXT_SEC"] = 12345.0
	var bm := BroadcastManager.getInstance()
	var n0: int = bm._broadcasts.size() if "_broadcasts" in bm else -1
	PegasusBroadcast.broadcast()
	PegasusBroadcast.broadcast()
	var dpBtn: MapSagaButton = lobby._getMap(RT.DRAGON_PALACE)
	_check("pegasus icon on its map only", dpBtn.ui("_imgPegasusBase").visible and not aqBtn.ui("_imgPegasusBase").visible)
	if n0 >= 0:
		_check("pegasus broadcast once", bm._broadcasts.size() == n0 + 1 \
			and bm._broadcasts[-1].getType() == BroadcastData.TYPE.PEGASUS and bm._broadcasts[-1].getMessage() != "")
	_check("pegasus fish -> its map", module.getSuitableMap(RoomConstants.FishType.PEGASUS_SKY).getMapId() == RT.DRAGON_PALACE)
	await _shot("map_saga_pegasus")
	ld.erase("PEGASUS_ID")
	ld.erase("PEGASUS_MAP_ID")
	lobby.updatePegasus()

	module.showPopupMapInfo(RT.AQUARIUM)
	await get_tree().create_timer(0.6).timeout
	var popup: MapSagaInfoPopup = module.getPopupMapInfo()
	_check("info popup shown", popup != null)
	if popup == null:
		return _fail
	_check("aquarium: 1 quest row", popup._questMilestones.size() == 1)
	var expected := FishConfigManager.getInstance().getListConfig().filter(
		func(f): return module.getMapData(RT.AQUARIUM).hasFish(f.getID())).size()
	_check("aquarium: fish cells (%d)" % expected, popup._fishes.size() == expected and expected > 0)
	_check("aquarium: lock icon", popup.ui("_imgLock").visible)
	await _shot("map_saga_info_aquarium")

	# browse: aquarium -> dragon palace (2 quests) -> vip gold (unlocked: no quest frame, membership frame)
	popup._onBtnNextClicked()
	await get_tree().create_timer(0.3).timeout
	_check("next -> dragon palace", popup._info.getMapId() == RT.DRAGON_PALACE and popup._questMilestones.size() == 2)
	await _shot("map_saga_info_dragon")
	popup._onBtnNextClicked()
	await get_tree().create_timer(0.3).timeout
	_check("next -> vip gold, conditions hidden", popup._info.getMapId() == RT.VIP_GOLD \
		and not popup.ui("_imgFrameQuest").visible and popup.ui("_imgFrameMemberShip").visible)
	await _shot("map_saga_info_vip")
	_check("last map: next disabled", (popup.ui("_btnNext") as BaseButton).disabled)

	# unlock response for the dragon quest row
	popup._onBtnPrevClicked()
	await get_tree().create_timer(0.3).timeout
	var resp := MapSagaNetworkHandler.MapSagaUnlockConditionResponse.new()
	resp.result = 1
	resp.roomType = RT.DRAGON_PALACE
	resp.condition = C.CATCH_DRAGON
	dragon.unlockCondition(C.CATCH_DRAGON)
	EventBus.dispatchCustomEvent(MapSagaConstants.EVENT_NAME.UNLOCK_CONDITION, resp)
	await get_tree().create_timer(1.0).timeout
	_check("unlock animates the progress bar to full", popup._questMilestones[0]._progressWidth() >= \
		(popup._questMilestones[0].ui("_imgProgressBg") as Control).size.x)
	popup.hide_popup()
	await get_tree().create_timer(0.5).timeout
	_check("popup closed", module.getPopupMapInfo() == null)

	# lobby menu (PopupMenu): map saga entry opens the main popup
	lobby.onBtnSettingClicked()
	await get_tree().create_timer(0.6).timeout
	var menu: PopupMenu_ = lobby.get_node_or_null("_nodeMenu")
	_check("lobby menu opens", menu != null)
	if menu:
		var names := menu._btns.map(func(b): return String(b.name))
		_check("menu buttons %s" % [names], names.has("_btnSetting") and names.has("_btnSaga") and names.has("_btnLogout"))
		await _shot("map_saga_menu")
		(menu.ui("_imgPopup").get_node("_btnSaga") as BaseButton).pressed.emit()

	# main popup: one button per map on the markers, map picture scrolled to the bottom
	await get_tree().create_timer(1.8).timeout  # first visit: paper-unroll animation (1 s)
	var main: MapSagaPopup = module.getPopup()
	_check("main popup registered", main != null)
	if main:
		var btns := main.ui("_imgBgr").get_children().filter(func(c): return c is MapSagaButton)
		_check("main popup: 5 map buttons", btns.size() == 5)
		_check("main popup: scrolled to bottom (jumpToBottom)", is_equal_approx(main._scroll._scroll_offset, main._scroll._max_scroll))
		await _shot("map_saga_main")
		main.hide_popup()
		await get_tree().create_timer(0.5).timeout
		_check("main popup closed", module.getPopup() == null)

	module.showLockPopup(RT.DRAGON_PALACE)
	await get_tree().create_timer(0.6).timeout
	var lock = PopupManager.getParentForPopup().get_node_or_null("MapSagaLockPopup_%d" % RT.DRAGON_PALACE)
	_check("lock popup", lock is MapSagaLockPopup and (lock.ui("_txtDescription") as HtmlText).getPlainString().contains(MapSagaUtils.getMapName(RT.DRAGON_PALACE)))
	await _shot("map_saga_lock")
	lock.hide_popup()
	await get_tree().create_timer(0.5).timeout

	# two maps unlocked since the last MAP_SAGA_INFO: popups one after the other
	module.saveUnlockIds([RT.AQUARIUM, RT.DRAGON_PALACE])
	module.checkAndShowPopupUnlock()
	await get_tree().create_timer(0.6).timeout
	var parent := PopupManager.getParentForPopup()
	var u1 = parent.get_node_or_null("MapSagaUnlockPopup_%d" % RT.AQUARIUM)
	_check("unlock popup 1", u1 is MapSagaUnlockPopup)
	await _shot("map_saga_unlock")
	u1.hide_popup()
	await get_tree().create_timer(0.6).timeout
	_check("unlock popup 2 after the first hides", parent.get_node_or_null("MapSagaUnlockPopup_%d" % RT.DRAGON_PALACE) is MapSagaUnlockPopup)
	for c in parent.get_children():
		if c is MapSagaUnlockPopup:
			c.queue_free()

	# an unlocked dragon palace: the "King of the sea" record panel (one row per dragon kind) above the fishes
	var king := PersonalRecordData.Milestone.new()
	king.setID(PersonalRecordUtils.ID.KING_OF_SEA)
	king.setLevel(2)
	king.setMaxLevel(5)
	var subs := []
	for id in [PersonalRecordUtils.ID.CATCH_METAL_DRAGON, PersonalRecordUtils.ID.CATCH_WOOD_DRAGON, PersonalRecordUtils.ID.CATCH_FIRE_DRAGON]:
		var sa := PersonalRecordData.SubAction.new()
		sa.setID(id)
		sa.setCurrentAccumulate(3)
		sa.setNextAccumulate(10)
		subs.append(sa)
	king.setSubActions(subs)
	var prData := PersonalRecordData.getInstance()
	var keepMilestones := prData.getMilestones()
	prData.setMilestones([king])
	dragon.setConditions([_condition(C.CATCH_DRAGON, 5, 5), _condition(C.CATCH_KING_DRAGON, 1, 1)])
	module.showPopupMapInfo(RT.DRAGON_PALACE)
	await get_tree().create_timer(0.6).timeout
	var dp: MapSagaInfoPopup = module.getPopupMapInfo()
	var panel: MapSagaPersonalRecordPanel = dp._personalRecordPanel if dp else null
	_check("dragon palace record panel", dragon.isUnlocked() and panel != null and panel._milestones.size() == 3)
	await _shot("map_saga_dragon_record")
	if dp:
		dp.hide_popup()
		await get_tree().create_timer(0.5).timeout
	prData.setMilestones(keepMilestones)
	module.reset()
	return _fail

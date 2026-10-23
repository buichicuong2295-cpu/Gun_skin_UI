## Layout smoke (offline): every script that builds a Cocos layout (BaseNode.syncAllChild) is created with no
## arguments, shown on screen for a few frames, then freed. With LAYOUT_PROBE=1 the runtime probe compares each one
## with its Cocos JSON (the screens no other test opens). Scripts whose _init needs arguments are listed as skipped.
## Run: LAYOUT_PROBE=1 godot --path . res://tests/runner.tscn -- res://tests/scene/smoke_all_layouts.gd [shot_dir]
## Optional env SMOKE_FILTER: only scripts whose path contains it (several: comma separated). SMOKE_CASES_ONLY=1: only
## the explicit cases (_cases(): the layouts the generic loop cannot reach: a variant / theme / data argument, a
## showPopup-style factory, a view shown by another method).
extends Node

## screens that leave the test scene (scene switches, login / network flows) or need a live room
const SKIP := ["scripts/room/ui/RoomScene.gd", "scripts/login/", "scripts/lobby/LobbyScene.gd", "scripts/lobby/LobbyLayer.gd",
	"scripts/minigame/MiniGameScene", "Scene.gd"]

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _scripts(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_scripts(dir.path_join(sub), out)
	for f in d.get_files():
		if f.ends_with(".gd"):
			var p := dir.path_join(f)
			if FileAccess.get_file_as_string(p).contains("syncAllChild("):
				out.append(p)


## the method's required arguments filled with a neutral value of their type (null: a type it cannot make)
func _defaultArgs(m: Dictionary):
	var out := []
	var need: int = m["args"].size() - m["default_args"].size()
	for i in need:
		var a: Dictionary = m["args"][i]
		match int(a["type"]):
			TYPE_NIL, TYPE_OBJECT: out.append(null)
			TYPE_BOOL: out.append(false)
			TYPE_INT: out.append(0)
			TYPE_FLOAT: out.append(0.0)
			TYPE_STRING: out.append("")
			TYPE_STRING_NAME: out.append(&"")
			TYPE_VECTOR2: out.append(Vector2.ZERO)
			TYPE_COLOR: out.append(Color.WHITE)
			TYPE_DICTIONARY: out.append({})
			TYPE_ARRAY: out.append([])
			TYPE_CALLABLE: out.append(Callable())
			_: return null
	return out


## a new instance: the static create(...) factory when the script has one, else new(...), with neutral arguments
func _make(s: GDScript):
	var init := {"args": [], "default_args": []}
	for m in s.get_script_method_list():
		if m["name"] == "create" and (int(m["flags"]) & METHOD_FLAG_STATIC):
			var a = _defaultArgs(m)
			if a != null:
				return s.callv("create", a)
		if m["name"] == "_init":
			init = m
	var args = _defaultArgs(init)
	if args == null:
		return null
	return s.callv("new", args)


func _probe() -> Node:
	for c in get_parent().get_children():
		if c.has_method("scan") and c != self:
			return c
	return null


func _match(p: String, filters: Array) -> bool:
	return filters.is_empty() or filters.any(func(f): return p.contains(f))


func run() -> int:
	var env := OS.get_environment("SMOKE_FILTER")
	var filters := Array(env.split(",", false)) if env != "" else []
	var files := []
	if OS.get_environment("SMOKE_CASES_ONLY") != "1":
		_scripts("res://scripts", files)
	var shown := 0
	var skipped := []
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	await get_tree().process_frame
	var probe := _probe()
	for p in files:
		if not _match(p, filters):
			continue
		if SKIP.any(func(k): return p.contains(k)):
			continue
		var s := load(p) as GDScript
		if s == null:
			skipped.append(p)
			continue
		var any := false
		for cls in _classes(s, p):
			if await _show(cls, holder, probe):
				shown += 1
				any = true
		if not any:
			skipped.append(p)
	# the cases' showPopup-style factories add their popup to the current scene (PopupManager.getParentForPopup; the
	# runner clears it): a full-screen scene of their own, so they build in the tree as in the game
	var scene := Control.new()
	scene.name = "SmokeScene"
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().root.add_child(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().current_scene = scene
	for c in _cases():
		var label := "%s %s%s" % [c["path"], c.get("inner", ""), c.get("tag", "")]
		if not _match(label, filters):
			continue
		if await _runCase(c, scene, probe):
			shown += 1
		else:
			skipped.append("case " + label)
	if get_tree().current_scene == scene:
		get_tree().current_scene = null
	if is_instance_valid(scene):
		scene.queue_free()
	print("SMOKE shown=%d skipped=%d" % [shown, skipped.size()])
	for p in skipped:
		print("SKIPPED ", p)
	_check("layouts shown", shown > 0)
	holder.queue_free()
	return _fail


## the script and its inner classes (the files that hold several views), not the external scripts it preloads
func _classes(s: GDScript, path: String) -> Array:
	var out := []
	if s.can_instantiate():
		out.append(s)
	for v in s.get_script_constant_map().values():
		if v is GDScript and (v.resource_path == "" or v.resource_path.begins_with(path)) and v != s:
			out.append_array(_classes(v, path))
	return out


## one view on screen for a few frames (the probe scans it), then freed; false when it is not a Control
func _show(s: GDScript, holder: Control, probe: Node) -> bool:
	return await _present(_make(s), holder, probe)


## n on screen (unless a showPopup-style factory already put it in the tree; then no show_popup() either), after(n)
## a frame later, a few frames, the probe scan, then freed
func _present(n, holder: Control, probe: Node, after: Callable = Callable()) -> bool:
	if n is RefCounted and n.get("root") is Control:
		n = n.get("root")  # a controller over its layout root (PinballMilestoneRewardWidget)
	if not n is Control:
		if n is Node and not (n as Node).is_inside_tree():
			n.free()
		return false
	if not (n as Control).is_inside_tree():
		holder.add_child(n)
		if (n as Control).size == Vector2.ZERO and (n as Control).get_child_count() > 0:
			(n as Control).position = holder.size * 0.5  # a zero-size Cocos node: its origin at the screen centre
		if n.has_method("show_popup"):
			n.show_popup()
	if after.is_valid():
		await get_tree().process_frame
		if is_instance_valid(n):
			after.call(n)
	for i in 3:
		await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	if probe:
		probe.scan()
	var nm := ""
	if is_instance_valid(n):
		var sc = n.get_script()
		nm = sc.get_global_name() if sc and sc.get_global_name() != "" else str(n.name)
	var shots := OS.get_environment("SMOKE_SHOTS")
	if shots != "" and is_instance_valid(n):
		# a picture of the view for the rendered comparison with the JS build (tools: jsref capture), 1.5 s after show
		await get_tree().create_timer(1.1).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join(nm + ".png"))
	if probe and probe.has_method("offscreen") and is_instance_valid(n):
		probe.offscreen(n, nm)  # the screen-shape check, once the view has settled
	if is_instance_valid(n):
		n.queue_free()
	await get_tree().process_frame
	return true


# ──────────────────────── explicit cases ────────────────────────

## one case: {path, inner?, call: its static factory ("create" by default; "new"; "generic": the generic loop over the
## script's classes), args?: Array, argsFn?: Callable -> Array (data built at run time), setup? / teardown?: Callable,
## after?: Callable(node) once on screen, tag?: label suffix}. Scripts are loaded by path: one that does not compile
## only fails its own case.
func _runCase(c: Dictionary, holder: Control, probe: Node) -> bool:
	var s := _cls(c["path"], c.get("inner", ""))
	if s == null:
		return false
	if c.has("setup"):
		c["setup"].call()
	var ok := false
	var how: String = c.get("call", "create")
	if how == "generic":
		for cls in _classes(s, c["path"]):
			if await _show(cls, holder, probe):
				ok = true
	else:
		var args: Array = c["argsFn"].call() if c.has("argsFn") else c.get("args", [])
		ok = await _present(s.callv(how, args), holder, probe, c.get("after", Callable()))
	if c.has("teardown"):
		c["teardown"].call()
	return ok


func _cls(path: String, inner: String = "") -> GDScript:
	var s := load(path) as GDScript
	if s and inner != "":
		s = s.get_script_constant_map().get(inner) as GDScript
	return s


const EB := "res://scripts/endless_boss/view/"


## a gear of type / rarity 1 without server data (gear / reset popups)
func _gear():
	var gd := _cls("res://scripts/endless_boss/data/endless_boss_gear_data.gd")
	var rarity = _cls("res://scripts/endless_boss/data/endless_boss_gear_data.gd", "GearRarity").new({type = 1,
		maxLevel = 10, evolveCostGear = 1, evolveCostPearl = 100, evolveSuccessRate = 50})
	return gd.create({id = 1, type = 1, level = 1, buffs = [], nextBuffs = [], upgradeCostPearl = 100,
		resetReceivePearl = 50}, rarity, EndlessBossManager.getInstance().getData().getInventory())


## a gear pack (item 60101: the first weapon) of the flame shop
func _shopPack():
	return _cls("res://scripts/endless_boss/data/endless_boss_shop_data.gd", "ShopPack").create({packID = 1,
		itemID = 60101, itemAmount = 1, costItemID = 0, todayBuyCount = 0, costs = [100], maxBuffs = [],
		unlockAfterScenario = 0, limitPerDay = 5}, EndlessBossManager.getInstance().getData().getInventory())


## the layouts the generic loop does not reach (a variant / theme / data argument, a showPopup-style factory, a
## view only shown by another method, a layout instanced by a plain script)
func _cases() -> Array:
	var out := [
		# BroadcastWidget1/2/3 (hidden until a broadcast runs)
		{path = "res://scripts/broadcast/BroadcastWidget.gd", args = [1], tag = " 1", after = func(n): n.visible = true},
		{path = "res://scripts/broadcast/BroadcastWidget.gd", args = [2], tag = " 2", after = func(n): n.visible = true},
		{path = "res://scripts/broadcast/BroadcastWidget.gd", args = [3], tag = " 3", after = func(n): n.visible = true},
		{path = EB + "EndlessBossItemReward.gd", args = [1]},
		{path = EB + "equipment/EndlessBossEquipmentGuide.gd", call = "showPopup"},
		{path = EB + "equipment/EndlessBossGearPopup.gd", call = "showPopup", argsFn = func(): return [null, _gear()]},
		{path = EB + "equipment/EndlessBossQuickEvolvePopup.gd", call = "showPopup", args = [null]},
		{path = EB + "equipment/EndlessBossQuickEvolvePopup.gd", call = "showResultPopup", args = [null, [], []],
			tag = " result"},
		{path = EB + "equipment/EndlessBossResetPopup.gd", call = "showPopup", argsFn = func(): return [null, _gear()]},
		{path = EB + "equipment/EndlessBossResetSuccessPopup.gd", call = "showPopup",
			argsFn = func(): return [null, _gear(), 50.0, Callable()]},
		{path = EB + "equipment/EndlessBossTotalStatPopup.gd", call = "showPopup", args = [null]},
		{path = EB + "home/EndlessBossStrongerPopup.gd", call = "showPopup", args = [null]},
		{path = EB + "main/EndlessBossBuyEnergyPopup.gd", call = "showPopup", args = [null]},
		{path = EB + "main/EndlessBossConfirmPopup.gd", call = "showPopupConfirm",
			args = [null, Callable(), Callable(), "txt_endless_boss_forgot_claim"]},
		{path = EB + "payment/EndlessBossChestOpenPopup.gd", call = "showPopup",
			args = [null, [{chestID = 60051, inventoryID = 1}]]},
		{path = EB + "payment/EndlessBossChestRatePopup.gd", call = "showPopupWithoutBuy", args = [null, 60051]},
		{path = EB + "payment/EndlessBossChestRatePopup.gd", inner = "RarityWidget", args = [1]},
		{path = EB + "play/EndlessBossFragmentWidget.gd", after = func(n): n.initFragments(50, 3)},
		{path = EB + "ranking/EndlessBossRankingPopup.gd", after = func(n): n.setSelected(true)},
		{path = EB + "ranking/EndlessBossRankingPopupPlayer.gd", call = "showPopup",
			argsFn = func(): return [null, UserRankingData.createFromProtoObj({userID = 1, userName = "smoke", score = 10})]},
		{path = EB + "ranking/EndlessBossRankingRewardsPopup.gd", call = "showPopup"},
		{path = EB + "ranking/EndlessBossRankingTut.gd", call = "showPopup", args = [false]},
		{path = EB + "ranking/EndlessBossRankingTut.gd", call = "showPopup", args = [true], tag = " power"},
		{path = EB + "shop/EndlessBossShopBuyPopup.gd", call = "showPopup", argsFn = func(): return [null, _shopPack()]},
		{path = EB + "tutorial/EndlessBossTutLayer.gd", call = "showLayer"},
		{path = "res://scripts/event/event28/Event28Widgets.gd", inner = "GiftItemWidget", args = [true]},
		{path = "res://scripts/event/event28/Event28Popups.gd", inner = "ResultPopup", call = "new"},
		{path = "res://scripts/event/view/EventRankingMilestone.gd", tag = " event28",
			argsFn = func(): return [Ccs.Event28RankingMilestone, Avatar.AVATAR_TYPE_SQUARE, "Event28_frame_gift_1.png", {}]},
		{path = "res://scripts/event/view/EventRankingMilestone.gd", tag = " event28 mine",
			argsFn = func(): return [Ccs.Event28RankingMilestoneMine, Avatar.AVATAR_TYPE_SQUARE, "Event28_frame_gift_2.png", {}]},
		{path = "res://scripts/event/event31/Event31Popup.gd", call = "new", tag = " cell gifts",
			after = func(n): n.showPopupGift(Vector2(400, 300), null)},
		{path = "res://scripts/event/event35/Event35Widgets.gd", inner = "Icon", call = "new"},
		{path = "res://scripts/room/ui/unlock_gun_popup.gd", inner = "UnlockGunUI", call = "new", args = [10]},
		{path = "res://scripts/lobby/LobbyLayer.gd", call = "new"},
		{path = "res://scripts/minigame/nocindex/view/NocIndexMilestone.gd", inner = "MilestonePopup", call = "new",
			after = func(n): n.add_child(n._createMilestoneWidget())},
		{path = "res://scripts/minigame/slot_three/view/OracleSphereScene.gd", call = "new"},
		{path = "res://scripts/minigame/nocindex/view/NocIndexOfferPopup.gd", tag = " repay",
			setup = func(): NocIndexData.getInstance().setOffer(NocIndexOfferData.create({offerID = 1, placement = "nocindex",
				variant = "REPAY", expiresAtMillis = NocIndexUtils.nowMs() + 600000, priceVnd = 50000, price = 50000.0,
				bonusPercent = 20, promoRemainingToday = 2, promoMaxPerDay = 3})),
			argsFn = func(): return [NocIndexManager.getInstance().getOffer(), "icon"],
			teardown = func(): NocIndexData.getInstance().setOffer(null)},
		{path = "res://scripts/minigame/nocindex/view/NocIndexButtonPay.gd"},
		{path = "res://scripts/wheel/view/pinball_milestone_reward_widget.gd"},
		{path = "res://scripts/wheel/view/PinballMsPopup.gd", call = "new",
			after = func(n): n.add_child(n._createMilestoneWidget())},
		{path = "res://scripts/minigame/baucua/view/GuiBCInteract.gd", call = "new", tag = " gold",
			setup = func(): DataBCModule.getInstance().setMode(BCUtils.BC_MODE.GOLD),
			teardown = func(): DataBCModule.getInstance().setMode(BCUtils.BC_MODE.GEM)},
		{path = "res://scripts/minigame/latca/view/GuiLatCaWidgets.gd", inner = "Interact", call = "new"},
		{path = "res://scripts/minigame/latca/view/GuiLatCaWidgets.gd", inner = "Interact", call = "new", tag = " gold",
			setup = func(): DataLatCa.getInstance().setMode(DataLatCa.MODE.GOLD),
			teardown = func(): DataLatCa.getInstance().setMode(DataLatCa.MODE.GEM)},
		{path = "res://scripts/room/ui/effect/effect_anti_bomb_layer.gd"},
		# BingoScene._addTutorial: a plain BaseNode over the layout (the scene itself needs the mini-game room)
		{path = "res://scripts/common/base_node.gd", call = "new", tag = " bingo tutorial element",
			after = func(n): n.syncAllChild(Res.BINGO_TUTORIAL_ELEMENT)},
	]
	for v in range(1, 8):  # EndlessBossStatItem1..7
		out.append({path = EB + "equipment/EndlessBossStatItem.gd", args = [v], tag = " %d" % v})
	for lv in range(1, 4):  # PegasusSkillEffect_1..3
		out.append({path = "res://scripts/room/ui/effect/effect_eat_pegasus.gd", call = "createAnim", args = [lv],
			tag = " %d" % lv})
	for t in [0, 1, 2]:  # Event27Data.THEME (happy shark, galaxy, samurai): Event27Manager.layout picks the theme dir
		for f in ["Event27Layer.gd", "Event27Views.gd"]:
			out.append({path = "res://scripts/event/event27/" + f, call = "generic", tag = " theme %d" % t,
				setup = func(): Event27Manager.getInstance().getData().setTheme(t),
				teardown = func(): Event27Manager.getInstance().getData().setTheme(1)})
	for t in [1, 2]:  # the milestone rows (galaxy / samurai; happy shark has no milestone popup)
		out.append({path = "res://scripts/event/event27/Event27Views.gd", inner = "MilestonePopup", call = "new",
			tag = " widget theme %d" % t, after = func(n): n.add_child(n._createMilestoneWidget()),
			setup = func(): Event27Manager.getInstance().getData().setTheme(t),
			teardown = func(): Event27Manager.getInstance().getData().setTheme(1)})
	for b in range(12, 27):  # the Dragon5Board element boards (ShareBoard.DRAGON5_LAYOUTS)
		out.append({path = "res://scripts/room/ui/ShareBoard.gd", call = "createDragon5", args = [b], tag = " %d" % b})
	for k in RankingCommonIcon.LAYOUTS:  # the ranking hub icon, one layout per leading type
		out.append({path = "res://scripts/ranking_common/view/RankingCommonIcon.gd", args = [k], tag = " " + k,
			setup = func(): RankingCommonModule.cheatAddFullData(true, ProtoEnum.ranking.RankingType.Royal),
			teardown = func(): RankingCommonModule.cheatAddFullData(false)})
	for v in [-1, 1, 2, 3]:  # the royal rows: mine, top 1..3 (the generic loop builds the plain row)
		out.append({path = "res://scripts/ranking_common/view/royal/RankingCommonRoyalMilestone.gd", args = [v],
			tag = " %d" % v})
	return out

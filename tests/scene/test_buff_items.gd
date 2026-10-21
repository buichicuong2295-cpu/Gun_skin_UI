## Buff items offline: my buff items on the right edge, a PROPHECY_USE_BUFF reply spends and starts the green timer
## (with the effect in the middle), conflicting buffs go grey, the timer ends -> PROPHECY expiry, the list folds.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_buff_items.gd [shot_dir]
extends Node

const ID := ItemConstants.ITEM_ID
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
	var im := ItemsManager.getInstance()
	for id in [ID.BUFF_EXP, ID.BUFF_ITEM_COST, ID.BUFF_MERMAID, ID.BUFF_PEGASUS, 10030]:
		im._inventoryItems[id] = ItemData.create(id, 5, -1)
	var rm := RoomModule.getInstance()
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	# the mermaid buff boosts the golden mermaid (effect2New): that fish gets the yellow outline while it runs
	lobby._buffItemMap[ID.BUFF_MERMAID] = {"id": ID.BUFF_MERMAID, "effect2New": [RoomConstants.FishType.FISH_TIENCAVANG]}
	im._mapFishIdBuffId.clear()
	var orbit: int = OrbitConfig.orbitList.keys()[0]
	var n := OrbitConfig.getOrbitById(orbit).size()
	var fd := func(h: int, t: int) -> Dictionary:
		return {"hordeId": h, "fishId": t, "orbitId": orbit, "appearSecond": -n / 60.0 * 0.5,
			"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}
	room.addFishToWave(fd.call(801, RoomConstants.FishType.FISH_TIENCAVANG))
	room.addFishToWave(fd.call(802, RoomConstants.FishType.PEGASUS_SKY))
	room.addFishToWave(fd.call(803, RoomConstants.FishType.FISH_NEMO))
	await get_tree().create_timer(0.5).timeout
	var golden: Fish = room.fishManager.getFishByHordeId(801)
	var pegasus: Fish = room.fishManager.getFishByHordeId(802)
	_check("no outline before the buff", golden != null and not golden.isBuffedOutlined())
	_check("sky pegasus: its skin + particle", pegasus != null and pegasus.spineSkin != null and pegasus.pegasusParticle != null 		and pegasus.spineSkin.get_skeleton().get_skin() != null and pegasus.spineSkin.get_skeleton().get_skin().get_name() == "horse_02")
	var list := room.getBuffItemLayout()
	_check("buff list shown", list != null and list.visible and list.getItemWidgets().size() == 5)
	var mermaid := list.getItemWidget(ID.BUFF_MERMAID)
	_check("amount badge", mermaid != null and mermaid._txtAmount.text == "5")
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("buff_list.png"))
	# the server accepts the mermaid buff: 1 spent, 2 s left
	var now := Time.get_unix_time_from_system()
	rm._useBuffRequestInfo[ID.BUFF_MERMAID] = {"isAutoUse": false}
	rm.onUseBuffResponse({"result": 0, "buff": {"id": ID.BUFF_MERMAID, "amount": 4, "duration": 2,
		"expiredSecond": SystemModule.getInstance().getTimeServer() * 0.001 + 2, "effect1": 30}})
	_check("buff kept", FreemodeData.getInstance().getBuffInfo(ID.BUFF_MERMAID) != null)
	_check("boosted fish outlined", golden.isBuffedOutlined() and not room.fishManager.getFishByHordeId(803).isBuffedOutlined())
	_check("buff in use", mermaid.isUsing() and mermaid.getItemAmount() == 4 and im.getItemAmount(ID.BUFF_MERMAID) == 4)
	await get_tree().create_timer(0.4).timeout
	var fx := room.imageBgr.get_node_or_null("availableEffect") as ItemBuffEffect
	_check("buff effect in the middle", fx != null and fx.isActive())
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("buff_using.png"))
	await get_tree().create_timer(2.2).timeout
	_check("buff time over", not mermaid.isUsing() and FreemodeData.getInstance().getBuffInfo(ID.BUFF_MERMAID) == null)
	_check("outline off with the buff", is_instance_valid(golden) and not golden.isBuffedOutlined())
	# fold to 2 items / unfold
	list._toggleVisible()
	_check("folded to 2", not list.isShown() and list.getItemWidgets().filter(func(w): return w.visible).size() == 2)
	list._toggleVisible()
	_check("unfolded", list.isShown() and list.getItemWidgets().filter(func(w): return w.visible).size() == 5)
	# the fish prize buff excludes the boss prize buffs (mermaid, pegasus ...)
	list.disableBuffsConflictWith(ID.BUFF_FISH_PRIZE)
	var peg := list.getItemWidget(ID.BUFF_PEGASUS)
	_check("conflicting buffs grey", not mermaid.isItemEnabled() and peg != null and not peg.isItemEnabled() 		and list.getItemWidget(ID.BUFF_EXP).isItemEnabled())
	# a refused buff shows the notice
	rm.onUseBuffResponse({"result": 1, "buff": {"id": ID.BUFF_EXP}})
	_check("refused buff notice", room.get_children().any(func(c): return c is Label and c.name.begins_with("label")))
	for id in [ID.BUFF_EXP, ID.BUFF_ITEM_COST, ID.BUFF_MERMAID, ID.BUFF_PEGASUS, 10030]:
		im._inventoryItems.erase(id)
	lobby._buffItemMap.erase(ID.BUFF_MERMAID)
	im._mapFishIdBuffId.clear()
	room.queue_free()
	return _fail

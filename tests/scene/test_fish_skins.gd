## Fish skins of the room theme (INGAME_FISH_THEME): my skin list sets the skin per fish type; new fish show the
## captured skin visual (frame animation or another spine), the others keep the default; leaving clears them.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_fish_skins.gd [shot_dir]
extends Node

const T := RoomConstants.FishType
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
	var rm := RoomModule.getInstance()
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	# my skins (another user's list is ignored); 9999 is not a fish skin item
	var cmd := RoomPackets.IngameFishSkinResponse.new()
	cmd.listSkinByUser = {1: [4002, 4601, 4102, 5403, 9999], 2: [4001]}
	rm.onFishSkinThemeResponse(cmd)
	_check("nemo skin 2", rm.getFishSkin(T.FISH_NEMO) == 4002)
	_check("turtle / puffer / mermaid skins", rm.getFishSkin(T.FISH_RUA) == 4601 and rm.getFishSkin(T.FISH_CAXANH) == 4102
		and rm.getFishSkin(T.FISH_TIENCAVANG) == 5403)
	_check("not a skin ignored", rm._fishSkins.size() == 4)

	var orbitId := _orbitAcrossTable()
	var types := [T.FISH_NEMO, T.FISH_RUA, T.FISH_CAXANH, T.FISH_TIENCAVANG, T.FISH_CACHIM]
	for i in types.size():
		room.addFishToWave(_fishData(9100 + i, types[i], orbitId, 0.35 + 0.08 * i))
	await get_tree().create_timer(0.5).timeout
	var nemo := room.fishManager.getFishByHordeId(9100)
	_check("nemo frame skin (30 frames, no spine)", nemo.skinId == 4002 and nemo.spineSkin == null and nemo._animFrames.size() == 30)
	_check("nemo skin scale 1.2", is_equal_approx(nemo.spriteFish.scale.x, 1.2))
	var turtle := room.fishManager.getFishByHordeId(9101)
	_check("green turtle spine", turtle.spineSkin != null and str(turtle.spineSkin.get_meta(&"atlas")).ends_with("GreenTurtle.atlas"))
	var puffer := room.fishManager.getFishByHordeId(9102)
	_check("puffer wing spine", puffer.spineSkin != null and str(puffer.spineSkin.get_meta(&"atlas")).ends_with("noc_wing.atlas"))
	var mermaid := room.fishManager.getFishByHordeId(9103)
	_check("purple mermaid spine", mermaid.spineSkin != null and str(mermaid.spineSkin.get_meta(&"atlas")).ends_with("purple_mermaid.atlas"))
	var cachim := room.fishManager.getFishByHordeId(9104)
	_check("no skin = default", cachim.skinId == 0 and not cachim.visual.has("skinId"))
	await get_tree().create_timer(0.5).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("fish_skins.png"))

	# leaving the zone clears the skins: the default nemo spine again
	var lz := RoomPackets.CmdReceiveIngameLeaveZone.new()
	lz.type = lz.LEAVE_MSG_TO_ME
	lz.myCurrInfo = {"gold": 0}
	rm.clearFishSkin()  # what INGAME_LEAVE_ZONE does before the delegates (onLeaveZone goes to the lobby)
	room.addFishToWave(_fishData(9200, T.FISH_NEMO, orbitId, 0.5))
	await get_tree().create_timer(0.2).timeout
	var nemo2 := room.fishManager.getFishByHordeId(9200)
	_check("default nemo spine", nemo2.skinId == 0 and nemo2.spineSkin != null and str(nemo2.spineSkin.get_meta(&"atlas")).ends_with("Nemo.atlas"))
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


## a fish `along` of the way on the orbit
func _fishData(hordeId: int, fishId: int, orbitId: int, along: float) -> Dictionary:
	var n := OrbitConfig.getOrbitById(orbitId).size()
	return {"hordeId": hordeId, "fishId": fishId, "orbitId": orbitId, "appearSecond": -n / 60.0 * along,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}

## Boss skill effects offline: phoenix / fox / piranha / eel / pegasus "eat" effects play on a RoomScene without a
## server, land on the seat (aura + countdown), the buff gold boards come up, the effects free themselves.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_skills.gd [shot_dir]
extends Node

const B := RoomConstants.BuffId
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var room := RoomScene.new()
	add_child(room)
	room.updateZoneInfo([
		{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 9000, "gunPower": 1, "level": 3}])
	var me := room.myGun
	var other := room.getUserById(2)
	_check("seats ready", me != null and other != null and me.isMine)
	if me == null or other == null:
		return _fail

	# phoenix on my seat, fox on the other seat (as catchFish does: effect first, then activeSkill)
	EffectEatPhoenix.create(room, me, Vector2(320, 700), me.havePhoenixBuff())
	me.activeSkill(B.PHOENIX, 0)
	room.activePhoenixSkill(1, 30, 30)  # INGAME_SKILL from the server sets the times
	EffectEatAura.fox(room, other)
	other.activeSkill(B.FOX, 0)
	room.activeBossSkill(B.FOX, 2, 30)
	await _wait(1.6)
	await _shot(shots, "skill_phoenix_fox.png")
	await _wait(3.0)
	_check("phoenix effect done", room._skillEffectLayer.get_child_count() == 0)
	_check("phoenix ring on my seat", is_instance_valid(me.effCirclePhoenix) and me.effCirclePhoenix.visible)
	_check("buff gold board shown", room.ui("imageBgPhoenixSkill").visible)
	_check("fox aura on the cannon", other.imageGun.get_node_or_null("foxGunAura") != null)
	_check("fox fire particles", other.imageBgUserInRoom.get_node_or_null("particle_1") is CCParticleSystem)
	await _shot(shots, "skill_auras.png")

	# eel (mine, dark board) then pegasus (level 2)
	SkillInfo.createElectric(2, 0.2, 1)
	EffectEatElectricEel.create(room, me)
	me.activeSkill(B.ELECTRIC_EEL, 0)
	room.activeBossSkill(B.ELECTRIC_EEL, 1, 30)
	await _wait(1.8)
	await _shot(shots, "skill_eel.png")
	await _wait(2.6)
	_check("eel aura", me.imageBg.get_node_or_null("ElectricEelAura") != null)
	SkillInfo.createPegasus(2, 25, 1)
	room.resetPegasusBuffGold()
	EffectEatPegasus.create(room, me, Callable(), RoomConstants.FishType.PEGASUS_SKY)
	me.activeSkill(B.PEGASUS, 0)
	room.activeBossSkill(B.PEGASUS, 1, 30)
	await _wait(1.2)
	await _shot(shots, "skill_pegasus.png")
	await _wait(0.8)
	await _shot(shots, "skill_pegasus2.png")
	await _wait(1.8)
	_check("pegasus aura", me.imageBg.get_node_or_null("PegasusAura") != null)
	_check("pegasus gold board", room.ui("imageBgPegasusSkill").visible)
	room.addBuffGold(12345)
	_check("pegasus gold counted", me.getPegasusGold() == 12345)

	# fox bullets carry the tails and open 3 nets; eel bullets open the electric net
	var fb := room.genBullet(other, Vector2(320, 500), false)
	_check("fox trail on the bullet", fb.haveFoxTrail())
	var before := room._effectLayer.get_child_count()
	room.spawnNet(fb, null)
	_check("fox triple net", room._effectLayer.get_child_count() - before == 3)
	var eb := room.genBullet(me, Vector2(320, 500), true)
	_check("eel bullet", eb.fromElectricEel)
	room.spawnElectricNet(eb, null)
	_check("electric net", room._effectLayer.get_node_or_null("electricNet") != null)
	await _wait(0.2)
	await _shot(shots, "skill_nets.png")

	# piranha on the other seat, then the server stops the skills
	EffectEatAura.piranha(room, other)
	other.activeSkill(B.PIRANHA, 0)
	room.activeBossSkill(B.PIRANHA, 2, 30)
	await _wait(2.0)
	_check("piranha aura", other.imageBg.get_node_or_null("piranhaGunAura") != null)
	for id in [B.PHOENIX, B.ELECTRIC_EEL, B.PEGASUS]:
		room.deactiveBossSkill(id, 1)
	room.deactiveBossSkill(B.FOX, 2)
	room.deactiveBossSkill(B.PIRANHA, 2)
	await _wait(1.0)
	_check("auras removed", me.imageBg.get_node_or_null("ElectricEelAura") == null and me.imageBg.get_node_or_null("PegasusAura") == null \
		and other.imageGun.get_node_or_null("foxGunAura") == null and other.imageBg.get_node_or_null("piranhaGunAura") == null)
	_check("skills gone", me.getNumSkill() == 0 and other.getNumSkill() == 0)
	room.queue_free()
	return _fail


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(dir: String, file: String) -> void:
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file))
	print("SHOT ", file)

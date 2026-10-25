## Pegasus particle offline: Sky / Divine Pegasus swim on an orbit with their yellow / blue trail at the fish origin
## (Pegasus._addParticle: addParticleEffect(this, ..., cc.p(0, 0)), not the plist sourcePosition), then EffectEatPegasus.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_pegasus_particle.gd [shot_dir]
extends Node

const T := RoomConstants.FishType
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(dir: String, file: String) -> void:
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file))


## mean global position of the living particles (FREE: emitted at the fish, then left behind in world space)
func _particleCenter(p: CCParticleSystem) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for i in p.particleCount:
		var d: Dictionary = p._particles[i]
		if d.has("drawPos"):
			var dp: Vector2 = d["drawPos"]
			sum += p.get_global_transform() * Vector2(dp.x, -dp.y)
			n += 1
	return sum / n if n else Vector2.INF


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 12}]
	room.onZoneInfo(z)
	var orbit := 107
	var n := OrbitConfig.getOrbitById(orbit).size()
	for f in [[901, T.PEGASUS_SKY, 0.3], [902, T.PEGASUS_DIVINE, 0.55]]:
		room.addFishToWave({"hordeId": f[0], "fishId": f[1], "orbitId": orbit, "appearSecond": -n / 60.0 * f[2],
			"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}})
	await get_tree().create_timer(0.3).timeout
	for h in [901, 902]:
		var fish: Fish = room.fishManager.getFishByHordeId(h)
		var p: CCParticleSystem = fish.pegasusParticle if fish else null
		_check("pegasus %d: particle at the fish origin" % h, p != null and p.position == Vector2.ZERO and p.rotation_degrees == 180)
	for k in 3:
		await get_tree().create_timer(1.0).timeout
		await _shot(shots, "pegasus_swim_%d.png" % k)
		for h in [901, 902]:
			var fish: Fish = room.fishManager.getFishByHordeId(h)
			if fish == null or fish.pegasusParticle == null:
				continue
			var c := _particleCenter(fish.pegasusParticle)
			# posVar 152 x 18 around the emitter, gravity drags them ~ a fish length behind: within the fish's reach
			_check("pegasus %d t%d: trail around the fish (%s vs %s)" % [h, k, c, fish.global_position],
				c != Vector2.INF and c.distance_to(fish.global_position) < 400)
	SkillInfo.createPegasus(2, 25, 1)
	room.resetPegasusBuffGold()
	EffectEatPegasus.create(room, room.myGun, Callable(), T.PEGASUS_SKY)
	await get_tree().create_timer(0.8).timeout
	await _shot(shots, "pegasus_eat.png")
	await get_tree().create_timer(0.8).timeout
	await _shot(shots, "pegasus_eat2.png")
	room.queue_free()
	return _fail

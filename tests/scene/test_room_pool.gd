## Room pools offline (PoolIngame, poolIngame.js): createPool fills the fish / bullet / net / particle pools when the
## room is entered; caught / expired fish, removed bullets, faded nets, reward / exp / gold labels, catch bubbles, touch
## bubbles, reward particles and frame trails go back to their pools and come back reset (same instances); the pools
## keep their max; the node count stays flat over spawn / kill cycles; the room exit frees every pooled node.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_pool.gd [shot_dir]
extends Node

const T := RoomConstants.FishType
const CYCLES := 8
var _fail := 0
var _horde := 7000


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 5000000, "avatar": "", "level": 12}
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 5000000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 9000, "gunPower": 1, "level": 3}]
	room.onZoneInfo(z)
	room.myGun.isMine = true
	await get_tree().create_timer(0.3).timeout
	var orbitId := _orbitAcrossTable()

	# ── createPool when the room is entered
	PoolIngame.clearAll()
	var t0 := Time.get_ticks_usec()
	PoolIngame.createPool(RoomConstants.ROOM_TYPE.NORMAL)
	print("createPool: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var c := PoolIngame.countPooled()
	print("pooled after createPool: ", c)
	var expectFish := 0
	for type in range(1, T.DRAGON + 1):
		expectFish += PoolIngame.gainMax(type)
	_check("createPool fish (types 1 .. DRAGON x gainMax)", c["fish"] == expectFish)
	_check("createPool nemo 10 / ray 3 / dragon 1", PoolIngame.fishPoolSize(T.FISH_NEMO) == 10
		and PoolIngame.fishPoolSize(T.FISH_CADUOI) == 3 and PoolIngame.fishPoolSize(T.DRAGON) == 1)
	_check("createPool bullets 60 / nets 40 / particles 10", c["bullet"] == 60 and c["net"] == 40 and c["particleReward"] == 10)
	var pooledNemo: Array = (PoolIngame._fishPools[T.FISH_NEMO] as Array).duplicate()
	_check("pooled fish out of the tree", pooledNemo.all(func(f): return f.get_parent() == null and PoolIngame.isPooled(f)))
	_check("pooled fish prebuilt", pooledNemo[0].spriteFish != null and pooledNemo[0].spriteFish.texture != null)

	# ── a fish caught: flies to the cannon in its bubble, back in its pool, then reused reset
	room.addFishToWave(_fishData(T.FISH_NEMO, orbitId, 0.5))
	var fish := room.fishManager.getFishByHordeId(_horde)
	_check("spawned fish is a pooled one", fish != null and pooledNemo.has(fish) and fish.get_parent() == room._fishLayer)
	_check("nemo pool 9", PoolIngame.fishPoolSize(T.FISH_NEMO) == 9)
	fish.takeHit(1)
	room.showFishSpriteHongTam(fish, true)
	fish.shieldUp()
	fish.electrocuted(Color.CYAN)
	room.catchFish(room.myGun, fish, 50000)  # big reward: big bubble
	await get_tree().create_timer(0.3).timeout
	var bubble := fish.spriteBubble
	_check("catch bubble from bubblePool", bubble != null and bubble.get_parent() == fish)
	await get_tree().create_timer(2.0).timeout
	_check("caught fish back in its pool", fish.get_parent() == null and PoolIngame.isPooled(fish) and PoolIngame.fishPoolSize(T.FISH_NEMO) == 10)
	_check("its bubble back in bubblePool", PoolIngame.isPooled(bubble) and fish.spriteBubble == null)
	_check("pooled fish dropped its marks / shields / flashes", fish.get_node_or_null("spriteHongTam") == null
		and fish.spriteFish.get_node_or_null("nodeShield") == null and fish.get_node_or_null("effectElectrocuted") == null)
	_check("pooled fish counts as dead", fish.isDead and fish.isMovingDone and not fish.isLiving())
	room.addFishToWave(_fishData(T.FISH_NEMO, orbitId, 0.5))
	var again := room.fishManager.getFishByHordeId(_horde)
	_check("same instance reused", again == fish)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("reused fish reset: alive, horde id", fish.isLiving() and not fish.isDead and fish.hordeId == _horde)
	_check("reused fish reset: scale / colour / z", absf(fish.scale.x - fish._scale) < 0.001 and fish._scale > 0.5
		and fish.modulate == Color.WHITE and fish.spriteFish.self_modulate == Color.WHITE and fish.z_index == 0)
	_check("reused fish reset: no bubble / marker / no tween", fish.get_node_or_null("bubble") == null
		and fish.spriteHongTam == null and _runningTweens(fish) == 0)
	_check("reused fish on its path (not at the cannon)", room.toView(fish.getPos()).distance_to(fish.position) < 2.0)
	_check("reused fish shadow back", fish.spriteShadow == null or fish.spriteShadow.visible)

	# ── a fish fading out (disappear) and a hit tint cut short come back clean
	fish.takeHit(1)
	room.catchFish(room.myGun, fish, 10)
	room.recycleFish(fish)  # killed mid-flight (e.g. a new wave)
	_check("recycled mid-flight", PoolIngame.isPooled(fish))
	room.addFishToWave(_fishData(T.FISH_NEMO, orbitId, 0.4))
	fish = room.fishManager.getFishByHordeId(_horde)
	await get_tree().create_timer(0.6).timeout
	_check("no leftover flight / tint", fish.isLiving() and fish.spriteFish.self_modulate == Color.WHITE
		and room.toView(fish.getPos()).distance_to(fish.position) < 2.0 and fish.scale.x > 0.5)

	# ── a fish leaving the table goes back to its pool
	var n := OrbitConfig.getOrbitById(orbitId).size()
	room.addFishToWave(_fishData(T.FISH_CAXANH, orbitId, 1.0 - 0.3 / (n / FishMover.LOOP_PER_SECOND)))  # 0.3 s of path left
	var leaving := room.fishManager.getFishByHordeId(_horde)
	await get_tree().create_timer(0.6).timeout
	_check("expired fish pooled", leaving != null and PoolIngame.isPooled(leaving) and not room.fishManager.liveFish.has(leaving))

	# ── a pool past its max frees the extra fish
	var many: Array = []
	for i in 4:
		room.addFishToWave(_fishData(T.FISH_CADUOI, orbitId, 0.3 + 0.05 * i))
		many.append(room.fishManager.getFishByHordeId(_horde))
	for f in many:
		room.recycleFish(f)
	await get_tree().process_frame
	_check("ray pool kept at its max 3", PoolIngame.fishPoolSize(T.FISH_CADUOI) == 3)
	_check("the extra ray freed", many.filter(func(f): return not is_instance_valid(f)).size() == 1)

	# ── bullets: a piranha / clone / fox bullet of mine back in the pool comes back as a plain bullet of bob's
	var bPooled: Array = PoolIngame._bullets.duplicate()
	var b := room.genBullet(room.myGun, Vector2(320, 900), true)
	_check("bullet from the pool", bPooled.has(b) and b.get_parent() == room._bulletLayer and PoolIngame.countPooled()["bullet"] == 59)
	b.activeSkillPiranha()
	b.createFoxTrail()
	b.xBullet()
	b.setFishTarget(room.fishManager.liveFish[0] if not room.fishManager.liveFish.is_empty() else null)
	room._removeBullet(b)
	_check("bullet back in the pool", b.get_parent() == null and PoolIngame.isPooled(b) and not room.bullets.has(b))
	var bob := room.getUserById(2)
	var b2 := room.genBullet(bob, Vector2(320, 300), false)
	_check("same bullet reused", b2 == b)
	_check("reused bullet reset", not b2.catchable and not b2.fromPiranha and b2.get_node_or_null("bulletClone") == null
		and not b2.haveFoxTrail() and b2.imageBullet.scale == Vector2.ONE and b2.fishTarget == null and b2.userId == 2
		and b2.countBounce == 0 and b2.isValid and not b2.isOut and b2.hitIDs.is_empty())
	_check("reused bullet placed at once", b2.position == room.toView(Vector2(b2.posX, b2.posY)))

	# ── nets fade back into netPool
	room.spawnNet(b2, null)
	_check("net from the pool", PoolIngame.countPooled()["net"] == 39)
	await get_tree().create_timer(0.7).timeout
	_check("net back in the pool", PoolIngame.countPooled()["net"] == 40)
	room._removeBullet(b2)

	# ── frame by frame VIP trail back in BulletTrailPool
	var frameTrail := _frameTrailType()
	if frameTrail >= 0:
		var b3 := room.genBullet(room.myGun, Vector2(320, 900), true)
		b3.updateTypeTrail(frameTrail)
		b3.createTrail()
		var trail: Node = b3.trailList[0] if not b3.trailList.is_empty() else null
		room._removeBullet(b3)
		_check("frame trail back in its pool", trail != null and PoolIngame.isPooled(trail) and PoolIngame.countPooled()["bulletTrail"] == 1)
		var b4 := room.genBullet(room.myGun, Vector2(320, 900), true)
		b4.updateTypeTrail(frameTrail)
		b4.createTrail()
		_check("frame trail reused", not b4.trailList.is_empty() and b4.trailList[0] == trail and trail.get_parent() == room._trailLayer)
		room._removeBullet(b4)

	# ── reward / exp labels, the gold label, the reward particle
	room.showRewardEff(1000, 200, Vector2(320, 600))
	room.showExpEff(1, 50, Vector2(320, 600))
	var buffLabel := room._effectLayer.get_node_or_null("textGoldBuff")
	await get_tree().create_timer(1.5).timeout
	c = PoolIngame.countPooled()
	_check("reward + exp labels pooled", c["labelRewardBm"] == 2 and c["labelExp"] == 1 and buffLabel and PoolIngame.isPooled(buffLabel))
	room.showRewardEff(1000, 0, Vector2(320, 600))
	var gl := room._effectLayer.get_node_or_null("textGold") as Control
	_check("reward label reused, white again", gl == buffLabel and gl.modulate.r == 1.0 and gl.modulate.b == 1.0)
	var g := InteractAni.createEffectReceivedGold(room, -100, Vector2(100, 100))
	g.setColor(Color.RED)
	g.enableOutline(Color.BLACK, 1)
	await get_tree().create_timer(1.0).timeout
	_check("gold label pooled", PoolIngame.isPooled(g))
	var g2 := InteractAni.createEffectReceivedGold(room, 100, Vector2(100, 100))
	var ls := g2._text.label_settings
	_check("gold label reused, yellow without outline", g2 == g and ls.font_color == Color.YELLOW and ls.outline_size == 0
		and g2.getString().begins_with("+"))
	room.addFishToWave(_fishData(T.FISH_CACHIM, orbitId, 0.5))
	room._checkAndAddParticleBigReward(1e9, room.fishManager.getFishByHordeId(_horde))
	_check("reward particle from the pool", PoolIngame.countPooled()["particleReward"] == 9)
	await get_tree().create_timer(1.2).timeout
	_check("reward particle back", PoolIngame.countPooled()["particleReward"] == 10)

	# ── touch bubbles while holding a touch
	room.typeAutoFire = RoomScene.AUTO_FIRE_TYPE.TOUCH_MOVE
	room.fire(Vector2(320, 700))
	var eff := room._trailLayer.get_node_or_null("effect")
	_check("touch bubble effect", eff is EffectTouch)
	await get_tree().create_timer(0.8).timeout
	_check("touch bubble back in its pool", eff and PoolIngame.isPooled(eff) and PoolIngame.countPooled()["touchBubble"] == 1)
	room.typeAutoFire = RoomScene.AUTO_FIRE_TYPE.NULL

	# ── a new wave: every live fish back in the pools
	var live := room.fishManager.liveFish.duplicate()
	var hordes := RoomPackets.CmdReceiveIngameGetHordes.new()
	hordes.isNewWave = true
	room.onHordes(hordes)
	_check("new wave pools the live fish", live.all(func(f): return not is_instance_valid(f) or PoolIngame.isPooled(f)))

	# ── perf counter: spawn / kill cycles keep the node count flat
	var counts: Array = []
	for cyc in CYCLES:
		await _cycle(room, orbitId)
		await get_tree().create_timer(0.3).timeout
		counts.append(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("node count per cycle: ", counts)
	print("pooled after cycles: ", PoolIngame.countPooled())
	_check("node count flat over %d cycles" % CYCLES, counts[CYCLES - 1] <= counts[1] + 5)
	c = PoolIngame.countPooled()
	_check("pools within their max", c["bullet"] <= 60 and c["net"] <= 40 and c["labelRewardBm"] <= 15 and c["labelExp"] <= 15
		and c["bubble"] <= 30 and PoolIngame.fishPoolSize(T.FISH_NEMO) <= 10)
	_check("no leftover nets / labels on the table", room._effectLayer.get_child_count() == 0)
	_check("no leftover fish", room._fishLayer.get_children().all(func(f): return f is Fish and f.isLiving()))
	# the table after the cycles, with a few live fish
	for i in 6:
		room.addFishToWave(_fishData([T.FISH_NEMO, T.FISH_CAXANH, T.FISH_RUA][i % 3], orbitId, 0.3 + 0.08 * i))
	await get_tree().create_timer(0.4).timeout
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("room_pool_cycles.png"))

	# ── the room exit frees every pooled node
	var pooled: Array = []
	for pool in PoolIngame._fishPools.values():
		pooled.append_array(pool)
	for pool in [PoolIngame._bullets, PoolIngame._nets, PoolIngame._labelRewardBm, PoolIngame._labelExp,
			PoolIngame._particleReward, PoolIngame._bubbles, PoolIngame._touchBubbles, PoolIngame._bulletTrails]:
		pooled.append_array(pool)
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("room exit freed %d pooled nodes" % pooled.size(), pooled.size() > 100 and pooled.all(func(n): return not is_instance_valid(n)))
	var after := PoolIngame.countPooled()
	_check("pools empty after the exit", after["fish"] == 0 and after["bullet"] == 0 and after["net"] == 0)
	return _fail


## one cycle: 20 fish spawned and caught (bubbles, flights), 30 bullets shot and removed with nets, reward labels
func _cycle(room: RoomScene, orbitId: int) -> void:
	var fishes: Array = []
	for i in 20:
		room.addFishToWave(_fishData([T.FISH_NEMO, T.FISH_CAXANH, T.FISH_CACHIM, T.FISH_RUA][i % 4], orbitId, 0.2 + 0.03 * i))
		fishes.append(room.fishManager.getFishByHordeId(_horde))
	var bob := room.getUserById(2)
	for i in 30:
		var b := room.genBullet(room.myGun if i % 2 == 0 else bob, Vector2(100 + i * 15, 800), i % 2 == 0)
		room.spawnNet(b, null)
		room._removeBullet(b)
	await get_tree().process_frame
	for i in fishes.size():
		var f: Fish = fishes[i]
		if f.isLiving():
			room.catchFish(room.myGun, f, 100 * (i + 1))
			room.showRewardEff(100 * (i + 1), 0, f.getPos())
	await get_tree().create_timer(2.3).timeout


func _runningTweens(n: Node) -> int:
	var k := 0
	for t in n._tweens:
		if t is Tween and (t as Tween).is_valid() and (t as Tween).is_running():
			k += 1
	return k


func _frameTrailType() -> int:
	Bullet._loadTrails()
	for k in Bullet._trailConfig.keys():
		return int(k)
	return -1


func _orbitAcrossTable() -> int:
	for id in OrbitConfig.orbitList:
		var pts: PackedVector2Array = OrbitConfig.orbitList[id]
		if pts.size() > 300:
			var m := pts[pts.size() / 2]
			if m.x > 150 and m.x < 490 and m.y > 300 and m.y < 800:
				return id
	return 107


## a fish of the wave that is `along` of its path by now (the wave clock runs on through the test)
func _fishData(fishId: int, orbitId: int, along: float) -> Dictionary:
	_horde += 1
	var n := OrbitConfig.getOrbitById(orbitId).size()
	var now: float = RoomScene.instance.fishManager.currentTime if RoomScene.instance else 0.0
	return {"hordeId": _horde, "fishId": fishId, "orbitId": orbitId, "appearSecond": now - n / FishMover.LOOP_PER_SECOND * along,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}

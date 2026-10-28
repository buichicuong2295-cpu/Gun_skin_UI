## The boss mode play's world entities against the JS (EndlessBossPlayerSkin.js, SpineWings.js, EndlessBossPlayLayer.js,
## EndlessBossSkillLaser.js):
## - the spine wings (SpineWings) turn by 90 - r (the other wings r - 90) and adjustPosEndlessBoss puts their wings
##   200 px lower: on screen they sit where the Cocos transforms put them;
## - out of the play (skin / equipment tabs) the gun skin's sprite object stands upright (rotation 0);
## - the laser point stays at the skin's origin (native sp.SkeletonAnimation has no content size);
## - addChild(monster, type): a boss stays over the monsters spawned after it;
## - the laser hit effects (addChild(net, 10) in _layoutPlayerBullets): over the player's bullets, under the player,
##   no z_index (it would add up with the play layer's and draw over the HUD).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_endless_boss_world.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


## a Cocos node transform on a point of the node: scale, then the clockwise rotation (y up)
static func _cc(p: Vector2, rot: float, sx: float, sy: float) -> Vector2:
	var q := Vector2(p.x * sx, p.y * sy)
	var r := deg_to_rad(rot)
	return Vector2(q.x * cos(r) + q.y * sin(r), -q.x * sin(r) + q.y * cos(r))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var A := ProtoEnum.endless_boss.ActorType
	var B := ProtoEnum.endless_boss.BulletType
	EndlessBossConfig.EBOrbit.initFromFile(Res.endless_boss_orbit_bin)
	EndlessBossConfig.EBBody.initFromFile(Res.endless_boss_circle_body)
	var mgr := EndlessBossManager.getInstance()
	var pl := EndlessBossPlayLayer.create()
	add_child(pl)
	mgr.setPlayLayer(pl)
	var win := EndlessBossUtils.visibleSize()
	var S := EndlessBossUtils.getPlayElementsScale()
	pl._stageConfig = {
		duration = 60000,
		player = {hp = 1000, attack = 100, attackSpeed = 0.3, speed = 10, bodyID = 1, critDamage = 1.5,
			invincibleTime = 1, skinIDs = [20917, 20913], bulletTypes = [B.BulletNormal], startPosition = {x = 768, y = 400}},
		bulletConfigs = [], monsters = [], orbConfigs = [],
	}
	pl._spawnPlayer()
	var p: EndlessBossPlayer = pl._player
	p.setPosition(Vector2(win.x * 0.5, win.y * 0.3))

	# ── spine wings 20913 (RoyalWings: node rot 90 scale 0.8, wingLeft (40, 80) flipped, wingRight (-40, 80))
	_check("20913 is a SpineWings, 10051 is not", Wings.isSpineWings(20913) and not Wings.isSpineWings(10051))
	var wings: Node2D = p._nodePlayerSkin._wings
	_check("in play: SpineWings rotation 90 - 180", is_equal_approx(wings.rotation_degrees, -90))
	var center := p.get_global_transform().origin
	for w in [["wingLeft", 40.0], ["wingRight", -40.0]]:
		# Cocos: the wing at (x, 80 - 200) in node, node (rot 90, 0.8), wings (rot -90, 0.6, -0.6), player 0.6
		var c := _cc(_cc(Vector2(w[1], 80 - 200), 90, 0.8, 0.8), -90, 0.6, -0.6) * S
		var expected := center + Vector2(c.x, -c.y)
		var n := wings.find_child(w[0], true, false) as Node2D
		var got := n.global_position if n else Vector2.INF
		print("  %s %s (JS %s)" % [w[0], got, expected])
		_check("in play: %s where the JS puts it (200 px lower)" % w[0], got.distance_to(expected) < 0.5)
	var img := EndlessBossPlayerSkin.create()
	add_child(img)
	img.setIsIngame(true)
	img.setSkins([10051])
	_check("in play: image wings rotation 180 - 90", is_equal_approx(img._wings.rotation_degrees, 90))
	img.queue_free()

	# ── the laser point at the skin's origin
	var holder: Control = p.ui("_spineLaserPoint")
	_check("laser point at the player's centre", holder.get_global_transform().origin.distance_to(center) < 0.5)

	# ── out of the play: the gun skin upright
	var lobby := EndlessBossPlayerSkin.create()
	add_child(lobby)
	lobby.position = Vector2(win.x * 0.5, win.y * 0.8)
	lobby.setSkins([20917, 20913])
	var sprite: Node2D = lobby._getGunSkinSpriteObject()
	_check("lobby: the gun skin's sprite object rotation 0", is_equal_approx(sprite.rotation_degrees, 0))
	_check("lobby: SpineWings rotation 90 - 0", is_equal_approx(lobby._wings.rotation_degrees, 90))

	# ── a boss stays over the monsters spawned after it
	var boss := pl._spawnMonster(A.MonsterBoss1)
	boss.setServerMonsterConfig({hp = 10000, attack = 10, attackSpeed = 1, bodyID = 1, critDamage = 1.5,
		bulletTypes = [B.BulletNormal], skills = [], phases = []})
	boss.setPath(EndlessBossConfig.EBOrbit.getOrbitById(EndlessBossConfig.EBOrbit.orbits.keys()[0]), 0)
	pl._boss = boss
	boss.setPos(Vector2(win.x * 0.5, win.y * 0.72))
	var fish := pl._spawnMonster(A.Monster1)
	fish.setPos(Vector2(win.x * 0.5, win.y * 0.68))
	_check("boss drawn over a monster spawned after it", boss.get_index() > fish.get_index())

	# ── the laser hit effects
	p.pointTo(boss)
	var laser := EndlessBossSkillLaser.new()
	laser.initLaser(p, pl, {damageIntervalMs = 100, activeMs = 5000})
	laser._createLaserBulletIfNeeded()
	laser._onActiveTick(1.0 / 30)
	laser.spawnLaserNet(boss.getPosition(), boss, laser._laserBullet)
	var net: Node2D = laser._netPool[0]
	var gameplay: Control = pl.ui("_layoutGameplay")
	var layer := net.get_parent() as Control
	_check("laser nets: no z_index", laser._netPool.all(func(x): return x.z_index == 0))
	_check("laser nets: over the player's bullets, under the player",
		layer.get_parent() == gameplay and layer.get_index() == pl.ui("_layoutPlayerBullets").get_index() + 1
		and layer.get_index() < pl.ui("_layoutPlayer").get_index())
	_check("laser net on the boss", net.get_global_transform().origin.distance_to(boss.get_global_transform().origin) < 0.5)
	await _shot("eb_world")
	laser.destroy()
	return _fail

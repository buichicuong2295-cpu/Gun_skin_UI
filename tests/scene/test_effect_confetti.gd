## EffectConfetti / EffectConfettiTwoStage (src/game/effect): the 4 bursts pairs from the sides, the multi colour
## variant, the two stages (bursts from the bottom, falls from the top, removed after 8 s), no input taken; the popups
## running them: VipUnlockPopup (show), MemberShipCongratPopup (setCongrat), GuildLeagueClaimRewardLayer (show done).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_effect_confetti.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""
var _root: Control = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


static func _particles(n: Node) -> Array:
	return n.get_children().filter(func(c): return c is CCParticleSystem)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.12, 0.2)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	await _testConfetti()
	await _testTwoStage()
	await _testPopups()
	_root.queue_free()
	return _fail


func _testConfetti() -> void:
	var e := EffectConfetti.create()
	_root.add_child(e)
	_check("confetti: full screen, takes no input", e.size == _root.size and e.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var t0 := Time.get_ticks_usec()
	e._shoot()
	print("confetti: one pair created in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for c in _particles(e):
		c.free()
	t0 = Time.get_ticks_usec()
	e.run()
	await get_tree().process_frame
	await get_tree().process_frame
	print("confetti: after 2 frames ", _particles(e).size())
	_check("confetti: first pair at once", _particles(e).size() >= 2 and _particles(e).size() % 2 == 0)
	await _wait(0.4)
	print("confetti: 8 systems after %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var ps := _particles(e)
	_check("confetti: 4 pairs", ps.size() == 8)
	_check("confetti: right side mirrored", ps.filter(func(p): return p.scale.x < 0).size() == 4)
	_check("confetti: Confetti.plist", ps.size() > 0 and ps[0].plistFile == Res.confetti_plist)
	await _shot("confetti_0_4")
	await _wait(0.6)
	await _shot("confetti_1_0")
	await _wait(1.5)
	await _shot("confetti_2_5")
	e.queue_free()
	# EndlessBoss: create(0.1, 7000, true)
	var m := EffectConfetti.create(0.1, 7000, true)
	_root.add_child(m)
	m.run()
	await _wait(0.05)
	_check("multi colours: nothing before showAfter", _particles(m).is_empty())
	await _wait(0.5)
	ps = _particles(m)
	_check("multi colours: Confetti2.plist, 7000 particles, cycled colours", ps.size() == 8 and ps[0].plistFile == Res.confetti2_plist \
		and ps[0].totalParticles >= 7000 and ps[0].startColor != ps[1].startColor)
	await _wait(0.6)
	await _shot("confetti_multi_1_1")
	m.queue_free()
	await _wait(0.1)


func _testTwoStage() -> void:
	var e := EffectConfettiTwoStage.create(0, true)
	_root.add_child(e)
	e.run()
	await _wait(0.1)
	var ps := _particles(e)
	_check("two stage: 15 bursts on the bottom edge", ps.size() == 15 and ps.all(func(p): return absf(p.position.y - e.size.y) < 1))
	var texs := {}
	for p in ps:
		texs[p.texture] = true
	_check("two stage: one texture per burst", texs.size() == 15)
	await _wait(0.3)
	await _shot("confetti_two_stage_0_4")
	await _wait(0.6)
	ps = _particles(e)
	_check("two stage: the falls above the top", ps.filter(func(p): return p.position.y < -40).size() == 15)
	await _wait(0.6)
	await _shot("confetti_two_stage_1_6")
	await _wait(1.5)
	await _shot("confetti_two_stage_3_1")
	await _wait(6.0)
	_check("two stage: removed after 8 s", not is_instance_valid(e))


func _testPopups() -> void:
	var vip := VipUnlockPopup.create()
	vip.setVipType(VipConstants.TYPE_PLATINUM)
	vip.setGifts([ItemGiftData.create(ItemConstants.ITEM_ID.GOLD, 2000000), ItemGiftData.create(ItemConstants.ITEM_ID.GEM, 600)])
	_root.add_child(vip)
	vip.show_popup()
	await _wait(1.2)
	_check("vip unlock: confetti on show", vip._effectConfetti != null and _particles(vip._effectConfetti).size() == 8)
	await _shot("confetti_vip_unlock")
	vip.queue_free()
	var cg := MemberShipCongratPopup.new()
	_root.add_child(cg)
	cg.setCongrat(6)
	cg.show_popup()
	await _wait(1.2)
	_check("member ship congrat: confetti on setCongrat", _particles(cg._effectConfetti).size() == 8)
	await _shot("confetti_member_ship_congrat")
	cg.queue_free()
	var league := GuildLeagueClaimRewardLayer.create()
	_root.add_child(league)
	league.setItems([ItemGiftData.create(ItemConstants.ITEM_ID.GOLD, 1000)])
	league.setRank(1)
	league.show_popup()
	await _wait(0.5)
	_check("league claim: no confetti before the show is done", _particles(league._effectConfetti).is_empty())
	await _wait(1.8)
	_check("league claim: confetti once shown", _particles(league._effectConfetti).size() == 8)
	await _shot("confetti_league_claim")
	league.queue_free()
	await _wait(0.1)

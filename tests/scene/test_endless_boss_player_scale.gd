## The boss mode player's size (EndlessBossPlayer.js / EndlessBossPlayerSkin.js): the player is scaled by PLAY_SCALE (0.6);
## in the play the gun skin's sprite object is set to scale 1, then scaled so its bounding width is SPRITE_SIZE (170,
## x 0.7 for the default skin) and turned to 180 (0 for the default skin). So on screen every gun skin is
## 170 x 0.6 = 102 px wide (71.4 px for the default skin), whatever its room scale. Wings: 0.6 x the player's 0.6.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_endless_boss_player_scale.gd [shot_dir]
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


## the gun skin sprite object's on-screen bounding width (design px)
func _skinWidth(skin: EndlessBossPlayerSkin) -> float:
	var sp: SpineSprite = null
	if skin._gunSkin is GunSkin:
		sp = (skin._gunSkin as GunSkin)._spine
	elif skin._defaultSpine:
		sp = skin._defaultSpine.getSprite()
	if sp == null or sp.get_skeleton() == null:
		return -1
	var b := sp.get_skeleton().get_bounds()
	return b.size.x * absf(sp.get_global_transform().get_scale().x)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.25, 0.4)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var win := get_viewport().get_visible_rect().size
	var S := EndlessBossUtils.getPlayElementsScale()
	var SIZE: float = EndlessBossConfig.EBPlayer.SPRITE_SIZE
	# [skin ids, the JS on-screen width of the gun skin]
	var cases := [
		[[], SIZE * 0.7 * S],
		[[20916], SIZE * S],
		[[20917, 20913], SIZE * S],
		[[20920, 10051], SIZE * S],
	]
	var i := 0
	for c in cases:
		var p := EndlessBossPlayer.create()
		add_child(p)
		p._nodePlayerSkin.setSkins(c[0])
		p.setPosition(Vector2(win.x * (0.2 + 0.6 * (i % 2)), win.y * (0.3 + 0.35 * (i / 2))))
		i += 1
		# the size the JS gives it: the setup pose's bounds (sp.Skeleton.getBoundingBox right after the create)
		var w := _skinWidth(p._nodePlayerSkin)
		await get_tree().process_frame
		print("  (idle pose: %.1f)" % _skinWidth(p._nodePlayerSkin))
		var gs: Node2D = p._nodePlayerSkin._gunSkin
		var sprite: Node2D = gs._spine if gs is GunSkin else gs
		print("  skins %s: width %.1f (JS %.1f), sprite rotation %.0f, wings scale %s" % [str(c[0]), w, c[1],
			sprite.global_rotation_degrees, str(p._nodePlayerSkin._wings.get_global_transform().get_scale())
			if is_instance_valid(p._nodePlayerSkin._wings) else "-"])
		_check("skins %s: gun skin %.0f px wide like the JS" % [str(c[0]), c[1]], absf(w - c[1]) < 2)
		_check("skins %s: facing like the JS" % str(c[0]),
			is_equal_approx(fposmod(sprite.global_rotation_degrees, 360), 0.0 if c[0].is_empty() else 180.0))
	await _shot("eb_player_scale")
	return _fail

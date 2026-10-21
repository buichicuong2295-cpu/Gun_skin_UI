## FishInfoLayer offline: the fish-lib info popup of a FishCell — name, description sized to its text, the picture
## (the bosses swim: spine / frames); one popup reused; "Catch" with no map for the fish hides the button.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_fish_info_layer.gd [shot_dir]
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
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene0 := get_tree().current_scene
	get_tree().root.add_child.call_deferred(screen)  # current_scene must be a child of the root
	await get_tree().process_frame
	get_tree().current_scene = screen
	FishConfigManager.getInstance().loadConfig()
	var cfgs := FishConfigManager.getInstance()
	var cases := [[T.FISH_NEMO, false], [T.FISH_COC, false], [T.ELECTRIC_EEL, true], [T.METAL_DRAGON, true],
		[T.FIRE_DRAGON, true], [T.PEGASUS_SKY, true], [T.LION, true], [T.THUNDER_CAT, true],
		[T.JACKPOT_DRAGON, true], [T.JACKPOT_LION, true], [T.JACKPOT_TURTLE, true]]
	var first: FishInfoLayer = null
	for c in cases:
		var cfg := cfgs.getConfigByID(c[0])
		if cfg == null:
			_check("config %d" % c[0], false)
			continue
		var p := FishInfoLayer.showForFish(cfg)
		if first == null:
			first = p
		await get_tree().create_timer(0.6).timeout
		var name := (p.ui("_txtName") as Label).text
		_check("fish %d: name" % c[0], name != "" and not name.begins_with("fish_name"))  # (small fish have no description)
		if c[1]:
			_check("fish %d swims (review)" % c[0], p._review != null and not p.ui("_imgBoss").visible)
		else:
			_check("fish %d picture" % c[0], p._review == null and p.ui("_imgBoss").visible)
		if shots != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join("fish_info_%d.png" % c[0]))
	_check("one popup reused", screen.get_children().filter(func(n): return n is FishInfoLayer).size() == 1)
	first.hide_popup()
	await get_tree().create_timer(0.5).timeout
	_check("closed", screen.get_children().filter(func(n): return n is FishInfoLayer).is_empty())
	get_tree().current_scene = scene0
	screen.queue_free()
	return _fail

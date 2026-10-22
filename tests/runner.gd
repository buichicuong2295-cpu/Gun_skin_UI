## Runs a test script that needs autoloads (EventBus, ScreenMgr, Sound, Net...). With `-s`, scripts are compiled before
## autoloads exist, so classes using them fail to compile; here the test is loaded after autoloads are ready.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_core_ui.gd
## The test script extends Node and implements `func run() -> int` (number of failures, may await).
extends Node


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("runner: pass the test script path after --")
		get_tree().quit(2)
		return
	var script := load(args[0]) as GDScript
	if script == null or not script.can_instantiate():
		print("RESULT cannot load ", args[0])
		get_tree().quit(2)
		return
	# tests may switch scenes (ScreenMgr): the runner must not be the current scene or it would be freed
	get_tree().current_scene = null
	var test: Node = script.new()
	var probe: LayoutProbe = null
	if LayoutProbe.enabled():  # LAYOUT_PROBE=1: runtime layout check of every layout the test shows
		get_window().size = Vector2i(480, 852)  # the game's window (headless runs default to another aspect)
		probe = LayoutProbe.new(args[0])
		add_child(probe)
	add_child(test)
	var fails: int = await test.run()
	if probe:
		probe.scan()
	print("RESULT ", "OK" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)

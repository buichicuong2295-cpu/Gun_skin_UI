## Runs a test script that needs autoloads (EventBus, ScreenMgr, Sound, Net...). With `-s`, scripts are compiled before
## autoloads exist, so classes using them fail to compile; here the test is loaded after autoloads are ready.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_core_ui.gd
## Env ERROR_LOG=<file>: every runtime error / warning is appended to <file> (tests/tools/error_logger.gd).
## Sound is muted (Master bus); env TEST_SOUND=1 to hear it.
## The test script extends Node and implements `func run() -> int` (number of failures, may await).
extends Node


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("runner: pass the test script path after --")
		get_tree().quit(2)
		return
	# tests run silent (music + effects): the Master bus muted; env TEST_SOUND=1 keeps the sound
	if OS.get_environment("TEST_SOUND") != "1":
		AudioServer.set_bus_mute(0, true)
	# env ERROR_LOG=<file>: errors as JSON lines
	preload("res://tests/tools/error_logger.gd").install(args[0].get_file().get_basename())
	var script := load(args[0]) as GDScript
	if script == null or not script.can_instantiate():
		print("RESULT cannot load ", args[0])
		get_tree().quit(2)
		return
	# tests may switch scenes (ScreenMgr): the runner must not be the current scene or it would be freed
	get_tree().current_scene = null
	var test: Node = script.new()
	var probe: LayoutProbe = null
	# env RUNNER_WINDOW=<w>x<h>: the window of another screen shape (with or without the probe)
	var parts := OS.get_environment("RUNNER_WINDOW").split("x")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		get_window().size = Vector2i(parts[0].to_int(), parts[1].to_int())
	elif LayoutProbe.enabled():
		get_window().size = Vector2i(480, 852)  # the game's window (headless runs default to another aspect)
	if LayoutProbe.enabled():  # LAYOUT_PROBE=1: runtime layout check of every layout the test shows
		probe = LayoutProbe.new(args[0])
		add_child(probe)
	add_child(test)
	var fails: int = await test.run()
	if probe:
		probe.scan(true)  # the last scan: the off-screen check of the layouts still on screen too
	print("RESULT ", "OK" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(fails)

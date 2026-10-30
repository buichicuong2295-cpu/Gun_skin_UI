## Boot scene for `tools/run-game.ps1 -Control`: attaches the godot-mcp game runtime (GPRuntime, pilot_runtime.gd)
## without the editor, then hands over to the real scene. In m3 the godot-mcp editor plugin injects GPRuntime as an
## autoload and hosts the TCP server it connects to; here `tools/simulator/sim_ctl.ps1` hosts that server, and the
## port comes from the command line instead of the editor-written `user://mcp_ipc_port`.
##
## User args (after `--`): --sim-port=<port> (default 6530), --sim-scene=<res path>
## (default: application/run/main_scene).
extends Node

const RUNTIME_SCRIPT := "res://tools/simulator/pilot_runtime.gd"
const DEFAULT_PORT := 6530


func _ready() -> void:
	var port := DEFAULT_PORT
	var scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sim-port="):
			port = int(arg.get_slice("=", 1))
		elif arg.begins_with("--sim-scene="):
			scene = arg.get_slice("=", 1)

	var runtime: Node = load(RUNTIME_SCRIPT).new()
	runtime.name = "GPRuntime"
	# Set before _ready so GPRuntime skips the port file the editor would write.
	runtime.set("_editor_port", port)
	get_tree().root.add_child.call_deferred(runtime)
	print("[Simulator] GPRuntime -> 127.0.0.1:%d, scene %s" % [port, scene])
	get_tree().change_scene_to_file.call_deferred(scene)

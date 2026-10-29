## Pooled nodes are freed at once when the pools are cleared (RoomScene._exit_tree, EndlessBoss poolClear), not queued:
## on an app kill in a room (iOS applicationWillTerminate -> Main::cleanup -> SceneTree.finalize) the delete queue is
## flushed only after the tree and the autoloads are deleted, and the queued nodes then disconnected their signals from
## freed objects (recursive_mutex::lock threw: SIGABRT, log/full-2026-10-26-*.ips).
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_pool_free_on_quit.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	# a pooled node connected to an autoload, as fish / labels are (EventBus listeners)
	var n := Node2D.new()
	EventBus.tree_exiting.connect(n.queue_redraw)
	PoolIngame.putBubble(n)
	_check("pooled", PoolIngame.countPooled()["bubble"] >= 1)
	PoolIngame.clearAll()
	_check("freed at once by clearAll (not left to the delete queue)", not is_instance_valid(n))
	# a pooled node still in the tree keeps the safe path (detach + queue_free)
	var inTree := Node2D.new()
	add_child(inTree)
	PoolIngame.freeOrphan(inTree)
	_check("a node in the tree is detached and queued", is_instance_valid(inTree) and not inTree.is_inside_tree())
	await get_tree().process_frame
	_check("then freed by the queue", not is_instance_valid(inTree))
	return _fail

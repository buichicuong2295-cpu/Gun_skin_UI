## SystemManager — ported from src/game/system/SystemManager.js (processing layer)
## The processing layer lives on the root (above every screen) and is created on first use.
class_name SystemManager
extends RefCounted

static var _processing: ProcessingLayer = null


static func getProcessingLayer() -> ProcessingLayer:
	if not is_instance_valid(_processing):
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null:
			return null
		_processing = ProcessingLayer.new()
		tree.root.add_child.call_deferred(_processing)
	return _processing


static func showProcessing(t: String = "") -> void:
	var p := getProcessingLayer()
	if p == null:
		return
	var apply := func():
		p.setTextProcessing(t)
		p.setShowTime(ProcessingLayer.PROCESSING_TIMEOUT)
		p.show_layer()
	if p.is_node_ready():
		apply.call()
	else:
		p.ready.connect(apply, CONNECT_ONE_SHOT)


static func hideProcessing() -> void:
	if is_instance_valid(_processing) and _processing.is_node_ready():
		_processing.hide_layer()

extends Node

func _ready() -> void:
	var script = load("res://tests/scene/skin_qa_headless_driver.gd")
	if script == null or not script.can_instantiate():
		get_tree().quit(1)
		return
	var driver = script.new()
	get_tree().root.add_child.call_deferred(driver)

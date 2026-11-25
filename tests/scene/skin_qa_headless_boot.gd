extends Node

func _ready() -> void:
	var driver = load("res://tests/scene/skin_qa_headless_driver.gd").new()
	get_tree().root.add_child.call_deferred(driver)

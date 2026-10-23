class_name FirebaseEvent extends RefCounted

var name: String
var params: Dictionary


func _init(a_name: String, a_params: Dictionary = {}) -> void:
	name = a_name
	params = a_params


func to_dict() -> Dictionary:
	return {"name": name, "params": params}

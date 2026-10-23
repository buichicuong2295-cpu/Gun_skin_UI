## NotifyUtil — game.getNotificationLayer() for the lobby modules: calls NotificationLayer.getInstance().<method>(args)
## when that class exists (found at runtime, so these modules do not depend on it at compile time), else a system
## toast for plain messages.
class_name NotifyUtil
extends RefCounted

static var _layerScript: Script = null
static var _looked := false


static func _layer() -> Object:
	if not _looked:
		_looked = true
		_layerScript = globalClass("NotificationLayer")
	if _layerScript == null:
		return null
	return _layerScript.call(&"getInstance")


## a global class (class_name) by name, or null: for classes of other modules that may not exist yet
static func globalClass(className: String) -> Script:
	if _classPaths.is_empty():  # get_global_class_list() builds ~1500 dictionaries per call: read it once
		for c in ProjectSettings.get_global_class_list():
			_classPaths[String(c.get("class", ""))] = String(c.get("path", ""))
	var path: String = _classPaths.get(className, "")
	return load(path) if path != "" else null


static var _classPaths: Dictionary = {}  # class_name -> script path


## call(method, args): true when the notification layer took it
static func call_layer(method: StringName, args: Array) -> bool:
	var l := _layer()
	if l == null or not l.has_method(method):
		return false
	l.callv(method, args)
	return true


## notifyLayer.notify(msg)
static func notify(msg: String) -> void:
	if not call_layer(&"notify", [msg]):
		GuiSystemToast.showSystemToast(msg)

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
		for c in ProjectSettings.get_global_class_list():
			if c.get("class") == "NotificationLayer":
				_layerScript = load(c["path"])
				break
	if _layerScript == null:
		return null
	return _layerScript.call(&"getInstance")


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

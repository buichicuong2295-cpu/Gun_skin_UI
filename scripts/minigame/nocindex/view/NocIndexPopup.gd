## NocIndexPopup — the common part of the NocIndex popups (no JS counterpart): added to the NocIndex scene under a
## fixed name (an older one of the same name is replaced), a done-callback fired once on hide, instant hide
## (the JS popups override playHideAnimation with an immediate callback).
class_name NocIndexPopup
extends PopupBehavior

var _doneCb: Callable = Callable()
var _doneFired := false


func setCallback(cb: Callable) -> void:
	_doneCb = cb


func _fireDone() -> void:
	if _doneFired:
		return
	_doneFired = true
	if _doneCb.is_valid():
		_doneCb.call()


## parent.addChild(this, z, NAME) + PopupBehavior.show; the default parent is the NocIndex scene
func _showIn(popupName: String, z: int, parent: Node = null) -> void:
	if parent == null:
		parent = NocIndexManager.getInstance().getScene()
	if not is_instance_valid(parent):
		return
	var old := parent.get_node_or_null(popupName)
	if old:
		old.name = popupName + "_old"
		old.queue_free()
	name = popupName
	z_index = z
	parent.add_child(self)
	show_popup()


func hidePopup() -> void:
	_isShowing = false
	_fireDone()
	hide_popup()


func _onBtnCloseClicked() -> void:
	hidePopup()


func playHideAnimation(callback: Callable) -> void:
	callback.call()

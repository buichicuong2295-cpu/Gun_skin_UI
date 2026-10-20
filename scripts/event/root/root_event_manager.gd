## RootEventManager — ported from src/game/event/root/RootEventManager.js (+ RootManager)
## Holds data / network / scene / popup / icon of one event. Popup and icon are Nodes and may be freed.
class_name RootEventManager
extends RefCounted

var _data: RootEventData = null
var _network: RootNetworkHandler = null
var _scene: Node = null
var _popup: Node = null
var _icon: Node = null


func setData(data: RootEventData) -> void: _data = data
func getData() -> RootEventData: return _data
func setNetwork(network: RootNetworkHandler) -> void: _network = network
func getNetwork() -> RootNetworkHandler: return _network
func setScene(scene: Node) -> void: _scene = scene
func getScene() -> Node: return _scene if is_instance_valid(_scene) else null
func setPopup(popup: Node) -> void: _popup = popup
func getPopup() -> Node: return _popup if is_instance_valid(_popup) else null
func setIcon(icon: Node) -> void: _icon = icon
func getIcon() -> Node: return _icon if is_instance_valid(_icon) else null


func createIcon() -> Node:
	return null


func clearLogin() -> void:
	if _data:
		_data.clearLogin()

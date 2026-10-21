## EndlessBossTab — ported from src/game/endless-boss/view/EndlessBossTab.js
## Base of the main layer's tabs: id, server log name, selection = visibility, the owning EndlessBossLayer.
class_name EndlessBossTab
extends BaseNode

var _id := 0
var _serverLogName := ""
var _endlessBossLayer = null


func getID() -> int: return _id
func setID(id: int) -> void: _id = id
func setServerLogName(n: String) -> void: _serverLogName = n


func setSelected(isSelected: bool) -> void:
	if not isSelected() and isSelected:
		EndlessBossUtils.sendLogViewUI(_serverLogName)
	visible = isSelected


func isSelected() -> bool: return visible
func setEndlessBossLayer(layer) -> void: _endlessBossLayer = layer

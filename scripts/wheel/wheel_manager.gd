## WheelManager — ported from src/game/wheel/WheelManager.js
## The open pinball screen (ScreenMgr asks it for SCREEN_ID.WHEEL's layer).
## Enter the pinball: WheelNetworkHandler.getInstance().sendWheelEnterRequest() (the screen opens on the answer).
class_name WheelManager
extends RefCounted

static var _inst: WheelManager = null

var _wheelLayer = null


static func getInstance() -> WheelManager:
	if _inst == null:
		_inst = WheelManager.new()
	return _inst


func setWheelLayer(layer) -> void:
	_wheelLayer = layer


func getWheelLayer():
	return _wheelLayer if _wheelLayer != null and is_instance_valid(_wheelLayer) else null


func getMilestoneResetHint() -> String:
	return Localization.text("txt_pinball_milestone_reset_hint").replace("{hour}", "<font color=#5DBF31>0h00</font>")

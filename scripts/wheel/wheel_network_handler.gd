## WheelNetworkHandler — ported from src/game/wheel/network/WheelNetworkHandler.js
## The pinball (protobuf pinball.*): PINBALL_ENTER (gifts, multiples, milestones, gold / gems; opens the screen),
## PINBALL_SPIN (the hole, milestone, milestone gifts), PINBALL_LEAVE. Delegates: onWheelEnterResponse /
## onWheelTurnResponse / onWheelLeaveResponse(response: Dictionary).
## WheelNetworkHandler.getInstance().sendWheelEnterRequest() opens the pinball.
class_name WheelNetworkHandler
extends RootNetworkHandler

const RESULT_SUCCESS := ProtoEnum.pinball.PinballResult.Success

static var _instance: WheelNetworkHandler = null


static func getInstance() -> WheelNetworkHandler:
	if _instance == null:
		_instance = WheelNetworkHandler.new()
	return _instance


func onDisconnect() -> void:
	WheelData.getInstance().clearOnLogin()


static func _decode(type: String, data: PackedByteArray) -> Dictionary:
	return Proto.decode("pinball." + type, InPacket.new(data).getFlatBuffer())


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		ProtoCmd.PINBALL_LEAVE:
			onWheelLeaveResponse(_decode("ResponsePinballLeave", data))
		ProtoCmd.PINBALL_ENTER:
			onWheelEnterResponse(_decode("ResponsePinballEnter", data))
		ProtoCmd.PINBALL_SPIN:
			onWheelTurnResponse(_decode("ResponsePinballSpin", data))
		_:
			return false
	return true


func sendWheelLeaveRequest() -> void:
	sendProtobuf(ProtoCmd.PINBALL_LEAVE)


func onWheelLeaveResponse(r: Dictionary) -> void:
	callDelegates(&"onWheelLeaveResponse", r)


func sendWheelEnterRequest() -> void:
	sendProtobuf(ProtoCmd.PINBALL_ENTER)


static func _setCurrency(r: Dictionary) -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["gold"] = float(r.get("gold", me.get("gold", 0)))
	me["ticket"] = float(r.get("ticket", me.get("ticket", 0)))
	EventBus.dispatchCustomEvent(CustomEvent.PROFILE_UPDATED, me)


func onWheelEnterResponse(r: Dictionary) -> void:
	if int(r.get("result", 0)) == RESULT_SUCCESS:
		var gifts: Array = r.get("items", []).map(func(it):
			return WheelData.Item.new(int(it.get("index", 0)), int(it.get("itemID", 0)), float(it.get("amount", 0))))
		var d := WheelData.getInstance()
		d.setWheelData(int(r.get("ticketPerRound", 0)), gifts, r.get("multiples", []).map(func(v): return int(v)))
		d.setMilestones(r.get("milestones", []).map(func(o): return WheelData.Milestone.createFromProtoObject(o)))
		d.setCurrentAccumulate(float(r.get("milestone", 0)))
		d.setMilestoneResetTime(float(r.get("milestoneResetTime", 0)) / 1000.0)
		_setCurrency(r)
		if ScreenMgr.getCurScreenId() != ScreenMgr.SCREEN_ID.WHEEL:
			ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.WHEEL)
		callDelegates(&"onWheelEnterResponse", r)
	else:
		PopupManager.showPopupSomethingWentWrong(int(r.get("result", 0)))  # failed("WHEEL_ENTER_FAILED")


## a shot (multi = the multiple)
func sendWheelTurnRequest(optValue: int = 1) -> void:
	var s := WheelData.getInstance().getSessionData()
	if s:
		s.addWaitingSpentGem(optValue)
	sendProtobuf(ProtoCmd.PINBALL_SPIN, Proto.encode("pinball.RequestPinballSpin", {"multi": optValue if optValue else 1}))


func onWheelTurnResponse(r: Dictionary) -> void:
	if int(r.get("result", 0)) == RESULT_SUCCESS:
		_setCurrency(r)
		var d := WheelData.getInstance()
		d.setCurrentAccumulate(float(r.get("milestone", 0)))
		for g in d.getMilestoneRewards(r.get("milestoneRewards", [])):
			ItemsManager.getInstance().addItemInventoryAmount(g.getID(), g.getAmount())
	callDelegates(&"onWheelTurnResponse", r)

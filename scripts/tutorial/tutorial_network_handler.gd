## TutorialNetworkHandler — ported from src/game/tutorial_new/network/tutorialNetworkHandler.js
## The version 2 tutorial commands (protobuf ica.proto.tutorial.*) -> TutorialManager. Not registered on its own: the
## registered TutorialData handler passes the ids it does not read to onGameMessage here.
## TUTORIAL_COUPON_INFO is commented out in the JS (and the manager returns at once): not handled.
class_name TutorialNetworkHandler
extends RootNetworkHandler

const PROTO := {
	ProtoCmd.TUTORIAL_STEP_FINISH: "tutorial.ResponseTutorialStepFinish",
	ProtoCmd.TUTORIAL_STEP_UPDATE: "tutorial.ResponseTutorialStepUpdate",
	ProtoCmd.TUTORIAL_FINISH: "tutorial.ResponseTutorialFinish",
	ProtoCmd.TUTORIAL_INFO_NEW: "tutorial.ResponseTutorialInfo",
	ProtoCmd.TUTORIAL_COUNT_UPDATE: "tutorial.ResponseTutorialCountUpdate",
	ProtoCmd.TUTORIAL_BOT_INFO: "tutorial.ResponseTutorialBotInfo",
}

static var _inst: TutorialNetworkHandler = null


static func getInstance() -> TutorialNetworkHandler:
	if _inst == null:
		_inst = TutorialNetworkHandler.new()
	return _inst


func onDisconnect() -> void:
	TutorialManager.getInstance().onDisconnect()


static func decode(id: int, data: PackedByteArray) -> Dictionary:
	if data.is_empty():
		return {}
	var r = Proto.decode(PROTO[id], InPacket.new(data).getFlatBuffer())
	return r if r is Dictionary else {}


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	if not PROTO.has(id):
		return false
	var m := TutorialManager.getInstance()
	var r := decode(id, data)
	match id:
		ProtoCmd.TUTORIAL_STEP_FINISH:
			m.onStepFinishResponse(r)
		ProtoCmd.TUTORIAL_STEP_UPDATE:
			m.onStepUpdateResponse(r)
		ProtoCmd.TUTORIAL_FINISH:
			m.onTutFinishResponse(r)
		ProtoCmd.TUTORIAL_INFO_NEW:
			m.onInfoResponse(r)
		ProtoCmd.TUTORIAL_COUNT_UPDATE:
			m.onTutCountUpdateResponse(r)
		ProtoCmd.TUTORIAL_BOT_INFO:
			m.onTutBotInfoResponse(r)
	return true


func sendQuickFinishTut() -> void:
	sendProtobuf(ProtoCmd.TUTORIAL_QUICK_FINISH)


func sendRequestTutorialAccept(acceptTutorial: bool) -> void:
	sendProtobuf(ProtoCmd.TUTORIAL_ACCEPT, Proto.encode("tutorial.RequestTutorialAccept", {"acceptTutorial": acceptTutorial}))


func sendRequestStepFinish(stepIndex: int) -> void:
	sendProtobuf(ProtoCmd.TUTORIAL_STEP_FINISH, Proto.encode("tutorial.RequestTutorialStepFinish", {"stepIndex": stepIndex}))


## JS packs the count with RequestTutorialAccept (field 1, a bool): RequestTutorialCountUpdate has the same field 1
## as an int32, the schema's own message for this command
func sendRequestTutorialCountUpdate(popupShowGunCount: int) -> void:
	sendProtobuf(ProtoCmd.TUTORIAL_COUNT_UPDATE,
		Proto.encode("tutorial.RequestTutorialCountUpdate", {"popupShowGunCount": popupShowGunCount}))

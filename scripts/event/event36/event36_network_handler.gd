## Event36NetworkHandler — ported from src/game/event/event36/network/Event36NetworkHandler.js
## EVENT_36_* protobuf packets (package ica.proto.event36) -> Event36Manager. Proto.decode fills absent fields with
## their defaults (protobufjs leaves them on the prototype): the manager's _hasField reads "absent" as "default".
class_name Event36NetworkHandler
extends RootNetworkHandler

const LOG_TAG := "[Event36NetworkHandler]"

var _manager = null  # Event36Manager (untyped: the manager holds this handler)


func _init() -> void:
	_initCmdFlag()


func _initCmdFlag() -> void:
	for cmd in [ProtoCmd.EVENT_36_SELECT_RESOURCE, ProtoCmd.EVENT_36_SELECT_BET_LEVEL, ProtoCmd.EVENT_36_DIVE,
			ProtoCmd.EVENT_36_SURFACE, ProtoCmd.EVENT_36_USE_MINE_DETECTOR, ProtoCmd.EVENT_36_USE_BUOY]:
		_cmdFlag[cmd] = false


func setManager(manager) -> void:
	_manager = manager


func onDisconnect() -> void:
	_initCmdFlag()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		ProtoCmd.EVENT_36_INFO:
			onInfoResponse(_decode("ResponseInfo", data))
			return true
		ProtoCmd.EVENT_36_ENTER:
			onEnterResponse(_decode("ResponseEnter", data))
			return true
		ProtoCmd.EVENT_36_SELECT_RESOURCE:
			onSelectResourceResponse(_decode("ResponseSelectResource", data))
			return true
		ProtoCmd.EVENT_36_SELECT_BET_LEVEL:
			onSelectBetLevelResponse(_decode("ResponseSelectBetLevel", data))
			return true
		ProtoCmd.EVENT_36_DIVE:
			onDiveResponse(_decode("ResponseDive", data))
			return true
		ProtoCmd.EVENT_36_SURFACE:
			onSurfaceResponse(_decode("ResponseSurface", data))
			return true
		ProtoCmd.EVENT_36_USE_MINE_DETECTOR:
			onUseMineDetectorResponse(_decode("ResponseUseMineDetector", data))
			return true
		ProtoCmd.EVENT_36_USE_BUOY:
			onUseBuoyResponse(_decode("ResponseUseBuoy", data))
			return true
		ProtoCmd.EVENT_36_RANKING_INFO:
			onRankingInfoResponse(_decode("ResponseRankingInfo", data))
			return true
		ProtoCmd.EVENT_36_RANKING_CLAIM:
			onRankingClaimResponse(_decode("ResponseRankingClaim", data))
			return true
	return false


static func _decode(type: String, data: PackedByteArray) -> Dictionary:
	return Proto.decode("event36." + type, InPacket.new(data).getFlatBuffer())


# ──────────────────────── lifecycle request ────────────────────────

func sendEnterRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_36_ENTER)


func sendInfoRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_36_INFO)


# ──────────────────────── selection request ────────────────────────

func sendSelectResourceRequest(resourceItemId: int) -> void:
	if not canSendCmd(ProtoCmd.EVENT_36_SELECT_RESOURCE):
		return
	sendProtobuf(ProtoCmd.EVENT_36_SELECT_RESOURCE,
		Proto.encode("event36.RequestSelectResource", {"resourceItemId": resourceItemId}))
	onSendCmd(ProtoCmd.EVENT_36_SELECT_RESOURCE)


func sendSelectBetLevelRequest(betLevelId: int) -> void:
	if not canSendCmd(ProtoCmd.EVENT_36_SELECT_BET_LEVEL):
		return
	sendProtobuf(ProtoCmd.EVENT_36_SELECT_BET_LEVEL,
		Proto.encode("event36.RequestSelectBetLevel", {"betLevelId": betLevelId}))
	onSendCmd(ProtoCmd.EVENT_36_SELECT_BET_LEVEL)


# ──────────────────────── dive / tool request ────────────────────────

func _sendNoPayload(cmd: int) -> void:
	if not canSendCmd(cmd):
		return
	sendProtobuf(cmd)
	onSendCmd(cmd)


func sendDiveRequest() -> void:
	_sendNoPayload(ProtoCmd.EVENT_36_DIVE)


func sendSurfaceRequest() -> void:
	_sendNoPayload(ProtoCmd.EVENT_36_SURFACE)


func sendUseMineDetectorRequest() -> void:
	_sendNoPayload(ProtoCmd.EVENT_36_USE_MINE_DETECTOR)


func sendUseBuoyRequest() -> void:
	_sendNoPayload(ProtoCmd.EVENT_36_USE_BUOY)


# ──────────────────────── ranking request ────────────────────────

func sendRankingInfoRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_36_RANKING_INFO)


func sendRankingClaimRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_36_RANKING_CLAIM)


# ──────────────────────── responses ────────────────────────

func onInfoResponse(response: Dictionary) -> void:
	print(LOG_TAG, " onInfoResponse: ", response)
	_manager.onInfoResponse(response)


func onEnterResponse(response: Dictionary) -> void:
	_manager.onEnterResponse(response)


func onSelectResourceResponse(response: Dictionary) -> void:
	resetCmd(ProtoCmd.EVENT_36_SELECT_RESOURCE)
	_manager.onSelectResourceResponse(response)


func onSelectBetLevelResponse(response: Dictionary) -> void:
	resetCmd(ProtoCmd.EVENT_36_SELECT_BET_LEVEL)
	_manager.onSelectBetLevelResponse(response)


func onDiveResponse(response: Dictionary) -> void:
	resetCmd(ProtoCmd.EVENT_36_DIVE)
	_manager.onDiveResponse(response)


func onSurfaceResponse(response: Dictionary) -> void:
	resetCmd(ProtoCmd.EVENT_36_SURFACE)
	_manager.onSurfaceResponse(response)


func onUseMineDetectorResponse(response: Dictionary) -> void:
	resetCmd(ProtoCmd.EVENT_36_USE_MINE_DETECTOR)
	_manager.onUseMineDetectorResponse(response)


func onUseBuoyResponse(response: Dictionary) -> void:
	resetCmd(ProtoCmd.EVENT_36_USE_BUOY)
	_manager.onUseBuoyResponse(response)


func onRankingInfoResponse(response: Dictionary) -> void:
	_manager.onRankingInfoResponse(response)


func onRankingClaimResponse(response: Dictionary) -> void:
	_manager.onRankingClaimResponse(response)

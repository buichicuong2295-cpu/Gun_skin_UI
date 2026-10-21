## RecommendUpdateNetworkHandler — ported from src/game/recommend-update/network/RecommendUpdateNetworkHandler.js
## (+ RecommendUpdateProtocol.js as inner classes; binary packets, field order = wire format).
## RECOMMEND_UPDATE: DETECT after login -> {hasNewVersion, deepLinkUpdate, isForce} into RecommendUpdateData;
## UPDATE when the player taps "update" (tracking).
class_name RecommendUpdateNetworkHandler
extends RootNetworkHandler

## RecommendUpdateInfoRequest.ACTION
const ACTION := {DETECT = 0, UPDATE = 1}

static var _instance: RecommendUpdateNetworkHandler = null


static func getInstance() -> RecommendUpdateNetworkHandler:
	if _instance == null:
		_instance = RecommendUpdateNetworkHandler.new()
	return _instance


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.RECOMMEND_UPDATE:
			onRecommendUpdateInfoResponse(RecommendUpdateInfoResponse.new(data))
			return true
	return false


# ──────────────────────── Requests ────────────────────────

func sendRecommendUpdateInfo(action: int) -> void:
	var request := RecommendUpdateInfoRequest.new()
	request.action = action
	sendPacket(request)


# ──────────────────────── Responses ────────────────────────

func onRecommendUpdateInfoResponse(response: RecommendUpdateInfoResponse) -> void:
	if response == null:
		return
	var data := RecommendUpdateData.getInstance()
	data.setNewVersion(response.hasNewVersion)
	data.setDeepLinkUpdate(response.deepLinkUpdate)
	data.setIsForce(response.isForce)


# ──────────────────────── Packets ────────────────────────

class RecommendUpdateInfoRequest extends OutPacket:
	var action := 0

	func getId() -> int:
		return PacketId.RECOMMEND_UPDATE

	func writeData() -> void:
		putByte(action)


class RecommendUpdateInfoResponse extends InPacket:
	var hasNewVersion := false
	var deepLinkUpdate := ""
	var isForce := false

	func readData() -> void:
		hasNewVersion = getBool()
		deepLinkUpdate = getString()
		isForce = getBool()

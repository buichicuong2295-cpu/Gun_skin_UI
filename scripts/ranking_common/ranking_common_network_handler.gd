## RankingCommonNetworkHandler — ported from src/game/ranking-common/network/RankingCommonNetworkHandler.js
## Protobuf package ranking: RANKING_INFO (no request body) and RANKING_DETAIL_INFO (RequestRankingDetailInfo{type},
## royal only, one request at a time); responses go to RankingCommonModule.
class_name RankingCommonNetworkHandler
extends RootNetworkHandler

static var _instance: RankingCommonNetworkHandler = null


static func getInstance() -> RankingCommonNetworkHandler:
	if _instance == null:
		_instance = RankingCommonNetworkHandler.new()
	return _instance


func _init() -> void:
	_cmdFlag[ProtoCmd.RANKING_DETAIL_INFO] = false


static func _decode(type: String, msg: PackedByteArray) -> Dictionary:
	return Proto.decode("ranking." + type, InPacket.new(msg).getFlatBuffer())


func onGameMessage(id: int, msg: PackedByteArray) -> bool:
	match id:
		ProtoCmd.RANKING_INFO:
			onInfoResponse(_decode("ResponseRankingInfo", msg))
		ProtoCmd.RANKING_DETAIL_INFO:
			onDetailInfoResponse(_decode("ResponseRankingDetailInfo", msg))
		_:
			return false
	return true


func onDisconnect() -> void:
	resetCmd(ProtoCmd.RANKING_DETAIL_INFO)


func sendInfoRequest() -> void:
	sendProtobuf(ProtoCmd.RANKING_INFO)


func sendDetailInfoRequest(type: int) -> void:
	if type != ProtoEnum.ranking.RankingType.Royal:
		return
	if not canSendCmd(ProtoCmd.RANKING_DETAIL_INFO):
		return
	sendProtobuf(ProtoCmd.RANKING_DETAIL_INFO, Proto.encode("ranking.RequestRankingDetailInfo", {type = type}))
	onSendCmd(ProtoCmd.RANKING_DETAIL_INFO)


## ranking.ResponseRankingInfo
func onInfoResponse(response: Dictionary) -> void:
	RankingCommonModule.getInstance().onInfoResponse(response)


## ranking.ResponseRankingDetailInfo
func onDetailInfoResponse(response: Dictionary) -> void:
	resetCmd(ProtoCmd.RANKING_DETAIL_INFO)
	RankingCommonModule.getInstance().onDetailInfoResponse(response)

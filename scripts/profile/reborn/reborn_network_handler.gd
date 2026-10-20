## RebornNetworkHandler — ported from src/game/profile/reborn/network/RebornNetworkHandler.js
## (+ RebornNetworkProtocol.js as inner classes; field order = wire format).
## INFO_REBORN -> RebornData + my user info (expBuff, rebornRewardBuff, rebornEndlessBossAttackBuff, levelReborn),
## CustomEvent.REBORN_UPDATE_INFO; DO_REBORN -> success: RebornResultLayer, failed: "not enough level".
class_name RebornNetworkHandler
extends RootNetworkHandler

const RESULT_FAILED := 0
const RESULT_SUCCESS := 1

static var _instance: RebornNetworkHandler = null


static func getInstance() -> RebornNetworkHandler:
	if _instance == null:
		_instance = RebornNetworkHandler.new()
	return _instance


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.INFO_REBORN:
			onRebornInfo(RebornInfoResponse.new(data))
			return true
		PacketId.DO_REBORN:
			onDoRebornResponse(DoRebornResponse.new(data))
			return true
	return false


func onRebornInfo(r: RebornInfoResponse) -> void:
	RebornData.getInstance().setData(r)
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["expBuff"] = r.expBuff / 100.0
	me["rebornRewardBuff"] = r.rewardBuff
	me["rebornEndlessBossAttackBuff"] = r.endlessBossAttackBuff
	me["levelReborn"] = r.level
	EventBus.dispatchCustomEvent(CustomEvent.REBORN_UPDATE_INFO)
	EventBus.dispatchCustomEvent(CustomEvent.LOBBY_EXTEND_INFO_UPDATE)


## LobbyScene.popupRegeneratesSuccess / popupRegeneratesFailed
func onDoRebornResponse(r: DoRebornResponse) -> void:
	match r.status:
		RESULT_SUCCESS:
			LobbyModule.getInstance().sendUpdateProfileUserInfo()
			AchievementNetworkHandler.getInstance().sendAchievementInfoRequest()
			RebornResultLayer.showLayer(r)
		RESULT_FAILED:
			PopupManager.showPopupInform("TXT_NOT_ENOUGH_LEVEL", "emo_6.png", true, "popup_reborn_failed")


func sendDoRebornRequest() -> void:
	sendPacketId(PacketId.DO_REBORN)


func sendRebornInfoRequest() -> void:
	sendPacketId(PacketId.INFO_REBORN)


class RebornInfoResponse extends InPacket:
	var level := 0
	var requireLevel := 0
	var nextLevel := 0
	var expBuff := 0
	var nextExpBuff := 0
	var rewardBuff := 0
	var nextRewardBuff := 0
	var endlessBossAttackBuff := 0
	var nextEndlessBossAttackBuff := 0

	func readData() -> void:
		level = getInt()
		requireLevel = getInt()
		nextLevel = getInt()
		expBuff = getInt()
		nextExpBuff = getInt()
		rewardBuff = getInt()
		nextRewardBuff = getInt()
		endlessBossAttackBuff = getInt()
		nextEndlessBossAttackBuff = getInt()


class DoRebornResponse extends InPacket:
	var status := 0
	var level := 0
	var nextLevel := 0

	func readData() -> void:
		status = getByte()
		level = getInt()
		nextLevel = getInt()

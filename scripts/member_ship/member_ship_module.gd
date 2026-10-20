## MemberShipModule — ported subset of src/game/member-ship/MemberShipModule.js + network/MemberShipNetworkHandler.js
## Only MEMBER_SHIP_INFO (card expire time / level / cost) for now: map saga needs isActive().
## TODO(GĐ3): trial / upgrade / reset / vouchers, popups, card infos.
class_name MemberShipModule
extends RootNetworkHandler

static var _instance: MemberShipModule = null

var data: MemberShipData = MemberShipData.getInstance()


static func getInstance() -> MemberShipModule:
	if _instance == null:
		_instance = MemberShipModule.new()
	return _instance


func getRemainTime() -> float:
	return data.getExpireTime() - Time.get_unix_time_from_system() if data else 0.0


func getExpireTime() -> float:
	return data.getExpireTime() if data else 0.0


func getCurrentCardIcon() -> Dictionary:
	var currentLevel := data.getCurrentLevel() if data else 1
	return {"normalIcon": "member_icon_%d.png" % currentLevel, "smallIcon": "member_icon_small_%d.png" % currentLevel}


func getCurrentCardName() -> String:
	if not isActive():
		return Localization.text("not_yet_available")
	var currentLevel := data.getCurrentLevel() if data else 1
	return Localization.text("txt_member_ship_card_%d" % currentLevel)


func isActive() -> bool:
	return getRemainTime() > 0


# ──────────────────────── MemberShipNetworkHandler ────────────────────────

func onGameMessage(id: int, packet: PackedByteArray) -> bool:
	match id:
		ProtoCmd.MEMBER_SHIP_INFO:
			onMemberShipInfoResponse(Proto.decode("membership.ResponseMembershipInfo", InPacket.new(packet).getFlatBuffer()))
			return true
	return false


func sendMemberShipInfoRequest() -> void:
	sendProtobuf(ProtoCmd.MEMBER_SHIP_INFO)


func onMemberShipInfoResponse(response: Dictionary) -> void:
	var isntHavingCard := not data.isHavingCard() and data.isAvailable()
	data.setIsAvailable(true)
	data.setExpireTime(response["expireTime"])
	data.setCost(response["cost"])
	data.setCurrentLevel(response["currentCardLevel"])
	if isntHavingCard and data.isHavingCard():
		MapSagaModule.getInstance().onActiveMemberShipCard()
	EventBus.dispatchCustomEvent(CustomEvent.LOBBY_EXTEND_INFO_UPDATE)

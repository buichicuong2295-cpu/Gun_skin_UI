## VipNetworkHandler — ported from src/game/vip/network/VipNetworkHandler.js (+ VipNetworkProtocol.js)
## PROFILE_VIP_INFO_PROTO (vip.ResponseVipInfo) -> VipData + coupon flags; VIP_BUY_PACK (result, gifts, transId) ->
## unlock popup and refreshes; VIP_CLAIM_DAILY_GIFT (gifts) -> the streak popup's VIP gift box; requests: info, enter,
## claim daily gifts, select gift type. Events: CustomEvent.ON_CLAIM_VIP_GIFTS, LOBBY_EXTEND_INFO_UPDATE, ON_BUY_VIP.
## The legacy binary VIP_INFO is not handled (the server sends the protobuf one).
class_name VipNetworkHandler
extends RootNetworkHandler

static var _instance: VipNetworkHandler = null


static func getInstance() -> VipNetworkHandler:
	if _instance == null:
		_instance = VipNetworkHandler.new()
	return _instance


func onDisconnect() -> void:
	VipData.getInstance().clearOnLogin()
	VipManager.getInstance().clearOnLogin()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		ProtoCmd.PROFILE_VIP_INFO_PROTO:
			onVipInfoResponse(Proto.decode("vip.ResponseVipInfo", InPacket.new(data).getFlatBuffer()))
		PacketId.VIP_BUY_PACK:
			onVipBuyPackResponse(VipBuyPackResponse.new(data))
		PacketId.VIP_CLAIM_DAILY_GIFT:
			onVipClaimDailyGiftResponse(VipClaimDailyGiftResponse.new(data))
		_:
			return false
	return true


# ──────────────────────── Requests ────────────────────────

func sendVipInfoRequest() -> void:
	sendProtobuf(ProtoCmd.PROFILE_VIP_INFO_PROTO)


func sendVipClaimDailyGifts() -> void:
	sendPacketId(PacketId.VIP_CLAIM_DAILY_GIFT)


## VipEnterRequest: type byte 0
func sendVipEnterRequest() -> void:
	var req := ByteRequest.new(PacketId.VIP_BUY_PACK)
	req.value = 0
	sendPacket(req)


func sendVipSelectGiftTypeRequest(type: int) -> void:
	var req := SelectGiftTypeRequest.new()
	req.selectedGiftType = type
	sendPacket(req)


# ──────────────────────── Responses ────────────────────────

func onVipInfoResponse(r: Dictionary) -> void:
	var data := VipData.getInstance()
	data.setPacks(r.get("vipInfos", []).map(func(o): return VipData.Info.createFromProto(o)))
	data.setRecommendType(int(r.get("recommend", 0)))
	data.setSelectedGiftType(int(r.get("selectedGiftType", 0)))
	data.setCanClaimDailyGifts(bool(r.get("canClaimDaily", false)))
	data.setIsOpenShop(bool(r.get("canExtend", false)))
	ItemVipCoupon.getInstance().setIsAvailable(bool(r.get("useVipCoupon", false)))
	ItemVipCoupon.getInstance().setInstantBonusChannels(r.get("couponInstantBonusChannels", []))
	EventBus.dispatchCustomEvent(CustomEvent.ON_CLAIM_VIP_GIFTS)
	EventBus.dispatchCustomEvent(CustomEvent.LOBBY_EXTEND_INFO_UPDATE)


## a pack bought (or extended): refresh VIP / daily / map saga / membership, the unlock popup
## TODO(GĐ3): payment tracking (VipManager.consumePaymentTrackingFromFlow, StepTracking GCash), last trans id cache
func onVipBuyPackResponse(r: VipBuyPackResponse) -> void:
	if r.result != 1:
		PopupManager.showPopupSomethingWentWrong(r.result)
		return
	sendVipInfoRequest()
	VipData.getInstance().setCanClaimDailyGifts(false)
	DailyModule.getInstance().sendDailyRewardInfoRequest()
	PopupManager.hidePopup("popup_buy_success")
	var m := VipManager.getInstance()
	m.consumePaymentTrackingFromFlow()
	m.hidePopup()
	m.showPopupUnlock(r.type, r.gifts)
	EventBus.dispatchCustomEvent(CustomEvent.ON_BUY_VIP, r.type)
	MapSagaNetworkHandler.getInstance().sendMapSagaInfoRequest()
	MemberShipModule.getInstance().sendMemberShipInfoRequest()
	MapSagaModule.getInstance().hideAllPopups()


func onVipClaimDailyGiftResponse(r: VipClaimDailyGiftResponse) -> void:
	if r.result != 1:
		PopupManager.showPopupSomethingWentWrong(r.result)
		return
	var view = StreakManager.getInstance().getView()
	if view and view.has_method(&"onCollectVipDailyGifts"):
		view.onCollectVipDailyGifts(r.gifts)
	VipData.getInstance().setCanClaimDailyGifts(false)
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.STREAK)
	LobbyModule.getInstance().sendUpdateInventory()
	EventBus.dispatchCustomEvent(CustomEvent.ON_CLAIM_VIP_GIFTS)


# ──────────────────────── Packets ────────────────────────

class ByteRequest extends OutPacket:
	var _cmd := 0
	var value := 0

	func _init(cmd: int) -> void:
		super(cmd)
		_cmd = cmd

	func getId() -> int:
		return _cmd

	func writeData() -> void:
		putByte(value)


class SelectGiftTypeRequest extends OutPacket:
	var selectedGiftType := 0

	func _init() -> void:
		super(PacketId.VIP_SELECT_GIFT_TYPE)

	func getId() -> int:
		return PacketId.VIP_SELECT_GIFT_TYPE

	func writeData() -> void:
		putInt(selectedGiftType)


class VipBuyPackResponse extends InPacket:
	var type := VipConstants.TYPE_NONE
	var result := 0
	var gifts: Array = []  # ItemGiftData
	var transID := ""

	func readData() -> void:
		type = getByte()
		result = getByte()
		var n := getByte()
		for i in n:
			gifts.append(ItemGiftData.create(getInt(), getInt()))
		transID = getString()


class VipClaimDailyGiftResponse extends InPacket:
	var result := 0
	var gifts: Array = []  # ItemGiftData

	func readData() -> void:
		result = getByte()
		if result == 1:
			var n := getByte()
			for i in n:
				gifts.append(ItemGiftData.create(getInt(), getInt()))

## LuckyStarNetworkHandler — ported from src/game/luckyStar/network/LuckyStarNetworkHandler.js (+ LuckyStarNetworkProtocol.js)
## LUCKY_STAR_INFO (the current quest; none -> ask the next), LUCKY_STAR_NEXT (the next quest, cool down, unlock
## cost), LUCKY_STAR_START / RESULT (progress in the room), CLAIM, UNLOCK (gems), REFRESH (gems).
## Event CustomEvent.LUCKY_STAR_INFO_UPDATED. LuckyStarNetworkHandler.getInstance().sendLuckyStarInfoRequest() ...
class_name LuckyStarNetworkHandler
extends RootNetworkHandler

static var _instance: LuckyStarNetworkHandler = null


static func getInstance() -> LuckyStarNetworkHandler:
	if _instance == null:
		_instance = LuckyStarNetworkHandler.new()
	return _instance


func onDisconnect() -> void:
	LuckyStarManager.getInstance().clearOnLogin()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.LUCKY_STAR_INFO:
			onLuckyStarInfoResponse(InfoResponse.new(data))
		PacketId.LUCKY_STAR_RESULT:
			onLuckyStarResultResponse(ResultResponse.new(data))
		PacketId.LUCKY_STAR_START:
			onLuckyStarStartResponse(StartResponse.new(data))
		PacketId.LUCKY_STAR_CLAIM:
			onLuckyStarClaimResponse(ByteResponse.new(data).result)
		PacketId.LUCKY_STAR_NEXT:
			onLuckyStarNextResponse(NextInfoResponse.new(data))
		PacketId.LUCKY_STAR_UNLOCK:
			onLuckyStarUnlockResponse(UnlockResponse.new(data))
		PacketId.LUCKY_STAR_REFRESH:
			onLuckyStarRefreshResponse(RefreshResponse.new(data))
		_:
			return false
	return true


# ──────────────────────── Requests ────────────────────────

func sendLuckyStarInfoRequest() -> void:
	sendPacketId(PacketId.LUCKY_STAR_INFO)


func sendLuckyStarStartRequest() -> void:
	sendPacketId(PacketId.LUCKY_STAR_START)


func sendLuckyStarClaimRequest() -> void:
	sendPacketId(PacketId.LUCKY_STAR_CLAIM)


func sendLuckyStarNextRequest() -> void:
	sendPacketId(PacketId.LUCKY_STAR_NEXT)


func sendLuckyStarUnlockRequest() -> void:
	sendPacketId(PacketId.LUCKY_STAR_UNLOCK)


func sendLuckyStarRefreshRequest() -> void:
	sendPacketId(PacketId.LUCKY_STAR_REFRESH)


# ──────────────────────── Responses ────────────────────────

func onLuckyStarInfoResponse(r: InfoResponse) -> void:
	var info := r.info
	var m := LuckyStarManager.getInstance()
	if info.haveQuest():
		sendLuckyStarNextRequest()
		return
	info.updateStatus()
	m.setLuckyStarInfo(info)
	match info.getStatus():
		LuckyStarConstants.STATUS_COMPLETE:
			m.popupResult(true)
		LuckyStarConstants.STATUS_FAIL:
			m.popupResult(false)
	EventBus.dispatchCustomEvent(CustomEvent.LUCKY_STAR_INFO_UPDATED)


## 1: done, 2: progress
func onLuckyStarResultResponse(r: ResultResponse) -> void:
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if r.result == 1:
		if info:
			info.setFishProgress(info.getFishAmount())
	elif r.result == 2:
		if info and r.fishProgress >= 0:
			info.setFishProgress(r.fishProgress)
	if ScreenMgr.isInFreemodeScreen():
		LuckyStarManager.getInstance().roomUpdate()


func onLuckyStarStartResponse(r: StartResponse) -> void:
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if r.result == 1 and info:
		info.setExpireTime(r.expiredTime)
		info.setIsStarted(true)
		info.updateStatus()
		if ScreenMgr.isInFreemodeScreen():
			LuckyStarManager.getInstance().roomUpdate()


## (as the JS: in a room the profile is asked again, elsewhere the finish popup is told there is a reward)
func onLuckyStarClaimResponse(result: int) -> void:
	if result != 1:
		return
	var info := LuckyStarManager.getInstance().getLuckyStarInfo()
	if info:
		info.setStatus(LuckyStarConstants.STATUS_END)
		sendLuckyStarNextRequest()
	if ScreenMgr.isInFreemodeScreen():
		LobbyModule.getInstance().sendUpdateProfileUserInfo()
	elif info:
		LuckyStarManager.getInstance().roomReward()


func onLuckyStarNextResponse(r: NextInfoResponse) -> void:
	var m := LuckyStarManager.getInstance()
	if not r.nextInfo.haveNext():
		m.setLuckyStarNextInfo(null)
	else:
		m.setLuckyStarInfo(null)
		m.setLuckyStarNextInfo(r.nextInfo)
	EventBus.dispatchCustomEvent(CustomEvent.LUCKY_STAR_INFO_UPDATED)


func onLuckyStarUnlockResponse(r: UnlockResponse) -> void:
	var m := LuckyStarManager.getInstance()
	var nextInfo := m.getLuckyStarNextInfo()
	match r.result:
		1:
			if ScreenMgr.isInFreemodeScreen():
				LobbyModule.getInstance().sendUpdateProfileUserInfo()
			if nextInfo == null:
				return
			var info := LuckyStarInfo.create()
			info.setFishID(nextInfo.getRawFishID())
			info.setGunPower(nextInfo.getGunPower())
			info.setFishProgress(0)
			info.setFishAmount(nextInfo.getFishAmount())
			info.setIsStarted(false)
			info.setDuration(nextInfo.getDuration())
			info.setExpireTime(nextInfo.getExpireTime())
			info.setListGift(nextInfo.getListGift())
			if info.getRefreshCost() <= 0:
				info.setRefreshCost(nextInfo.getRefreshCost())
			info.updateStatus()
			m.setLuckyStarInfo(info)
			m.unlockPopupLuckyStar()
			PopupManager.showPopupInform("TXT_LUCKY_STAR_UNLOCK_SUCCESS", "emo_2.png")
			EventBus.dispatchCustomEvent(CustomEvent.LUCKY_STAR_INFO_UPDATED)
		-1, -2, -3, -4:
			m.closePopupLuckyStar()
			var keys := {-1: "TXT_LUCKY_STAR_UNLOCK_FAIL", -2: "TXT_LUCKY_STAR_UNLOCK_LIMIT",
				-3: "TXT_LUCKY_STAR_UNLOCK_NOT_CURRENT", -4: "TXT_LUCKY_STAR_UNLOCK_NO_NEXT"}
			PopupManager.showPopupInform(keys[r.result], "emo_6.png")
		-5:
			m.closePopupLuckyStar()
			PopupManager.showPopupOutOfGem()


func onLuckyStarRefreshResponse(r: RefreshResponse) -> void:
	if r.returnCode == 1:
		# UserInfo.spentGem(cost)
		var me := LobbyModule.getInstance().getMyUserInfo()
		me["ticket"] = max(0.0, float(me.get("ticket", 0)) - r.refreshCost)
		EventBus.dispatchCustomEvent(CustomEvent.PROFILE_UPDATED, me)
		PopupManager.showPopupInform("TXT_REFRESH_SUCCESS", "emo_2.png")
	else:
		PopupManager.showPopupSomethingWentWrong(r.returnCode)
		NotifyUtil.notify(Localization.text("TXT_CANNOT_REFRESH"))


# ──────────────────────── Packets ────────────────────────

static func _readGifts(p: InPacket) -> Array:
	var gifts := []
	var n := p.getByte()
	for i in n:
		var itemID := p.getInt()
		var amount := p.getInt()
		gifts.append({"itemID": itemID, "amount": amount})
	return gifts


class InfoResponse extends InPacket:
	var info: LuckyStarInfo = null

	func readData() -> void:
		info = LuckyStarInfo.create()
		info.setFishID(getInt())
		if info.getRawFishID() > 0:
			info.setGunPower(getInt())
			info.setFishProgress(getInt())
			info.setFishAmount(getInt())
			info.setIsStarted(getBool())
			info.setDuration(getInt())
			info.setExpireTime(getInt())
			info.setListGift(LuckyStarNetworkHandler._readGifts(self))
			info.setRefreshCost(getInt())
			info.setMaxGold(getDouble())


class NextInfoResponse extends InPacket:
	var nextInfo: LuckyStarInfo = null

	func readData() -> void:
		nextInfo = LuckyStarInfo.create()
		nextInfo.setFishID(getInt())
		if nextInfo.getRawFishID() > 0:
			nextInfo.setGunPower(getInt())
			nextInfo.setFishAmount(getInt())
			nextInfo.setDuration(getInt())
			nextInfo.setCoolDown(getInt())
			nextInfo.setUnlockCost(getInt())
			nextInfo.setListGift(LuckyStarNetworkHandler._readGifts(self))
			nextInfo.setRefreshCost(getInt())


class StartResponse extends InPacket:
	var result := -1
	var expiredTime := 0

	func readData() -> void:
		result = getByte()
		if result == 1:
			expiredTime = getInt()


class ResultResponse extends InPacket:
	var result := -1
	var fishProgress := 0
	var fishAmount := 0
	var expiredTime := 0

	func readData() -> void:
		result = getByte()
		fishProgress = getInt()
		if fishProgress >= 0:
			fishAmount = getInt()
			expiredTime = getInt()


class ByteResponse extends InPacket:
	var result := -1

	func readData() -> void:
		result = getByte()


class UnlockResponse extends InPacket:
	var result := -1
	var expiredTime := -1

	func readData() -> void:
		result = getByte()
		if result > 0:
			expiredTime = getInt()


class RefreshResponse extends InPacket:
	var returnCode := 0
	var refreshCost := 0

	func readData() -> void:
		returnCode = getByte()
		refreshCost = getInt()

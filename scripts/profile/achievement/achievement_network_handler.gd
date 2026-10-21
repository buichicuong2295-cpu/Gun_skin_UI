## AchievementNetworkHandler — ported from src/game/profile/achievement/network/AchievementNetworkHandler.js
## (+ AchievementNetworkProtocol.js as inner classes; field order = wire format).
## Events: CustomEvent.ACHIEVEMENT_UPDATE_INFO, ACHIEVEMENT_CLAIM_GRAND_ACHIEVEMENT (RewardItemData[]),
## ACHIEVEMENT_CLAIM_MILESTONE_WITH_ID ({items, id}), ACHIEVEMENT_CLAIMING_MILESTONE.
## A finished achievement (not the grand one): NotificationLayer.notifyAchievementComplete + FreemodeData.achievementFinished
## (the room summary's session achievements).
class_name AchievementNetworkHandler
extends RootNetworkHandler

static var _instance: AchievementNetworkHandler = null


static func getInstance() -> AchievementNetworkHandler:
	if _instance == null:
		_instance = AchievementNetworkHandler.new()
	return _instance


func onDisconnect() -> void:
	AchievementData.getInstance().clear()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.ACHIEVEMENT_INFO:
			onAchievementInfo(AchievementInfoResponse.new(data))
			return true
		PacketId.ACHIEVEMENT_STATE_CHANGED:
			return true
		PacketId.ACHIEVEMENT_FINISH:
			onAchievementFinish(AchievementFinishResponse.new(data))
			return true
		PacketId.ACHIEVEMENT_CLAIM:
			onAchievementClaim(AchievementClaimResponse.new(data))
			return true
	return false


func onAchievementInfo(r: AchievementInfoResponse) -> void:
	var d := AchievementData.getInstance()
	d.setAchievements(r.achievements)
	d.setEnable(true)
	d.isAchievementUnlocked = r.isAchievementUnlocked
	d.achievementUnlockAtLevel = r.achievementUnlockAtLevel
	d.remainTimeToUnlock = r.remainTimeToUnlock
	EventBus.dispatchCustomEvent(CustomEvent.ACHIEVEMENT_UPDATE_INFO)


func onAchievementFinish(r: AchievementFinishResponse) -> void:
	var item := AchievementData.getInstance().getAchievementById(r.achievementId)
	if item:
		item.updateData(r.claimedMilestone, r.finishedMilestone, r.currentAccumulate)
		var grand := AchievementData.getInstance().getAchievementGrand()
		if grand == null or r.achievementId != grand.id:
			NotifyUtil.call_layer(&"notifyAchievementComplete", [item])
			var freemode = FreemodeData.getInstance()
			if freemode.has_method(&"achievementFinished"):
				freemode.achievementFinished({"icon": item.getIcon(), "description": item.getFinishedAccumulate()})
		EventBus.dispatchCustomEvent(CustomEvent.ACHIEVEMENT_UPDATE_INFO)


func onAchievementClaim(r: AchievementClaimResponse) -> void:
	match r.status:
		AchievementData.CLAIM_SUCCESS:
			LobbyModule.getInstance().sendUpdateProfileUserInfo()
			LobbyModule.getInstance().sendUpdateInventory()
			sendAchievementInfoRequest()
			var items := []
			if r.giftTicket > 0:
				items.append(RewardItemData.createWithData(ItemConstants.ITEM_ID.GEM, r.giftTicket))
			if r.achievementPoint > 0:
				items.append(RewardItemData.createWithData(ItemConstants.ITEM_ID.ACHIEVEMENT_POINT, r.achievementPoint))
			var grand := AchievementData.getInstance().getAchievementGrand()
			if grand and r.achievementId == grand.id:
				EventBus.dispatchCustomEvent(CustomEvent.ACHIEVEMENT_CLAIM_GRAND_ACHIEVEMENT, items)
			else:
				EventBus.dispatchCustomEvent(CustomEvent.ACHIEVEMENT_CLAIM_MILESTONE_WITH_ID, {"items": items, "id": r.achievementId})
		AchievementData.CLAIM_SUCCESS_ALL:
			RewardManager.showClaimItemLayer([RewardItemData.createWithData(ItemConstants.ITEM_ID.GEM, r.giftTicket)])
			sendAchievementInfoRequest()
		_:
			GuiSystemToast.showSystemToast(Localization.text("txt_failed_please_check_again"))


func sendAchievementInfoRequest() -> void:
	sendPacketId(PacketId.ACHIEVEMENT_INFO)


func sendAchievementClaimRequest(achievementId: int) -> void:
	var req := AchievementClaimRequest.new()
	req.achievementId = achievementId
	sendPacket(req)


## UserInfo level up: ask again once the unlock level is reached
func checkUnlockFeatureAndSendInfoRequest() -> void:
	var d := AchievementData.getInstance()
	if not d.isUnlocked() and d.getUnlockLevel() <= int(LobbyModule.getInstance().getMyUserInfo().get("level", 0)):
		sendAchievementInfoRequest()


class AchievementClaimRequest extends OutPacket:
	var achievementId := -1

	func getId() -> int:
		return PacketId.ACHIEVEMENT_CLAIM

	func writeData() -> void:
		putInt(achievementId)


class AchievementInfoResponse extends InPacket:
	var achievements: Array = []
	var isAchievementUnlocked := false
	var achievementUnlockAtLevel := 0
	var remainTimeToUnlock := 0

	func readData() -> void:
		var count := getShort()
		for i in count:
			var a := AchievementData.Item.new()
			a.id = getInt()
			a.achievementType = getByte()
			a.param = getInt()
			var mc := getShort()
			for j in mc:
				var m := AchievementData.Milestone.new()
				m.requiredAccumulate = getLong()
				m.giftTicket = getInt()
				m.achievementPoint = getInt()
				a.milestones.append(m)
			a.claimedMilestone = getByte()
			a.finishedMilestone = getByte()
			a.currentAccumulate = getLong()
			for j in mini(a.finishedMilestone, a.milestones.size()):
				a.milestones[j].finish()
			for j in mini(a.claimedMilestone, a.milestones.size()):
				a.milestones[j].claim()
			achievements.append(a)
		isAchievementUnlocked = getBool()
		if not isAchievementUnlocked:
			achievementUnlockAtLevel = getInt()
			remainTimeToUnlock = getInt()


class AchievementFinishResponse extends InPacket:
	var achievementId := 0
	var claimedMilestone := 0
	var finishedMilestone := 0
	var currentAccumulate := 0.0

	func readData() -> void:
		achievementId = getInt()
		claimedMilestone = getByte()
		finishedMilestone = getByte()
		currentAccumulate = getLong()


class AchievementClaimResponse extends InPacket:
	var status := -1
	var achievementId := 0
	var giftTicket := 0
	var achievementPoint := 0

	func readData() -> void:
		status = getByte()
		achievementId = getInt()
		giftTicket = getInt()
		achievementPoint = getInt()

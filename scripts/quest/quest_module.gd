## QuestModule — ported from src/game/quest/QuestModule.js (+ protocol/QuestRequests.js, QuestResponses.js as inner
## classes; field order is the wire format). Daily quests: list, claim (one at a time, 3 s guard), renew with gems,
## quick finish, weekly progress gifts.
## TODO(GĐ3-5): EventManager.earnToken(rewards) on claim / weekly gift,
##              in-room "quest complete" notification, event token fly (PopupNewUserGiftDaily.getTokenIDByEvent).
class_name QuestModule
extends RootNetworkHandler

const SkinPearlProgress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const DAILY_PEARL_BONUS_REFRESH := 4

static var _instance: QuestModule = null

var data: QuestModuleData = QuestModuleData.getInstance()
var questLayer: Node = null  # QuestLayer
var blockQuestClaimRequest := false
var _daily_pearl_claim_key := ""
var _daily_pearl_claim_amount := 0


static func getInstance() -> QuestModule:
	if _instance == null:
		_instance = QuestModule.new()
	return _instance


func onDisconnect() -> void:
	data.reset()
	blockQuestClaimRequest = false
	_daily_pearl_claim_key = ""
	_daily_pearl_claim_amount = 0


func onGameMessage(id: int, bytes: PackedByteArray) -> bool:
	match id:
		PacketId.QUEST_LIST:
			onQuestListResponse(QuestListResponse.new(bytes))
			return true
		PacketId.QUEST_CLAIM:
			removeTimeout(id)
			blockQuestClaimRequest = false
			onQuestClaimResponse(QuestClaimResponse.new(bytes))
			return true
		PacketId.QUEST_RENEW:
			onQuestRenewResponse(QuestRenewResponse.new(bytes))
			return true
		PacketId.QUEST_WEEKLY:
			onQuestWeeklyResponse(QuestWeeklyResponse.new(bytes))
			return true
		PacketId.QUEST_QUICK_FINISH:
			onQuestQuickFinishResponse(QuestQuickFinishResponse.new(bytes))
			return true
	return false


func setQuestLayer(layer: Node) -> void:
	questLayer = layer


func getQuestLayer() -> Node:
	return questLayer if is_instance_valid(questLayer) else null


# ──────────────────────── Requests ────────────────────────

func sendQuestListRequest() -> void:
	sendPacketId(PacketId.QUEST_LIST)


## only one claim at a time; the guard is released by the answer or after 3 s
func sendQuestClaimResquest(id: int) -> void:
	if blockQuestClaimRequest:
		return
	blockQuestClaimRequest = true
	data.setClaimingQuestId(id)
	var quest := data.getQuest(id)
	_daily_pearl_claim_amount = daily_pearl_reward(quest)
	_daily_pearl_claim_key = _daily_set_key(TimeUtil.now()) if _daily_pearl_claim_amount > 0 else ""
	var request := QuestClaimRequest.new()
	request.id = id
	sendPacket(request)
	addTimeout(PacketId.QUEST_CLAIM, func(): blockQuestClaimRequest = false, 3000)


func sendQuestRenewRequest() -> void:
	sendPacketId(PacketId.QUEST_RENEW)


func sendQuestWeeklyRequest() -> void:
	sendPacketId(PacketId.QUEST_WEEKLY)


## sendQuestQuickFinishRequest(cost, unit): checks the currency first
func sendQuestQuickFinishRequest(cost: int, unit: int) -> void:
	var info := LobbyModule.getInstance().getMyUserInfo()
	match unit:
		ItemConstants.ITEM_ID.GEM:
			if cost > info["ticket"]:
				PopupManager.showPopupOutOfGem()
				return
		ItemConstants.ITEM_ID.GOLD:
			if cost > info["gold"]:
				PopupManager.showPopupOutOfGold()
				return
		ItemConstants.ITEM_ID.MEDAL:
			if cost > info["medal"]:
				PopupManager.showPopupOutOfMedal()
				return
	sendPacketId(PacketId.QUEST_QUICK_FINISH)


# ──────────────────────── Responses ────────────────────────

func onQuestListResponse(response: QuestListResponse) -> void:
	if response.status == QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL:
		data.clearListQuests()
		data.setDataWeekly(response.weekly, response.max1, response.max2)
	data.setTicketForRenew(response.ticket)
	data.setListGift(response.listGift)
	for quest in response.quests:
		data.updateQuest(quest)
		if response.status == QuestConstants.QUEST_LIST_RESPONSE_TYPE.COMPLETED and quest.isFinished():
			NotificationLayer.getInstance().notifyQuestComplete(quest)
	data.sortListQuests()
	data.setQuickFinishCost(response.quickFinishCost, response.quickFinishUnit)
	data.numOfRefresh = response.numOfRefresh
	data.remainOfRefresh = response.remainOfRefresh
	if getQuestLayer():
		questLayer.refresh()
	EventBus.dispatchCustomEvent(QuestConstants.EVENT_UPDATE_REDDOT)


func daily_pearl_reward(quest: Quest) -> int:
	if not OS.is_debug_build() or GC.SERVER_ID != GC.SERVER_SANDBOX:
		return 0
	if not quest or quest.getActionId() != QuestConstants.QUEST_ACTION.FINISH_ALL:
		return 0
	return 2 if _used_quest_refreshes() >= DAILY_PEARL_BONUS_REFRESH else 1


func _used_quest_refreshes() -> int:
	return maxi(0, data.numOfRefresh - data.remainOfRefresh)


func _daily_set_key(unix_time: float) -> String:
	var vn_time := unix_time + 7 * 3600
	var day := floori(vn_time / 86400.0)
	var seconds := fposmod(vn_time, 86400.0)
	# Daily quest sets can also refresh automatically at 00:00, 11:00 and 18:00.
	var window := int(seconds >= 11 * 3600) + int(seconds >= 18 * 3600)
	return "%d/%d/%d" % [day, window, _used_quest_refreshes()]


func onQuestClaimResponse(response: QuestClaimResponse) -> void:
	var pearl_key := _daily_pearl_claim_key
	var pearl_amount := _daily_pearl_claim_amount
	_daily_pearl_claim_key = ""
	_daily_pearl_claim_amount = 0
	if response.result == QuestConstants.CLAIMED_RESULT_CODE.SUCCESS:
		data.setDataWeekly(response.weekly, response.max1, response.max2)
		LobbyModule.getInstance().sendUpdateProfileUserInfo()
		var id := data.getClaimingQuestId()
		var needToUpdateInventory := false
		var quest := data.getQuest(id)
		if pearl_amount > 0:
			SkinPearlProgress.reward_activity("daily_set", [pearl_key], pearl_amount)
		if quest:
			for item in quest.getItems():
				if ItemsManager.getInstance().getItemCategory(item["id"]) == ItemConstants.CATEGORY.OFFER_COUPON:
					needToUpdateInventory = true
					OfferManager.getInstance().onReceiveOfferCoupon(item["id"], float(item.get("amount", 0)))
		if needToUpdateInventory:
			LobbyModule.getInstance().sendUpdateInventory()
		data.removeQuest(id)
		if getQuestLayer():
			questLayer.removeItem(id)
		EventBus.dispatchCustomEvent(QuestConstants.EVENT_UPDATE_REDDOT)
	else:
		showPopupClaimQuestFailed()
	data.setClaimingQuestId(-111)


func onQuestRenewResponse(response: QuestRenewResponse) -> void:
	if response.result == QuestConstants.CLAIMED_RESULT_CODE.SUCCESS:
		sendQuestListRequest()
		# updateUserInfoNewGoldAndTicket(gold, ticket)
		var info := LobbyModule.getInstance().getMyUserInfo()
		info["ticket"] = response.ticket
		EventBus.dispatchCustomEvent(CustomEvent.PROFILE_UPDATED, info)
		LobbyModule.getInstance().callDelegates(&"onUserInfo", info)


func onQuestWeeklyResponse(response: QuestWeeklyResponse) -> void:
	if getQuestLayer():
		questLayer.receiveGift(response.gifts)


func onQuestQuickFinishResponse(response: QuestQuickFinishResponse) -> void:
	if response.isSuccess:
		sendQuestListRequest()
		LobbyModule.getInstance().sendUpdateProfileUserInfo()


## PopupManager.showPopupClaimQuestFailed: OK refreshes the list
func showPopupClaimQuestFailed() -> void:
	PopupManager.showPopupInform("txt_failed_please_check_again", "emo_16.png", true, "popup_claim_quest_failed",
		func(): sendQuestListRequest())


## showQuestLayer: one layer on the current screen (refresh, then zoom in)
func showQuestLayer() -> QuestLayer:
	var scene := PopupManager.getParentForPopup()
	if scene == null or scene.get_node_or_null("quest_layer"):
		return null
	var layer := QuestLayer.new()
	layer.refresh()
	return PopupManager.showLayer(layer, "quest_layer", scene) as QuestLayer


# ──────────────────────── Packets ────────────────────────

class QuestClaimRequest extends OutPacket:
	var id := 0

	func getId() -> int:
		return PacketId.QUEST_CLAIM

	func writeData() -> void:
		putInt(id)


class QuestListResponse extends InPacket:
	var status := -111
	var quests: Array = []
	var listGift: Array = []
	var ticket := 0
	var weekly := 0
	var max1 := 0
	var max2 := 0
	var quickFinishCost := 1
	var quickFinishUnit: int = ItemConstants.ITEM_ID.GEM
	var remainOfRefresh := 0
	var numOfRefresh := 0

	func readData() -> void:
		status = getByte()
		var size := getShort()
		quests = []
		for i in size:
			var quest := Quest.new()
			quest.setType(QuestConstants.QUEST_TYPE.NORMAL)
			quest.setId(getInt())
			quest.setStatus(getByte())
			var action := getInt()
			if action == QuestConstants.QUEST_ACTION.FINISH_ALL:
				quest.setType(QuestConstants.QUEST_TYPE.SPECIAL)
			quest.setActionId(action)
			quest.setItemId(getInt())
			quest.setTotalProcess(getInt())
			quest.setCurrentProcess(getInt())
			var sizeReward := getByte()
			for j in sizeReward:
				var itemID := getInt()
				var itemAmount := getInt()
				if itemAmount > 0:
					quest.addItem({"id": itemID, "amount": itemAmount})
			quests.append(quest)
		size = getByte()
		for i in size:
			var id := getInt()
			for quest in quests:
				if quest and quest.getId() == id:
					quest.setType(QuestConstants.QUEST_TYPE.SPECIAL)
		ticket = getInt()
		if SystemModule.isOn("QUEST_WEEKLY") and status == QuestConstants.QUEST_LIST_RESPONSE_TYPE.FULL:
			weekly = getInt()
			max1 = getInt()
			max2 = getInt()
		var nGift := getByte()
		for i in nGift:
			var gid := getInt()
			listGift.append({"id": gid, "amount": getInt()})
		quickFinishCost = getInt()
		quickFinishUnit = getInt()
		remainOfRefresh = getByte()
		numOfRefresh = getByte()
		remainOfRefresh = numOfRefresh - remainOfRefresh


class QuestClaimResponse extends InPacket:
	var result := -111
	var weekly := 0
	var max1 := 0
	var max2 := 0
	var tokenId := 0
	var tokenAmount := 0

	func readData() -> void:
		result = getByte()
		weekly = getInt()
		max1 = getInt()
		max2 = getInt()
		tokenId = getShort()
		tokenAmount = getInt()


class QuestRenewResponse extends InPacket:
	var result := -111
	var ticket := 0

	func readData() -> void:
		result = getByte()
		ticket = getInt()


class QuestWeeklyResponse extends InPacket:
	var gifts: Array = []  # {"itemID", "itemAmount"}

	func readData() -> void:
		var giftCnt := getByte()
		gifts = []
		for i in giftCnt:
			var itemID := getInt()
			var itemAmount := getInt()
			if itemAmount > 0:
				gifts.append({"itemID": itemID, "itemAmount": itemAmount})


class QuestQuickFinishResponse extends InPacket:
	var isSuccess := false

	func readData() -> void:
		isSuccess = getBool()

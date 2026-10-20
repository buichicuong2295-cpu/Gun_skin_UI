## MailModule — ported from src/game/mail/MailModule.js (+ network/MailNetworkProtocol.js as inner classes;
## field order is the wire format). Inbox list / claim / claim all, hot news + changelog (NEWS_INFO).
## Lobby red dot: MailConstants.EVENT_REFRESH_RED_DOT (LobbyScene.refreshReddotInbox listens).
class_name MailModule
extends RootNetworkHandler

static var _instance: MailModule = null

var _data: MailData = MailData.getInstance()
var _inboxLayer: Node = null  # MailPopup
var _callbackGetInbox: Callable = Callable()
var _callbackClaimInbox: Callable = Callable()


static func getInstance() -> MailModule:
	if _instance == null:
		_instance = MailModule.new()
	return _instance


func onDisconnect() -> void:
	_data.reset()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.MAIL_LIST:
			onGetMailsResponse(GetMailResponse.new(data))
			return true
		PacketId.MAIL_CLAIM:
			onMailClaimResponse(MailClaimResponse.new(data))
			return true
		PacketId.MAIL_CLAIM_ALL:
			onMailClaimAllResponse(MailClaimAllResponse.new(data))
			return true
		PacketId.NEWS_INFO:
			onNewsInfoResponse(NewsInfoResponse.new(data))
			return true
	return false


# ──────────────────────── Requests ────────────────────────

func sendGetMailsRequest(callback: Callable = Callable()) -> void:
	sendPacketId(PacketId.MAIL_LIST)
	_callbackGetInbox = callback


func sendClaimMailRequest(id: int, callback: Callable = Callable()) -> void:
	var request := ClaimMailRequest.new()
	request.inboxId = id
	sendPacket(request)
	_callbackClaimInbox = callback


func sendClaimAll() -> void:
	sendPacketId(PacketId.MAIL_CLAIM_ALL)


func sendNewsEnterRequest(id: int) -> void:
	var request := NewsEnterRequest.new()
	request.newsId = id
	sendPacket(request)


# ──────────────────────── Responses ────────────────────────

func onGetMailsResponse(response: GetMailResponse) -> void:
	if response.isAppend:
		_data.appendListItems(response.listItems)
	else:
		_data.clearListItems()
		_data.setListItems(response.listItems)
	refreshInboxLayer()
	refreshRedDotMenu()
	if _callbackGetInbox.is_valid():
		var cb := _callbackGetInbox
		_callbackGetInbox = Callable()
		cb.call()


func onMailClaimAllResponse(response: MailClaimAllResponse) -> void:
	if response.returnCode == 1:
		var objects := []
		for id in response.ids:
			var object := _data.getItem(id)
			if object:
				objects.append(object)
			_data.removeItem(id)
		LobbyModule.getInstance().sendUpdateProfileUserInfo()
		LobbyModule.getInstance().sendUpdateInventory()
		refreshInboxLayer()
		refreshRedDotMenu()
		showEffectClaimGift(objects, true)
	else:
		# TODO(GĐ3): SystemModule.notifyBot(TEXT_CONSTANT.getErrorText(returnCode))
		PopupManager.showPopupSomethingWentWrong(response.returnCode)


func onMailClaimResponse(response: MailClaimResponse) -> void:
	var result := response.result
	if result != MailConstants.RETURN_CODE.SUCCESS and result != MailConstants.RETURN_CODE.OUT_OF_DATE:
		# LobbyScene.showPopupCanNotClaimReward
		PopupManager.showPopupInform("inbox_can_not_claim_reward", "emo_9.png", true, "popup_can_not_claim_reward")
		return
	if result == MailConstants.RETURN_CODE.OUT_OF_DATE:
		PopupManager.showPopupInform("txt_event_ended", "emo_6.png")
	EventBus.dispatchCustomEvent(CustomEvent.ON_CLAIM_INBOX_GIFT, response.id)
	_data.removeItem(response.id)
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	LobbyModule.getInstance().sendUpdateInventory()
	refreshInboxLayer()
	refreshRedDotMenu()
	if _callbackClaimInbox.is_valid():
		var cb := _callbackClaimInbox
		_callbackClaimInbox = Callable()
		cb.call()


func onNewsInfoResponse(response: NewsInfoResponse) -> void:
	_data.clearListHotNews()
	_data.setListHotNews(response.newsList)
	_data.clearListChangelog()
	_data.setListChangelog(response.changelogList)
	refreshInboxLayer()
	refreshRedDotMenu()


# ──────────────────────── View ────────────────────────

func setMailPopup(value: Node) -> void:
	_inboxLayer = value


func getMailPopup() -> Node:
	return _inboxLayer if is_instance_valid(_inboxLayer) else null


func refreshInboxLayer() -> void:
	if getMailPopup():
		_inboxLayer._refresh()


func refreshRedDotMenu() -> void:
	EventBus.dispatchCustomEvent(MailConstants.EVENT_REFRESH_RED_DOT, _data.hasReddot())


func removeAuthorizeMessage() -> void:
	_data.removeItemByType(MailConstants.TYPE.AUTHORIZE)
	refreshInboxLayer()
	refreshRedDotMenu()


func removeItemById(id: int) -> void:
	_data.removeItem(id)
	refreshInboxLayer()
	refreshRedDotMenu()


## showEffectClaimGift(objects, hidePopup): rewards of the claimed mails merged by id (RewardItemMap) -> InboxRewardLayer
func showEffectClaimGift(objects: Array, hidePopup: bool) -> void:
	var amounts := {}
	var order := []
	for object in objects:
		if object and object.hasReward():
			for reward in object.getRewards():
				var id: int = reward["id"]
				if MailConstants.IGNORE_REWARD_IDS.has(id):
					continue
				if not amounts.has(id):
					order.append(id)
					amounts[id] = 0.0
				amounts[id] += reward["amount"]
	var items := []
	for id in order:
		items.append({"id": id, "amount": amounts[id]})
	InboxRewardLayer.showLayer(items)
	if getMailPopup() and hidePopup:
		_inboxLayer.hide_popup()


## MailModule.showPopup(): one MailPopup on the running scene
static func showPopup() -> MailPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("MailPopup"):
		return null
	return PopupManager.showLayer(MailPopup.new(), "MailPopup", parent) as MailPopup


func showChangelogPopup(callback: Callable = Callable()) -> void:
	ChangelogPopup.showPopup(callback)


# ──────────────────────── Packets (MailNetworkProtocol.js) ────────────────────────

class ClaimMailRequest extends OutPacket:
	var inboxId := 0

	func getId() -> int:
		return PacketId.MAIL_CLAIM

	func writeData() -> void:
		putInt(inboxId)


class NewsEnterRequest extends OutPacket:
	var newsId := 0

	func getId() -> int:
		return PacketId.NEWS_ENTER

	func writeData() -> void:
		putInt(newsId)


class GetMailResponse extends InPacket:
	var isAppend := false
	var listItems: Array = []

	func readData() -> void:
		isAppend = getBool()
		listItems = []
		var nItem := getShort()
		for i in nItem:
			var item := MailObject.new()
			item.setID(getInt())
			item.setSenderID(getInt())
			item.setSenderName(getString())
			item.setSenderAvatar(getString())
			item.setSendTime(getInt())
			item.setMailType(getShort())
			item.setExpireTime(getInt())
			item.setMessage(getString())
			item.setURL(getString())
			item.setRewards(readGiftsInfo())
			listItems.append(item)

	## fr.InPacket.readGiftsInfo: byte count, then (int id, int amount)
	func readGiftsInfo() -> Array:
		var array := []
		var length := getByte()
		for i in length:
			var id := getInt()
			array.append({"id": id, "amount": getInt()})
		return array


class MailClaimResponse extends InPacket:
	var result := 0
	var id := 0

	func readData() -> void:
		result = getByte()
		id = getInt()


class MailClaimAllResponse extends InPacket:
	var returnCode := 0
	var ids: Array = []

	func readData() -> void:
		ids = []
		returnCode = getByte()
		var nMails := getInt()
		for i in nMails:
			ids.append(getInt())


class NewsInfoResponse extends InPacket:
	var newsList: Array = []
	var changelogList: Array = []

	func readData() -> void:
		var newsCount := getShort()
		for i in newsCount:
			var news := NewsObject.new()
			news.id = getInt()
			news.startTime = getInt()
			news.title = getString()
			news.description = getString()
			news.externalLink = getString()
			news.type = getString()
			if news.type == "CHANGELOG":
				news.isChangelog = true
				changelogList.append(news)
			else:
				newsList.append(news)

## FriendModule — ported from src/game/friend/FriendModule.js (+ cmd/FriendRequests.js, cmd/FriendResponse.js as inner
## classes; field order = wire format). Friends list (send free gold / heart / ring, take gifts), friend requests
## (search by id, add, accept, deny), delete, messages, notifies (request, accepted, deleted, gift).
## The open friend windows register themselves (setGuiFriendListLayer ...) and get refreshed from here.
## Notices go to the notification layer (NotifyUtil: game.getNotificationLayer().notify).
## TODO(GĐ4): Facebook invite layer (GuiFriendInviteLayer), RankingNewModule.addUserInfo, clear-friends suggestion popup.
class_name FriendModule
extends RootNetworkHandler

## FRIEND_ACTION
const ACTION_ADD_FRIEND := 1
const ACTION_ACCEPT_FRIEND := 2
const ACTION_DENY_FRIEND := 3
const ACTION_DELETE_FRIEND := 4
const ACTION_GIFT_SEND := 6

## FRIEND_SEND_GIFT_RESPONSE
const SEND_GIFT_NONE := 0
const SEND_GIFT_SUCCESS := 1
const SEND_GIFT_FAILED := -1
const SEND_GIFT_FULL_TODAY := -2
const SEND_GIFT_FULL_FOR_THIS_FRIEND := -3
const SEND_GIFT_ITEM_NOT_FOUND := -4

## FRIEND_TAKE_GIFT_RESPONSE
const TAKE_GIFT_SUCCESS := 1
const TAKE_GIFT_FAILED := -1
const TAKE_GIFT_FULL_TODAY := -2
const TAKE_GIFT_NOT_FOUND := -3

## FRIEND_GIFT_ID
const GIFT_FREE_GOLD := -2
const GIFT_HEART := 2
const GIFT_RING := 3

## lobby red dots (friend requests / gifts) changed
const EVENT_REFRESH_RED_DOT := "FRIEND_REFRESH_RED_DOT"

static var _instance: FriendModule = null

var data: DataFriendModule = null
var guiFriendListLayer = null  # GuiFriendListLayer
var guiFriendInfoLayer = null  # GuiFriendInfoLayer
var guiFriendRequestsLayer = null  # GuiFriendRequestsLayer
var guiSendMessage = null  # GuiSendMessage
var _canSendGetFriendList := true
var _callbacks := {}


static func getInstance() -> FriendModule:
	if _instance == null:
		_instance = FriendModule.new()
	return _instance


func _init() -> void:
	data = DataFriendModule.getInstance()


func reset() -> void:
	_canSendGetFriendList = true
	data.reset()


func onDisconnect() -> void:
	reset()


func onGameMessage(id: int, bytes: PackedByteArray) -> bool:
	match id:
		PacketId.FRIEND_GET_FRIEND_LIST:
			onGetFriendListResponse(GetFriendListResponse.new(bytes))
		PacketId.FRIEND_ACTION:
			onFriendActionResponse(FriendActionResponse.new(bytes))
		PacketId.FRIEND_MESSAGE:
			onFriendMessageResponse(ResultResponse.new(bytes).result)
		PacketId.FRIEND_SEARCH:
			onFriendSearchResponse(FriendSearchResponse.new(bytes))
		PacketId.FRIEND_SEND_GIFT:
			onFriendGiveGiftResponse(FriendGiveGiftResponse.new(bytes))
		PacketId.FRIEND_TAKE_GIFT:
			onFriendTakeGiftResponse(FriendTakeGiftResponse.new(bytes))
		PacketId.FRIEND_INVITATION_LIST:
			onGetFriendRequestsResponse(GetFriendRequestsResponse.new(bytes))
		PacketId.FRIEND_CONSTANTS:
			onFriendConstantsResponse(FriendConstantsResponse.new(bytes))
		PacketId.FRIEND_NOTIFY:
			onFriendNotifyResponse(FriendNotifyResponse.new(bytes))
		PacketId.FRIEND_GET_FRIEND_INFO:
			onGetFriendInfoResponse(GetFriendInfoResponse.new(bytes))
		PacketId.FRIEND_FACEBOOK_INVITE, PacketId.FRIEND_FACEBOOK_EXCLUSION:
			pass  # TODO(GĐ4): Facebook invite
		PacketId.FRIEND_CLEAR_SUGGESTION:
			data.setSuggestClearFriendMessage(StringResponse.new(bytes).message)
		_:
			return false
	return true


# ──────────────────────── Requests ────────────────────────

## only once after login (the list then follows the notifies)
func sendGetFriendListRequest(callback: Callable = Callable()) -> void:
	if not _canSendGetFriendList:
		return
	_canSendGetFriendList = false
	sendPacketId(PacketId.FRIEND_GET_FRIEND_LIST)
	_callbacks[PacketId.FRIEND_GET_FRIEND_LIST] = callback


func sendFriendActionRequest(action: int, id: int, callback: Callable = Callable()) -> void:
	var req := FriendActionRequest.new()
	req.action = action
	req.id = id
	sendPacket(req)
	_callbacks[PacketId.FRIEND_ACTION] = callback


func sendAddFriendRequest(id: int, callback: Callable = Callable()) -> void:
	sendFriendActionRequest(ACTION_ADD_FRIEND, id, callback)


func sendDeleteFriendRequest(id: int, callback: Callable = Callable()) -> void:
	sendFriendActionRequest(ACTION_DELETE_FRIEND, id, callback)


func sendAcceptFriendRequest(id: int, callback: Callable = Callable()) -> void:
	sendFriendActionRequest(ACTION_ACCEPT_FRIEND, id, callback)


func sendDenyFriendRequest(id: int, callback: Callable = Callable()) -> void:
	sendFriendActionRequest(ACTION_DENY_FRIEND, id, callback)


func sendFriendMessageRequest(id: int, message: String, callback: Callable = Callable()) -> void:
	var req := FriendMessageRequest.new()
	req.id = id
	req.message = message
	sendPacket(req)
	_callbacks[PacketId.FRIEND_MESSAGE] = callback


func sendFriendSearchRequest(keyword: String, callback: Callable = Callable()) -> void:
	var req := StringRequest.new(PacketId.FRIEND_SEARCH, keyword)
	sendPacket(req)
	_callbacks[PacketId.FRIEND_SEARCH] = callback


func sendFriendGiveGiftRequest(id: int, itemId: int, callback: Callable = Callable()) -> void:
	var req := IntsRequest.new(PacketId.FRIEND_SEND_GIFT, [id, itemId])
	sendPacket(req)
	_callbacks[PacketId.FRIEND_SEND_GIFT] = callback


func sendFriendTakeGiftRequest(id: int, callback: Callable = Callable()) -> void:
	sendPacket(IntsRequest.new(PacketId.FRIEND_TAKE_GIFT, [id]))
	_callbacks[PacketId.FRIEND_TAKE_GIFT] = callback


func sendGetFriendRequestsRequest(callback: Callable = Callable()) -> void:
	sendPacketId(PacketId.FRIEND_INVITATION_LIST)
	_callbacks[PacketId.FRIEND_INVITATION_LIST] = callback


func sendGetFriendInfoRequest(id: int, callback: Callable = Callable()) -> void:
	sendPacket(IntsRequest.new(PacketId.FRIEND_GET_FRIEND_INFO, [id]))
	_callbacks[PacketId.FRIEND_GET_FRIEND_INFO] = callback


func sendFriendClearRequest() -> void:
	sendPacketId(PacketId.FRIEND_CLEAR_SUGGESTION)


func _doCallback(cmd: int) -> void:
	var cb: Callable = _callbacks.get(cmd, Callable())
	_callbacks.erase(cmd)
	if cb.is_valid():
		cb.call()


static func _notify(key: String, useKey: bool = true) -> void:
	NotifyUtil.notify(Localization.text(key) if useKey else key)


static func _messageBox(key: String) -> void:
	PopupManager.showPopupInform(Localization.text(key), "", false, "friend_message_box")


# ──────────────────────── Responses ────────────────────────

func onGetFriendListResponse(r: GetFriendListResponse) -> void:
	if r.totalFriend > 0:
		data.clearListFriends()
	for f in r.listFriends:
		data.addFriend(f)
	refreshGuiFriendList()
	refreshReddots()
	_doCallback(PacketId.FRIEND_GET_FRIEND_LIST)


func onFriendActionResponse(r: FriendActionResponse) -> void:
	match r.action:
		ACTION_ADD_FRIEND:
			onAddFriendResponse(r.result, r.id)
		ACTION_ACCEPT_FRIEND:
			onAcceptFriendResponse(r.result, r.id)
		ACTION_DENY_FRIEND:
			onDenyFriendResponse(r.result, r.id)
		ACTION_DELETE_FRIEND:
			onDeleteFriendResponse(r.result, r.id)
	_doCallback(PacketId.FRIEND_ACTION)


## a request (or, when they asked me first, a new friend)
func onAddFriendResponse(result: int, id: int) -> void:
	match result:
		1:
			data.setCurrentRewardRequests(data.getCurrentRewardRequests() + 1)
			var reward := data.getRewardPerRequest()
			if data.getCurrentRewardRequests() <= data.getMaxRewardRequests() and reward > 0:
				_notify(Localization.text("txt_send_add_friend_request_success_with_reward").replace("@reward@", str(reward)), false)
			else:
				_notify("txt_send_add_friend_request_success_without_reward")
			data.removeSearchedFriend(id)
			refreshGuiFriendRequests()
		2:
			_notify("txt_add_friend_success")
			data.removeSearchedFriend(id)
			sendGetFriendInfoRequest(id)
			_addFriendFromRequest(id)
			refreshGuiFriendList()
			refreshGuiFriendRequests()
			refreshReddots()
		-1:
			data.removeSearchedFriend(id)
			refreshGuiFriendRequests()
			_notify("txt_failed_please_check_again")
		-2:
			data.removeSearchedFriend(id)
			refreshGuiFriendRequests()
			_notify("txt_friend_existed" if data.hasFriend(id) else "txt_add_friend_invited")
		-3:
			_notify("txt_friend_full")
		-5:
			_notify("txt_your_friend_full_request")
		-6:
			_notify("txt_your_friend_full_friends")


## the request becomes a friend (name / avatar until FRIEND_GET_FRIEND_INFO)
func _addFriendFromRequest(id: int) -> void:
	var request := data.getRequest(id)
	var friend := DataFriendModule.FriendInfo.new()
	friend.setId(id)
	friend.setName(request.getName() if request else "")
	friend.setAvatar(request.getAvatar() if request else "")
	data.addFriend(friend)
	data.removeRequest(id)


func onAcceptFriendResponse(result: int, id: int) -> void:
	match result:
		1:
			_addFriendFromRequest(id)
			sendGetFriendInfoRequest(id)
			refreshGuiFriendRequests()
			refreshGuiFriendList()
			refreshReddots()
			_notify("txt_add_friend_success")
		-1:
			_notify("txt_failed_please_check_again")
		-2:
			data.removeRequest(id)
			refreshGuiFriendRequests()
			refreshGuiFriendList()
			refreshReddots()
			_notify("txt_friend_existed")
		-3:
			_notify("txt_friend_full")
		-4:
			data.removeRequest(id)
			refreshGuiFriendRequests()
			refreshReddots()
			_notify("txt_friend_not_found")
		-6:
			_notify("txt_your_friend_full_friends")


func onDenyFriendResponse(result: int, id: int) -> void:
	match result:
		1, -4:
			data.removeRequest(id)
			refreshGuiFriendRequests()
			refreshReddots()
			_notify("txt_deny_friend_success" if result == 1 else "txt_friend_not_found")
		-1:
			_notify("txt_failed_please_check_again")


func onDeleteFriendResponse(result: int, id: int) -> void:
	match result:
		1, -4:
			data.removeFriend(id)
			refreshGuiFriendList()
			refreshReddots()
			if guiFriendInfoLayer and is_instance_valid(guiFriendInfoLayer) and guiFriendInfoLayer.getId() == id:
				hideGuiFriendInfo()
			_notify("txt_delete_friend_success" if result == 1 else "txt_friend_not_found")
		-1:
			_notify("txt_failed_please_check_again")


func onFriendMessageResponse(result: int) -> void:
	match result:
		-1:
			_messageBox("txt_wrong_id")
		1:
			hideGuiSendMessage()
			_notify("txt_send_message_success")
	_doCallback(PacketId.FRIEND_MESSAGE)


## the found user (not me, not already a friend) shows in the add-friend window
func onFriendSearchResponse(r: FriendSearchResponse) -> void:
	# the ranking table asked (a player's detail)
	var ranking := RankingNewLayer.getCurrent()
	if ranking:
		ranking.userInfoResponse(r)
		_doCallback(PacketId.FRIEND_SEARCH)
		return
	var myId := int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	match r.result:
		1:
			data.clearListSearchedFriends()
			for f in r.listSearchedFriends:
				if f.getId() != myId and not f.isFriend():
					data.addSearchedFriend(f)
			var first: DataFriendModule.FriendSearch = r.listSearchedFriends[0]
			if first.getId() == myId:
				_notify("txt_this_is_your_name")
			elif first.isFriend():
				_notify("txt_friend_existed")
			else:
				refreshGuiFriendRequests()
		-1, -2:
			_notify("txt_friend_not_found")
	_doCallback(PacketId.FRIEND_SEARCH)


func onFriendGiveGiftResponse(r: FriendGiveGiftResponse) -> void:
	match r.result:
		SEND_GIFT_SUCCESS:
			var friend := data.getFriend(r.friendId)
			if friend:
				if r.freeGoldCnt >= 0:
					friend.setFreeGoldCnt(r.freeGoldCnt)
				if r.giftCnt >= 0:
					friend.setGiftCnt(r.giftCnt)
			refreshFriend(r.friendId)
			if friend == null:
				return
			if not friend.canSendGift():
				hideGuiFriendGift()
			match r.itemId:
				GIFT_FREE_GOLD:
					runActionGiftSent(r.friendId, r.goldSent)
				GIFT_HEART, GIFT_RING:
					LobbyModule.getInstance().sendUpdateProfileUserInfo()
					LobbyModule.getInstance().sendUpdateInventory()
					runActionGiftItemSent(r.itemId)
					refreshGuiFriendGift()
					var cfg := ItemsManager.getInstance().getItemConfig(r.itemId)
					var itemName := cfg.getName() if cfg else ""
					_notify(Localization.text("txt_you_just_sent_gift").replace("@name@", MeowUtils.sortenString(friend.getName(), 12)) \
						.replace("@nGifts@", "1").replace("@item@", itemName), false)
		SEND_GIFT_FAILED:
			_notify("txt_player_cant_receive_anymore")
		SEND_GIFT_FULL_TODAY:
			_notify("txt_friend_gift_full_for_today")
		SEND_GIFT_FULL_FOR_THIS_FRIEND:
			_notify("txt_friend_gift_full_for_this_friend")
			refreshFriend(r.friendId)
		SEND_GIFT_ITEM_NOT_FOUND:
			_messageBox("txt_item_not_found")
	_doCallback(PacketId.FRIEND_SEND_GIFT)


func onFriendTakeGiftResponse(r: FriendTakeGiftResponse) -> void:
	var friend := data.getFriend(r.friendId)
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["gold"] = r.goldTotal
	EventBus.dispatchCustomEvent(CustomEvent.PROFILE_UPDATED, me)
	LobbyModule.getInstance().callDelegates(&"onUserInfo", me)
	match r.result:
		TAKE_GIFT_SUCCESS:
			if friend:
				friend.setToMeGiftCnt(0)
			runActionGiftReceived(r.friendId, r.goldReceived)
			refreshFriend(r.friendId)
			refreshReddots()
		TAKE_GIFT_FAILED:
			_messageBox("txt_failed_please_check_again")
		TAKE_GIFT_FULL_TODAY:
			_notify("txt_friend_take_gift_full_today")
		TAKE_GIFT_NOT_FOUND:
			if friend:
				friend.resetToMeGiftCnt()
			refreshFriend(r.friendId)
	_doCallback(PacketId.FRIEND_TAKE_GIFT)


func onGetFriendRequestsResponse(r: GetFriendRequestsResponse) -> void:
	data.clearListRequests()
	for req in r.listRequests:
		data.addRequest(req)
	refreshGuiFriendRequests()
	refreshReddots()
	_doCallback(PacketId.FRIEND_INVITATION_LIST)


func onFriendConstantsResponse(r: FriendConstantsResponse) -> void:
	data.setMaxFreeGoldCntPerFriend(r.freeGoldPerUser)
	data.setMaxGiftCntPerFriend(r.giftPerUser)
	data.setMaxGiftCntPerDay(r.totalGiftDaily)
	data.setMaxFacebookInvite(r.fbInviteCnt)
	data.setFacebookGoldPerFriend(r.fbGoldPerUser)
	data.setMaxFriends(r.maxFriends)
	data.setMaxRequests(r.maxInvitations)
	data.setMaxRewardRequests(r.maxRewardRequests)
	data.setCurrentRewardRequests(r.currentRewardRequests)
	data.setRewardPerRequest(r.rewardPerRequest)


func onFriendNotifyResponse(r: FriendNotifyResponse) -> void:
	match r.action:
		ACTION_ADD_FRIEND:
			sendGetFriendRequestsRequest()
		ACTION_ACCEPT_FRIEND:
			var friend := DataFriendModule.FriendInfo.new()
			friend.setId(r.friendId)
			data.addFriend(friend)
			refreshGuiFriendList()
			sendGetFriendInfoRequest(r.friendId)
		ACTION_DELETE_FRIEND:
			data.removeFriend(r.friendId)
			refreshGuiFriendList()
			refreshReddots()
			if guiFriendInfoLayer and is_instance_valid(guiFriendInfoLayer) and guiFriendInfoLayer.getId() == r.friendId:
				hideGuiFriendInfo()
		ACTION_GIFT_SEND:
			var friend := data.getFriend(r.friendId)
			if friend:
				friend.setToMeGiftCnt(r.giftCnt)
				refreshFriend(friend.getId())
				refreshReddots()


func onGetFriendInfoResponse(r: GetFriendInfoResponse) -> void:
	if r.result != 1:
		return
	var id := r.friend.getId()
	if data.hasFriend(id):
		data.updateFriend(r.friend)
		refreshFriend(id)
	if data.hasRequest(id):
		data.updateRequest(r.friend)
		refreshGuiFriendRequests()
	if _valid(guiFriendInfoLayer) and guiFriendInfoLayer.getId() == id:
		guiFriendInfoLayer.refresh(id)
	refreshReddots()
	_doCallback(PacketId.FRIEND_GET_FRIEND_INFO)


# ──────────────────────── Views ────────────────────────

func getData() -> DataFriendModule:
	return data


func getFriend(id: int) -> DataFriendModule.FriendInfo:
	return data.getFriend(id)


static func _valid(o) -> bool:
	return o != null and is_instance_valid(o)


func refreshGuiFriendList() -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.refresh()


func refreshFriend(id: int) -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.refreshFriend(id)
	if _valid(guiFriendInfoLayer) and guiFriendInfoLayer.getId() == id:
		guiFriendInfoLayer.refresh(id)


func refreshGuiFriendRequests() -> void:
	if _valid(guiFriendRequestsLayer):
		guiFriendRequestsLayer.refresh()


func refreshGuiFriendGift() -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.guiFriendGift.refresh()


## the list's request badge and the lobby's red dots
func refreshReddots() -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.refreshReddots()
	EventBus.dispatchCustomEvent(EVENT_REFRESH_RED_DOT)


## lobby red dot: friend requests or gifts waiting
func hasRedDot() -> bool:
	return data.getNumberOfRequests() > 0 or data.getTotalGift() > 0


func showGuiFriendGiftInFriendList(friendId: int) -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.showGuiFriendGift(friendId)


func showGuiFriendInfoInFriendList(friendId: int) -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.showGuiFriendInfo(friendId)


func hideGuiFriendInfo() -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.hideGuiFriendInfo()
	elif _valid(guiFriendInfoLayer):
		guiFriendInfoLayer.runActionDisappear()


func showGuiSendMessage(id: int = -1) -> void:
	if _valid(guiSendMessage):
		guiSendMessage.queue_free()
	guiSendMessage = GuiSendMessage.new()
	if id >= 0:
		guiSendMessage.setId(id)
	PopupManager.showLayer(guiSendMessage, "GuiSendMessage")


func hideGuiSendMessage() -> void:
	if _valid(guiSendMessage):
		guiSendMessage.runActionDisappear()


func hideGuiFriendGift() -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.hideGuiFriendGift()


func runActionGiftSent(friendId: int, goldSent: int) -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.runActionGiftSent(friendId, goldSent)


func runActionGiftReceived(friendId: int, goldReceived: int) -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.runActionGiftReceived(friendId, goldReceived)


func runActionGiftItemSent(itemId: int) -> void:
	if _valid(guiFriendListLayer):
		guiFriendListLayer.runActionGiftItemSent(itemId)


func setGuiFriendListLayer(l) -> void: guiFriendListLayer = l
func setGuiFriendInfoLayer(l) -> void: guiFriendInfoLayer = l
func setGuiFriendRequestsLayer(l) -> void: guiFriendRequestsLayer = l
func setGuiSendMessage(l) -> void: guiSendMessage = l
func getGuiFriendListLayer(): return guiFriendListLayer if _valid(guiFriendListLayer) else null


## showFriendLayer(scene, z, questAction): the friends list (one per scene)
func showFriendLayer(parent: Node = null, z: int = 0, questAction: int = 0) -> GuiFriendListLayer:
	parent = parent if parent else PopupManager.getParentForPopup()
	if parent == null:
		return null
	var layer := parent.get_node_or_null("GuiFriendListLayer") as GuiFriendListLayer
	if layer == null:
		layer = GuiFriendListLayer.new()
		layer.z_index = z
		layer.name = "GuiFriendListLayer"
		parent.add_child(layer)
	layer.setQuestAction(questAction)
	layer.refresh()
	layer.show_popup()
	return layer


## the add-friend window (search by id + requests to me)
func showAddFriendLayer(parent: Node = null) -> void:
	parent = parent if parent else PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("AddFriendLayer"):
		return
	var layer := GuiFriendRequestsLayer.new()
	layer.name = "AddFriendLayer"
	parent.add_child(layer)
	layer.refresh()
	layer.show_popup()


# ──────────────────────── Packets ────────────────────────

class FriendActionRequest extends OutPacket:
	var action := 0
	var id := 0

	func getId() -> int:
		return PacketId.FRIEND_ACTION

	func writeData() -> void:
		putByte(action)
		putInt(id)


class FriendMessageRequest extends OutPacket:
	var id := 0
	var message := ""

	func getId() -> int:
		return PacketId.FRIEND_MESSAGE

	func writeData() -> void:
		putInt(id)
		putString(message)


class StringRequest extends OutPacket:
	var _cmd := 0
	var _s := ""

	func _init(cmd: int, s: String) -> void:
		super(cmd)
		_cmd = cmd
		_s = s

	func getId() -> int:
		return _cmd

	func writeData() -> void:
		putString(_s)


class IntsRequest extends OutPacket:
	var _cmd := 0
	var _values: Array = []

	func _init(cmd: int, values: Array) -> void:
		super(cmd)
		_cmd = cmd
		_values = values

	func getId() -> int:
		return _cmd

	func writeData() -> void:
		for v in _values:
			putInt(v)


## readFriendInfo(inPacket, hasOnlineStatus)
static func readFriendInfo(p: InPacket, hasOnlineStatus: bool) -> DataFriendModule.FriendInfo:
	var f := DataFriendModule.FriendInfo.new()
	f.setId(p.getInt())
	f.setName(p.getString())
	f.setAvatar(p.getString())
	f.setLevel(p.getInt())
	f.setGold(p.getDouble())
	f.setGems(p.getInt())
	f.setHudId(p.getInt())
	f.setToMeGiftCnt(p.getByte())
	f.setFreeGoldCnt(p.getByte())
	f.setGiftCnt(p.getByte())
	f.setCountry(p.getShort())
	f.setStreak(p.getInt())
	if hasOnlineStatus:
		f.setIsOnline(p.getBool())
		f.setLastOnline(p.getInt())
	return f


class GetFriendListResponse extends InPacket:
	var listFriends: Array = []
	var totalFriend := -111

	func readData() -> void:
		var page := getByte()
		totalFriend = getShort() if page == 0 else 0
		var n := getShort()
		for i in n:
			listFriends.append(FriendModule.readFriendInfo(self, false))


class FriendActionResponse extends InPacket:
	var action := 0
	var result := 0
	var id := 0

	func readData() -> void:
		action = getByte()
		result = getByte()
		id = getInt()


class ResultResponse extends InPacket:
	var result := 0

	func readData() -> void:
		result = getByte()


class StringResponse extends InPacket:
	var message := ""

	func readData() -> void:
		message = getString()


class FriendSearchResponse extends InPacket:
	var result := -111
	var listSearchedFriends: Array = []

	func readData() -> void:
		result = getByte()
		if result != 1:
			return
		var f := DataFriendModule.FriendSearch.new()
		f.setName(getString())
		f.setId(getInt())
		f.setAvatar(getString())
		f.setIsFriend(getBool())
		f.setHudId(getInt())
		f.setLevel(getInt())
		f.setCountry(getShort())
		listSearchedFriends.append(f)


class FriendGiveGiftResponse extends InPacket:
	var result := -111
	var friendId := -111
	var itemId := -111
	var freeGoldCnt := -111
	var giftCnt := -111
	var dailyCnt := -111
	var goldSent := -111

	func readData() -> void:
		result = getByte()
		friendId = getInt()
		itemId = getInt()
		if itemId == FriendModule.GIFT_FREE_GOLD:
			freeGoldCnt = getByte()
		else:
			giftCnt = getByte()
		dailyCnt = getShort()
		goldSent = getInt()


class FriendTakeGiftResponse extends InPacket:
	var result := 0
	var friendId := 0
	var goldReceived := 0
	var goldTotal := 0.0
	var toMeGiftCnt := 0

	func readData() -> void:
		result = getByte()
		friendId = getInt()
		goldReceived = getInt()
		goldTotal = getDouble()
		toMeGiftCnt = getByte()


class GetFriendRequestsResponse extends InPacket:
	var listRequests: Array = []

	func readData() -> void:
		var n := getShort()
		for i in n:
			var r := DataFriendModule.FriendRequest.new()
			r.setId(getInt())
			r.setName(getString())
			r.setAvatar(getString())
			r.setHudId(getInt())
			listRequests.append(r)


class FriendConstantsResponse extends InPacket:
	var toMeGiftCnt := 0
	var freeGoldPerUser := 0
	var giftPerUser := 0
	var totalGiftDaily := 0
	var fbInviteCnt := 0
	var fbGoldPerUser := 0
	var maxFriends := 0
	var maxInvitations := 0
	var currentRewardRequests := 0
	var maxRewardRequests := 0
	var rewardPerRequest := 0

	func readData() -> void:
		toMeGiftCnt = getShort()
		freeGoldPerUser = getByte()
		giftPerUser = getByte()
		totalGiftDaily = getShort()
		fbInviteCnt = getByte()
		fbGoldPerUser = getShort()
		maxFriends = getShort()
		maxInvitations = getShort()
		currentRewardRequests = getShort()
		maxRewardRequests = getShort()
		rewardPerRequest = getShort()


class FriendNotifyResponse extends InPacket:
	var action := 0
	var friendId := 0
	var giftCnt := -111
	var totalGiftCnt := -111

	func readData() -> void:
		action = getByte()
		friendId = getInt()
		if action == FriendModule.ACTION_GIFT_SEND:
			giftCnt = getByte()
			totalGiftCnt = getInt()


class GetFriendInfoResponse extends InPacket:
	var result := -111
	var friend: DataFriendModule.FriendInfo = null

	func readData() -> void:
		result = getByte()
		if result == 1:
			friend = FriendModule.readFriendInfo(self, true)

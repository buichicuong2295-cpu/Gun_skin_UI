## InviteFriendToBoardModule — ported from src/game/room/invite-friend-to-board/InviteFriendToBoardModule.js
## (+ cmd/*.js, logic/FriendCurrentStatus.js, JoinRoomInfo.js, InviteFriendToBoardInvitation.js as inner classes)
## Call a friend to my fishing room (INGAME_INVITE_CALL_FROM, 10 s between calls), invitations to me
## (INGAME_INVITE_CALL_TO -> queued, shown one at a time by GuiInvitationToBoard for 15 s), answers
## (INGAME_INVITE_ANSWER -> join the room, or a subscriber such as a mini-game takes it), friends' online / in-room
## status (INGAME_INVITE_GET_FRIEND_STATUS) for the friends list (call / join buttons, online dots).
## Feature flag: SystemModule.isOn("FREEMODE_INGAME_INVITE").
## TODO(GĐ4): joining a room on another game server (reconnect to its address), RoomModule join type client log.
class_name InviteFriendToBoardModule
extends RootNetworkHandler

const TIME_PER_CALL := 15.0
const DELAY_TIME_CALL := 10.0

## RETURN_CODE.CALL_FROM
const CALL_SUCCESS := 1
## RETURN_CODE.ANSWER
const ANSWER_SUCCESS_ACCEPT := 1
const ANSWER_SUCCESS_DECLINE := 2

const TXT_CALL_FROM := {
	1: "txt_invite_friend_to_board_successfully", -1: "txt_invite_friend_to_board_cant",
	-2: "txt_invite_friend_to_board_cant", -3: "txt_invite_friend_to_board_friend_already_in",
	-4: "txt_invite_friend_to_board_offline", -5: "txt_invite_friend_to_board_zone_full",
	-6: "txt_invite_friend_to_board_friend_unqualified",
}
const TXT_ANSWER := {
	-1: "txt_cant_join_this_room_now", -2: "txt_cant_join_this_room_now", -3: "txt_cant_join_this_room_now",
	-4: "txt_invite_friend_to_board_user_already_in", -5: "txt_cant_join_this_room_now",
	-6: "txt_invite_friend_to_board_zone_full", -7: "txt_invite_friend_to_board_user_unqualified",
}

static var _instance: InviteFriendToBoardModule = null

var _mapFriendStatuses := {}  # userId -> FriendCurrentStatus
var _mapLastTimeCallFriend := {}  # userId -> ms
var _poolInvitations: Array = []  # Invitation
var _lockPoolInvitation := false
var _currentGuiInvitation = null  # GuiInvitationToBoard
var _subscribersOnAnswerAccept: Array = []
var _poolTimer: Timer = null


static func getInstance() -> InviteFriendToBoardModule:
	if _instance == null:
		_instance = InviteFriendToBoardModule.new()
	return _instance


func reset() -> void:
	_poolInvitations = []
	_lockPoolInvitation = false
	_currentGuiInvitation = null


func onDisconnect() -> void:
	reset()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.INGAME_INVITE_CALL_FROM:
			_onInviteCallFrom(CallFromResponse.new(data))
		PacketId.INGAME_INVITE_CALL_TO:
			_onInviteCallTo(CallToResponse.new(data))
		PacketId.INGAME_INVITE_ANSWER:
			_onInviteAnswer(AnswerResponse.new(data))
		PacketId.INGAME_INVITE_GET_FRIEND_STATUS:
			_onInviteGetFriendStatus(FriendStatusResponse.new(data))
		_:
			return false
	return true


func isFeatureUnlocked() -> bool:
	return SystemModule.isOn("FREEMODE_INGAME_INVITE")


# ──────────────────────── Responses ────────────────────────

func _onInviteCallFrom(r: CallFromResponse) -> void:
	var list = FriendModule.getInstance().getGuiFriendListLayer()
	if list:
		var item = list.getItemByFriendId(r.inviteeID)
		if item:
			item.onResponseLogicBtnCall()
	if r.retCode == CALL_SUCCESS:
		addLastTimeCallFriend(r.inviteeID)
	var friend := FriendModule.getInstance().getFriend(r.inviteeID)
	var friendName := friend.getDisplayName() if friend else str(r.inviteeID)
	var key: String = TXT_CALL_FROM.get(r.retCode, "")
	if key != "":
		GuiSystemToast.showSystemToast(Localization.text(key).replace("@name@", MeowUtils.sortenString(friendName, 11)))


func _onInviteCallTo(r: CallToResponse) -> void:
	var u := r.userInfo
	if u.is_empty():
		return
	var n: String = u.get("userName", "")
	if n == "":
		n = u.get("snsName", "")
	_poolInvitations.append(Invitation.new(u.get("userId", 0), n, u.get("avatar", "")))


func _onInviteAnswer(r: AnswerResponse) -> void:
	if _currentGuiInvitation != null and is_instance_valid(_currentGuiInvitation):
		_currentGuiInvitation.onAnswerResponse(r)


## online friends get their status (in a room or not); the friends list refreshes
func _onInviteGetFriendStatus(r: FriendStatusResponse) -> void:
	_mapFriendStatuses.clear()
	for friend in DataFriendModule.getInstance().getListFriends():
		var st: FriendCurrentStatus = r.statuses.get(friend.getId())
		if st == null:
			continue
		st.setIsOnline(true)
		_mapFriendStatuses[friend.getId()] = st
	var list = FriendModule.getInstance().getGuiFriendListLayer()
	if list:
		list.refresh()


# ──────────────────────── Requests ────────────────────────

func sendIngameInviteCallFromRequest(inviteeID: int) -> void:
	var req := IntRequest.new(PacketId.INGAME_INVITE_CALL_FROM)
	req.values = [inviteeID]
	sendPacket(req)


func sendIngameInviteAnswerRequest(inviterID: int, isAccept: bool) -> void:
	var req := AnswerRequest.new()
	req.inviterID = inviterID
	req.isAccept = isAccept
	sendPacket(req)


func sendIngameInviteGetFriendStatusRequest() -> void:
	sendPacketId(PacketId.INGAME_INVITE_GET_FRIEND_STATUS)


func getFriendCurrentStatus(friendID: int) -> FriendCurrentStatus:
	return _mapFriendStatuses.get(friendID, FriendCurrentStatus.new())


func addLastTimeCallFriend(friendId: int) -> void:
	_mapLastTimeCallFriend[friendId] = Time.get_ticks_msec()


## ms (Time.get_ticks_msec) of the last call, 0 = never
func getLastTimeCallFriend(friendId: int) -> int:
	return _mapLastTimeCallFriend.get(friendId, 0)


# ──────────────────────── Invitations ────────────────────────

func addInvitationToTop(inv: Invitation) -> void:
	if inv:
		_poolInvitations.push_front(inv)


func lockPoolInvitation() -> void: _lockPoolInvitation = true
func unlockPoolInvitation() -> void: _lockPoolInvitation = false
func getCurrentGuiInvitation(): return _currentGuiInvitation
func setCurrentGuiInvitation(g) -> void: _currentGuiInvitation = g


## invitations are shown one at a time over the current screen (checked every frame like the JS scheduler)
func startPoolInvitations() -> void:
	stopPoolInvitations()
	if not isFeatureUnlocked():
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_poolTimer = Timer.new()
	_poolTimer.wait_time = 1.0 / 30
	_poolTimer.timeout.connect(_showNextInvitationLayer)
	tree.root.add_child.call_deferred(_poolTimer)
	_poolTimer.autostart = true


func stopPoolInvitations() -> void:
	if _poolTimer and is_instance_valid(_poolTimer):
		_poolTimer.queue_free()
	_poolTimer = null


func _showNextInvitationLayer() -> void:
	if _lockPoolInvitation or _poolInvitations.is_empty():
		return
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return
	GuiInvitationToBoard.showInvitation(parent, _poolInvitations.pop_front(), TIME_PER_CALL)


func subscribeOnAnswerAccept(module) -> void:
	if module and not _subscribersOnAnswerAccept.has(module):
		_subscribersOnAnswerAccept.append(module)


func getSubscribersOnAnswerAccept() -> Array:
	return _subscribersOnAnswerAccept


## join the friend's room (same game server: by zone id)
func joinRoom(roomInfo: JoinRoomInfo, _joinType: int = 0) -> void:
	if roomInfo == null:
		return
	reset()
	var address := Net.serverInfo.getAddress()
	if roomInfo.getTcpIp() == "" or (address.get("ip") == roomInfo.getTcpIp() and int(address.get("port", -1)) == roomInfo.getTcpPort()):
		RoomModule.getInstance().sendIngameJoinRoom(roomInfo.getZoneID())
	else:
		GuiSystemToast.showSystemToast(Localization.text("txt_cant_join_this_room_now"))


# ──────────────────────── Data ────────────────────────

class FriendCurrentStatus extends RefCounted:
	var _isOnline := false
	var _isInGame := false
	var _roomInfo: JoinRoomInfo = null

	func isOnline() -> bool: return _isOnline
	func setIsOnline(v: bool) -> void: _isOnline = v
	func isInGame() -> bool: return _isInGame
	func setIsInGame(v: bool) -> void: _isInGame = v
	func getRoomInfo() -> JoinRoomInfo: return _roomInfo
	func setRoomInfo(r: JoinRoomInfo) -> void: _roomInfo = r


class JoinRoomInfo extends RefCounted:
	var _zoneID := -1
	var _hasAvailableSeat := false
	var _tcpIp := ""
	var _tcpPort := -1

	func setZoneID(v: int) -> void: _zoneID = v
	func getZoneID() -> int: return _zoneID
	func setHasAvailableSeat(v: bool) -> void: _hasAvailableSeat = v
	func hasAvailableSeat() -> bool: return _hasAvailableSeat
	func getTcpIp() -> String: return _tcpIp
	func getTcpPort() -> int: return _tcpPort

	## "ip:port"
	func setTcpServerAddress(a: String) -> void:
		if a == "":
			return
		var p := a.split(":")
		_tcpIp = p[0]
		_tcpPort = int(p[1]) if p.size() > 1 else -1


class Invitation extends RefCounted:
	var _userID := -1
	var _userName := ""
	var _avatar := ""

	func _init(id: int, n: String, a: String) -> void:
		_userID = id
		_userName = n
		_avatar = a

	func getUserID() -> int: return _userID
	func getUserName() -> String: return _userName
	func getAvatar() -> String: return _avatar


# ──────────────────────── Packets ────────────────────────

class IntRequest extends OutPacket:
	var _cmd := 0
	var values: Array = []

	func _init(cmd: int) -> void:
		super(cmd)
		_cmd = cmd

	func getId() -> int:
		return _cmd

	func writeData() -> void:
		for v in values:
			putInt(v)


class AnswerRequest extends OutPacket:
	var inviterID := -1
	var isAccept := false

	func getId() -> int:
		return PacketId.INGAME_INVITE_ANSWER

	func writeData() -> void:
		putInt(inviterID)
		putByte(1 if isAccept else 0)


class CallFromResponse extends InPacket:
	var retCode := -1
	var inviteeID := -1

	func readData() -> void:
		retCode = getByte()
		inviteeID = getInt()


## the caller's user info (same layout as USER_INFO up to convertGross)
class CallToResponse extends InPacket:
	var userInfo := {}

	func readData() -> void:
		var u := {}
		u["userId"] = getInt()
		u["userName"] = getString()
		u["level"] = getInt()
		u["exp"] = getInt()
		u["gold"] = getDouble()
		getInt()  # currTime
		u["ticket"] = getInt()
		u["avatar"] = getString()
		u["isRegister"] = getBool()
		u["medal"] = getDouble()
		u["accountdate"] = getInt()
		u["snsName"] = getString()
		u["levelReborn"] = getInt()
		u["expBuff"] = getInt() / 100.0
		u["accountPaymentId"] = getString()
		u["countryCode"] = getString()
		u["convertGross"] = getDouble()
		userInfo = u


class AnswerResponse extends InPacket:
	var retCode := -1
	var inviterID := -1
	var roomInfo: InviteFriendToBoardModule.JoinRoomInfo = null

	func readData() -> void:
		retCode = getByte()
		inviterID = getInt()
		roomInfo = InviteFriendToBoardModule.JoinRoomInfo.new()
		roomInfo.setZoneID(getInt())
		roomInfo.setTcpServerAddress(getString())
		getString()  # web server address


class FriendStatusResponse extends InPacket:
	var statuses := {}  # userId -> FriendCurrentStatus

	func readData() -> void:
		var n := getShort()
		for i in n:
			var userID := getInt()
			var st := InviteFriendToBoardModule.FriendCurrentStatus.new()
			st.setIsInGame(getBool())
			if st.isInGame():
				var r := InviteFriendToBoardModule.JoinRoomInfo.new()
				r.setZoneID(getInt())
				r.setHasAvailableSeat(getBool())
				r.setTcpServerAddress(getString())
				getString()  # web server address
				st.setRoomInfo(r)
			statuses[userID] = st

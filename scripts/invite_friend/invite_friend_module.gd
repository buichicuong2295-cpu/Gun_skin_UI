## InviteFriendModule — ported from src/game/inviteFriend/InviteFriendModule.js (+ cmd/inviteFriendSendPacket.js,
## cmd/inviteFriendReceivePacket.js as inner classes; field order = wire format, binary packets).
## The "invite friends" feature: H5_INVITATION_INFO after login (the gold per invited friend, my invite token, the
## friends who joined), the claim (H5_INVITATION_CLAIM, sent when the window opens with new friends), the share
## tracking and the invite token of the link this client was installed from. With the info the lobby friend button
## becomes "community" with a submenu (friends / invite friend, SubFriendsMenu).
## Not ported: CmdInviteFiendInfoResponse (the old milestone format, unused in JS), pageViewEventScrollEnd (unused).
class_name InviteFriendModule
extends RootNetworkHandler

static var _instance: InviteFriendModule = null

var cmdInfo: InviteInfoResponse = null
var guiAccumulate = null  # GuiInviteFriend while open


static func getInstance() -> InviteFriendModule:
	if _instance == null:
		_instance = InviteFriendModule.new()
	return _instance


func _init() -> void:
	initData()


func reset() -> void:
	initData()


func initData() -> void:
	cmdInfo = null
	if guiAccumulate != null and is_instance_valid(guiAccumulate):
		guiAccumulate.queue_free()
	guiAccumulate = null


func getNumReddot() -> int:
	if cmdInfo == null:
		return 0
	return cmdInfo.getNumReddot()


## the info when the feature runs (it has rewards), else null
func getDataInfo() -> InviteInfoResponse:
	if cmdInfo != null and cmdInfo.rewardCnt > 0:
		return cmdInfo
	return null


## showguiInviteFriend(parent): the invite window on parent
func showguiInviteFriend(parent: Node) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if guiAccumulate != null and is_instance_valid(guiAccumulate) and guiAccumulate.is_inside_tree():
		return
	guiAccumulate = GuiInviteFriend.new()
	guiAccumulate.showGui(parent)


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.H5_INVITATION_INFO:
			cmdInviteInfoResponseNew(InviteInfoResponse.new(data))
			return true
		PacketId.H5_INVITATION_CLAIM:
			cmdClaimResponse(InviteClaimResponse.new(data))
			return true
	return false


# ──────────────────────── Requests ────────────────────────

func cmdSendInviteFriendInfoRequest() -> void:
	sendPacketId(PacketId.H5_INVITATION_INFO)


func sendClaimRequest() -> void:
	sendPacketId(PacketId.H5_INVITATION_CLAIM)


func sendAccumulateShareRequest(source: String) -> void:
	sendPacket(StringsRequest.new(PacketId.H5_INVITATION_SHARE_REQUEST, [source]))


## the invite token of the link the game was installed / opened from, once
## TODO(GĐ4): who writes "tokenInvite" / "sourceInvite" (the native deep link / the web page URL) is not ported
func sendLoginTokenRequest() -> void:
	var token := UserData.getStringFromKey("tokenInvite", "")
	var source := UserData.getStringFromKey("sourceInvite", "")
	var sendTokenInvite := UserData.getBoolFromKey("sendTokenInvite", false)
	if token != "" and not sendTokenInvite:
		sendPacket(StringsRequest.new(PacketId.H5_INVITATION_TOKEN_REQUEST, [token, source]))
		UserData.setStringFromKey("tokenInvite", "")
		UserData.setStringFromKey("sourceInvite", "")
		UserData.setBoolFromKey("sendTokenInvite", true)


# ──────────────────────── Responses ────────────────────────

func cmdInviteInfoResponseNew(cmd: InviteInfoResponse) -> void:
	cmdInfo = cmd
	var lobby := _lobby()
	if lobby == null:
		return
	if cmd.getNumReddot() > 0:
		lobby.refreshReddotFriend()
	if cmd.result == 1:
		lobby._initFriendMenu()


func cmdClaimResponse(cmd: InviteClaimResponse) -> void:
	if cmd.result == 1 and guiAccumulate != null and is_instance_valid(guiAccumulate):
		guiAccumulate.claimReponse(cmd.rewards)


## LobbyScene.instance
static func _lobby() -> LobbyLayer:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.current_scene is LobbyLayer:
		return tree.current_scene as LobbyLayer
	return null


# ──────────────────────── Packets ────────────────────────

## CmdInviteFiendTokenRequest (token, source) / CmdInviteFiendShareRequest (source)
class StringsRequest extends OutPacket:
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
			putString(v)


## CmdInviteFiendInfoResponseNew: rewards [{itemID, amount}] per invited friend, the level the friend must reach,
## my invite token, the friends who joined / the ones already rewarded
class InviteInfoResponse extends InPacket:
	var result := 0
	var rewardCnt := 0
	var rewards: Array = []
	var unlockLevel := 0
	var token := ""
	var newUserCnt := 0
	var receivedUserCnt := 0

	func readData() -> void:
		result = getByte()
		if result != 1:
			return
		rewardCnt = getByte()
		rewards = []
		for i in rewardCnt:
			var itemID := getInt()
			rewards.append({"itemID": itemID, "amount": getInt()})
		unlockLevel = getShort()
		token = getString()
		newUserCnt = getInt()
		receivedUserCnt = getInt()

	func received(id: int) -> void:
		if id >= 0 and id < rewards.size():
			rewards[id]["status"] = 2

	func getNumReddot() -> int:
		return maxi(newUserCnt - receivedUserCnt, 0)


## CmdInviteFiendClaimResponse
class InviteClaimResponse extends InPacket:
	var result := 0
	var newUserCnt := 0
	var receivedUserCnt := 0
	var rewards: Array = []

	func readData() -> void:
		result = getByte()
		if result != 1:
			return
		newUserCnt = getInt()
		receivedUserCnt = getInt()
		var n := getByte()
		rewards = []
		for i in n:
			var itemID := getInt()
			rewards.append({"itemID": itemID, "amount": getInt()})

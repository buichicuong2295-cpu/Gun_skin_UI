## AvatarModule — ported from src/game/profile/AvatarModule.js (+ AvatarOption of Avatar.js; the packets of
## RoomSendPacket.js / RoomReceivePacket.js: ProfileAvatar, ListAvatar, ChangeAvatar; field order = wire format).
## The JS RoomModule routed PROFILE_AVATAR / CHANGE_AVATAR / LIST_AVATAR here; this module is its own handler.
## Avatar URL + HUD of other users are cached per user id for a week (fr.UserData "UserAvatar_<id>"), urls also go to
## a global pool used for random avatars (bots, megalot placeholders).
## Events: EVENT_AVATAR_UPDATE (payload {url, hud, userId, time}), EVENT_MY_AVATAR_CHANGED (new avatar string).
## A negative user id answer is the random player for a client bot (BotFreemodeManager.addBotInfo).
class_name AvatarModule
extends RootNetworkHandler

const AVATAR_EXPIRE_TIME := 86400 * 7
const AVATAR_LIST_KEY := "AVATAR_LIST_KEY"
const AVATAR_LIST_MAX := 200
const EVENT_AVATAR_UPDATE := CustomEvent.AVATAR_CACHE_UPDATED
const EVENT_MY_AVATAR_CHANGED := "MY_AVATAR_CHANGED"

static var _instance: AvatarModule = null

var _avatars: Array = []  # Option
var _avatarsReq := {}
# the parsed AVATAR_LIST_KEY pool and the string it came from: the jelly boss picks a random url every 0.5 s and
# parsing the 200 entries each time cost ~0.45 ms on PC
var _listSrc := ""
var _list: Array = []
var _urls: Array = []


static func getInstance() -> AvatarModule:
	if _instance == null:
		_instance = AvatarModule.new()
	return _instance


func clearOnLogin() -> void:
	_avatars = []
	_avatarsReq.clear()


func onDisconnect() -> void:
	clearOnLogin()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.PROFILE_AVATAR:
			onGetAvatarResponse(ProfileAvatarResponse.new(data))
			return true
		PacketId.CHANGE_AVATAR:
			onChangeAvatarResponse(ChangeAvatarResponse.new(data))
			return true
		PacketId.LIST_AVATAR:
			onGetListAvatarResponse(ListAvatarResponse.new(data))
			return true
	return false


func getListAvatar() -> Array:
	return _avatars


static func getKeyAvatar(userId: int) -> String:
	return "UserAvatar_" + str(userId)


func isRequestAvatar(userId: int) -> bool:
	return userId > 0 and _avatarsReq.get(userId, false)


func getAvatarStrData(userId: int) -> String:
	return UserData.getStringFromKey(getKeyAvatar(userId), "")


func setAvatarData(userId: int, data: Dictionary) -> void:
	UserData.setStringFromKey(getKeyAvatar(userId), JSON.stringify(data))
	cacheAvatarUrl(userId, data.get("url", ""))


## one entry per user in the global pool, FIFO capped at AVATAR_LIST_MAX
func cacheAvatarUrl(userId: int, url: String) -> void:
	if userId <= 0 or url == "":
		return
	var list := _readList().filter(func(it): return not (it is Dictionary and int(it.get("userId", 0)) == userId))
	list.append({"userId": userId, "url": url})
	if list.size() > AVATAR_LIST_MAX:
		list = list.slice(list.size() - AVATAR_LIST_MAX)
	UserData.setStringFromKey(AVATAR_LIST_KEY, JSON.stringify(list))


## a copy: the callers filter it
func _readList() -> Array:
	_parseList()
	return _list.duplicate()


func _parseList() -> void:
	var src := UserData.getStringFromKey(AVATAR_LIST_KEY, "[]")
	if src == _listSrc:
		return
	_listSrc = src
	var v = JSON.parse_string(src)
	_list = v if v is Array else []
	_urls = []
	for it in _list:
		var u = it.get("url") if it is Dictionary else it
		if u is String and u != "":
			_urls.append(u)


func getListStorageAvatar() -> Array:
	_parseList()
	return _urls.duplicate()


func getRandomAvatarFromStorage() -> String:
	var list := getListStorageAvatar()
	if list.size() > 0:
		return list[randi() % list.size()]
	return "custom_2_" + str(1 + randi() % 30)


static func _isMe(userId: int) -> bool:
	return userId == int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))


## checkAndSendAvatarReq(userId): the cached url (asks the server when missing / older than a week)
func checkAndSendAvatarReq(userId: int) -> String:
	if _isMe(userId):
		return LobbyModule.getInstance().getMyUserInfo().get("avatar", "")
	var s := getAvatarStrData(userId)
	if s == "":
		sendGetAvatar(userId)
		return ""
	var d = JSON.parse_string(s)
	if not (d is Dictionary):
		sendGetAvatar(userId)
		return ""
	if SystemModule.getInstance().getTimeServer() / 1000.0 - float(d.get("time", 0)) > AVATAR_EXPIRE_TIME:
		sendGetAvatar(userId)
	return d.get("url", "")


func getUserHudId(userId: int) -> int:
	if _isMe(userId):
		var hud := ItemSet.getMine().getHUD()
		return hud.getId() if hud else ItemConstants.ITEM_ID.UNKNOWN
	var d = JSON.parse_string(getAvatarStrData(userId)) if getAvatarStrData(userId) != "" else null
	return int(d.get("hud", ItemConstants.ITEM_ID.UNKNOWN)) if d is Dictionary else ItemConstants.ITEM_ID.UNKNOWN


func sendGetListAvatarRequest() -> void:
	sendPacketId(PacketId.LIST_AVATAR)


func sendChangeAvatarRequest(avatarType: int, avatarId: int) -> void:
	var cmd := ChangeAvatarRequest.new()
	cmd.avatarType = avatarType
	cmd.avatarId = avatarId
	sendPacket(cmd)


func sendGetAvatar(userId: int) -> void:
	if userId > 0 and isRequestAvatar(userId):
		return
	var cmd := ProfileAvatarRequest.new()
	cmd.userId = userId
	sendPacket(cmd)
	if userId > 0:
		_avatarsReq[userId] = true


func onGetAvatarResponse(cmd: ProfileAvatarResponse) -> void:
	if cmd.userId < 0:
		BotFreemodeManager.getInstance().addBotInfo(cmd.userName, cmd.avatar)
		return
	if cmd.avatar == "":
		return
	var data := {"url": cmd.avatar, "hud": cmd.hudId, "userId": cmd.userId,
		"time": SystemModule.getInstance().getTimeServer() / 1000.0}
	setAvatarData(cmd.userId, data)
	EventBus.dispatchCustomEvent(EVENT_AVATAR_UPDATE, data)


func onGetListAvatarResponse(cmd: ListAvatarResponse) -> void:
	_avatars = cmd.listAvatar
	sortAvatar()
	AvatarPopup.showPopup()


## my new avatar: profile closes, the lobby avatar follows
func onChangeAvatarResponse(cmd: ChangeAvatarResponse) -> void:
	LobbyModule.getInstance().getMyUserInfo()["avatar"] = cmd.avatarStr
	ProfileLayer.hideLayer()
	EventBus.dispatchCustomEvent(EVENT_MY_AVATAR_CHANGED, cmd.avatarStr)


## unlocked first, then my current avatar first
func sortAvatar() -> void:
	var mine: String = LobbyModule.getInstance().getMyUserInfo().get("avatar", "")
	ItemsManager._stableSort(_avatars, func(a, b) -> float: return int(b.isUnlocked()) - int(a.isUnlocked()))
	ItemsManager._stableSort(_avatars, func(a, b) -> float: return int(b.getAvatarString() == mine) - int(a.getAvatarString() == mine))


static func checkIsUrlAvatar(avatarId: int) -> bool:
	return avatarId == 0


## AvatarOption (Avatar.js): one choosable avatar (custom_<type>_<id>)
class Option extends RefCounted:
	var _avatarId := 0
	var _avatarType := 0
	var _avatarStr := ""
	var _isUnlocked := false
	var _unlockUnit := 0
	var _unlockCost := 0

	func setAvatarString(s: String) -> void:
		_avatarStr = s
		var parts := s.split("_")
		_avatarId = parts[2].to_int() if parts.size() > 2 else 0
		_avatarType = parts[1].to_int() if parts.size() > 1 and parts[1].to_int() != 0 else 1

	func getAvatarString() -> String: return _avatarStr
	func getAvatarId() -> int: return _avatarId
	func getAvatarType() -> int: return _avatarType
	func setIsUnlocked(v: bool) -> void: _isUnlocked = v
	func isUnlocked() -> bool: return _isUnlocked
	func setUnlockUnit(v: int) -> void: _unlockUnit = v
	func getUnlockUnit() -> int: return _unlockUnit
	func setUnlockCost(v: int) -> void: _unlockCost = v
	func getUnlockCost() -> int: return _unlockCost


class ProfileAvatarRequest extends OutPacket:
	var userId := -1

	func getId() -> int:
		return PacketId.PROFILE_AVATAR

	func writeData() -> void:
		putInt(userId)


class ChangeAvatarRequest extends OutPacket:
	var avatarType := 0
	var avatarId := 0

	func getId() -> int:
		return PacketId.CHANGE_AVATAR

	func writeData() -> void:
		putInt(avatarType)
		putInt(avatarId)


class ProfileAvatarResponse extends InPacket:
	var userId := 0
	var avatar := ""
	var userName := ""
	var hudId := 0

	func readData() -> void:
		userId = getInt()
		avatar = getString()
		userName = getString()
		hudId = getInt()


class ListAvatarResponse extends InPacket:
	var listAvatar: Array = []

	func readData() -> void:
		var n := getShort()
		for i in n:
			var o := AvatarModule.Option.new()
			o.setAvatarString(getString())
			o.setIsUnlocked(getBool())
			o.setUnlockUnit(getInt())
			o.setUnlockCost(getInt())
			listAvatar.append(o)


class ChangeAvatarResponse extends InPacket:
	var avatarStr := ""

	func readData() -> void:
		avatarStr = getString()

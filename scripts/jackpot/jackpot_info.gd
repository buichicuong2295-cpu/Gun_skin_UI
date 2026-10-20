## JackpotInfo — src/game/jackpot/data/JackpotInfo.js: the jackpot of the current wave (horde id, reward, show
## window in wall-clock seconds, skin by room type) + JackpotManager (the view gets reward updates) and
## JackpotNetworkManager (JACKPOT_INFO request / response).
class_name JackpotInfo
extends RootNetworkHandler

const SKIN := {"SHIP": 1, "CRAB": 2, "DRAGON": 3, "TURTLE": 4, "LION": 5}

static var _inst: JackpotInfo = null

var _interval := 0.0
var _id := -1
var _reward := 0.0
var _time := 0.0
var _appearTime := 0.0
var _lastTimeUpdateReward := 0.0
var _disappearTime := 0.0
var _skin := SKIN.CRAB
var view = null  # JackpotManager._jackpotView (JackpotCrab)


static func getInstance() -> JackpotInfo:
	if _inst == null:
		_inst = JackpotInfo.new()
	return _inst


static func now() -> float:
	return Time.get_unix_time_from_system()


func setInterval(v: float) -> void: _interval = v
func getInterval() -> float: return _interval
func setId(id: int) -> void: _id = id
func getId() -> int: return _id


func setReward(r: float) -> void:
	_lastTimeUpdateReward = now()
	_reward = r


func getReward() -> float: return _reward


func setTime(t: float) -> void:
	_time = t
	_disappearTime = _appearTime + _time


func setAppearTime(t: float) -> void:
	_appearTime = t
	_disappearTime = _appearTime + _time


func getAppearTime() -> float: return _appearTime
func getDisappearTime() -> float: return _disappearTime


func canUpdateReward() -> bool:
	return _interval > 0 and now() - _lastTimeUpdateReward >= _interval


func freeze(t: float) -> void:
	_appearTime += t
	_disappearTime += t


func setSkin(s: int) -> void: _skin = s
func getSkin() -> int: return _skin


func getIcon() -> String:
	match _skin:
		SKIN.CRAB: return "icon_crab.png"
		SKIN.DRAGON: return "Icon_DragonJackpot.png"
	return "Icon_Jackpot.png"


## RoomUtils.getJackpotSkin(roomType)
static func getJackpotSkin(roomType: int) -> int:
	match roomType:
		RoomConstants.ROOM_TYPE.DRAGON_PALACE: return SKIN.DRAGON
		RoomConstants.ROOM_TYPE.VIP_GOLD: return SKIN.LION
		RoomConstants.ROOM_TYPE.VIP_PLATINUM: return SKIN.TURTLE
	return SKIN.CRAB


## JackpotManager.setReward: the shown jackpot counts up to the new reward
func setRewardFromServer(r: float) -> void:
	if r > 0:
		setReward(r)
		if is_instance_valid(view):
			view.setReward(r)


# ──────────────────────── JACKPOT_INFO ────────────────────────

func onGameMessage(id: int, data: PackedByteArray) -> bool:
	if id == PacketId.JACKPOT_INFO:
		var r := JackpotInfoResponse.new(data)
		onJackpotInfoResponse(r)
		return true
	return false


func sendJackpotInfo() -> void:
	sendPacketId(PacketId.JACKPOT_INFO)


## onJackpotInfoResponse: show time + reward; the view and the item collector get it
func onJackpotInfoResponse(r: JackpotInfoResponse) -> void:
	setTime(r.showTime)
	setReward(r.reward)
	if is_instance_valid(view):
		view.setReward(r.reward)
	if RoomScene.instance:
		RoomScene.instance.onJackpotInfoResponse(r)


class JackpotInfoResponse extends InPacket:
	var reward := 0.0
	var showTime := 0
	var accGold := 0.0
	var isAccReset := false

	func readData() -> void:
		reward = getLong()
		showTime = getInt()
		accGold = getLong()
		isAccReset = getBool()

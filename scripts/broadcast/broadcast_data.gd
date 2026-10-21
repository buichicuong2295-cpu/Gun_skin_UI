## BroadcastData — ported from src/game/broadcast/data/BroadcastData.js (+ BroadcastConstant.js)
## One message of the scrolling broadcast bar (big catch, slot jackpot, poker prize, pegasus).
## TODO(GĐ5): initTypePoker (PokerConfig) with the poker mini-game
class_name BroadcastData
extends RefCounted

## BROADCAST_CONSTANT.TYPE
const TYPE := {FISH = 1, SLOT3 = 2, POKER = 3, PEGASUS = 4}
## BROADCAST_CONSTANT.DURATION
const DURATION := 10.0

var _message := ""
var _type := -1


func _init(message: String = "") -> void:
	_message = message


func getMessage() -> String:
	return _message


func getType() -> int:
	return _type


func initTypeFish(playerName: String, fishType: int, reward: float, roomType: int) -> void:
	# JS switch falls through, but only the first matching jackpot rename can apply
	var FT := RoomConstants.FishType
	var RT := RoomConstants.ROOM_TYPE
	if fishType == FT.JACKPOT:
		match roomType:
			RT.DRAGON_PALACE:
				fishType = FT.JACKPOT_DRAGON
			RT.VIP_GOLD:
				fishType = FT.JACKPOT_LION
			RT.VIP_PLATINUM:
				fishType = FT.JACKPOT_TURTLE
	var format := Localization.text("TXT_FISH_BROADCAST")
	var fishName := Localization.text("fish_name_%d" % fishType).to_upper()
	var amount := MeowUtils.formatNumber(reward, 13, true)
	if GC.DEFAULT_LANGUAGE == LangsConfig.SA:
		_message = StrUtils.formatStr(format, [amount, fishName, playerName])
	else:
		_message = StrUtils.formatStr(format, [playerName, fishName, amount])
	_type = TYPE.FISH


## "<pegasus> appears in <map>" (txt_pegasus_broadcast)
func initTypePegasus(pegasusId: int, mapId: int) -> void:
	_message = Localization.text("txt_pegasus_broadcast").replace("@pegasusName@", Localization.text("fish_name_%d" % pegasusId)) 		.replace("@mapName@", MapSagaUtils.getMapName(mapId))
	_type = TYPE.PEGASUS


func initTypeSlot3(playerName: String, reward: float) -> void:
	var format := Localization.text("TXT_SLOT3_BROADCAST")
	var amount := MeowUtils.formatNumber(reward, 13, true)
	if GC.DEFAULT_LANGUAGE == LangsConfig.SA:
		_message = StrUtils.formatStr(format, [amount, playerName])
	else:
		_message = StrUtils.formatStr(format, [playerName, amount])
	_type = TYPE.SLOT3

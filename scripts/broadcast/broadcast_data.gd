## BroadcastData — ported from src/game/broadcast/data/BroadcastData.js (+ BroadcastConstant.js)
## One message of the scrolling broadcast bar (big catch, slot jackpot, poker prize, pegasus).
## Messages are HtmlText strings (the localized CustomRichText tags are converted at runtime, htmlFormat).
## TODO(GĐ5): initTypePoker (PokerConfig) with the poker mini-game
class_name BroadcastData
extends RefCounted

## BROADCAST_CONSTANT.TYPE
const TYPE := {FISH = 1, SLOT3 = 2, POKER = 3, PEGASUS = 4}
## BROADCAST_CONSTANT.SPEED: the text scrolls at a SPEED (px/s), not in a fixed time, so short messages (pegasus
## ~560px) do not crawl slower than long ones (fish ~1420px). 205 px/s keeps the old fish pace (2061px / 10s).
const SPEED := 205.0
## BROADCAST_CONSTANT.SPEED_MEMBER: member bars run 1.5x slower to show the name effect (2061px / 15s)
const SPEED_MEMBER := 137.0
## BROADCAST_CONSTANT.WIDGET: each high member rank has its own CocosStudio widget (BroadcastWidget1/2/3)
const WIDGET := {NORMAL = 1, CON_BANG = 2, THAN_LONG = 3}

## BroadcastData.HIGHLIGHT_FORMAT: yellow text, red outline (the JACKPOT style of TXT_SLOT3_BROADCAST).
## The JS puts a space INSIDE the tag because Cocos HtmlText drops the trailing space of each label, which eats
## the space the localized string puts before `%s`; RichTextLabel keeps that space, so no extra one here.
const HIGHLIGHT_FORMAT := "<font color=#FFFF00 outline=#FF0000,3>%s</font>"

## BroadcastData._htmlFormatCache: by the raw localized string (a language change makes new keys)
static var _htmlFormatCache: Dictionary = {}

var _message := ""
## MEMBER_SHIP_CONSTANTS.MEMBER_ID of the shooter, 0 when not a member (only fish broadcasts carry it)
var _membershipId := 0
var _type := -1
## _messageBuilder(decorateName: Callable) -> String: rebuilds the message with the player name wrapped by the
## widget (member widgets recolor the name). Only fish broadcasts set it.
var _messageBuilder := Callable()


func _init(message: String = "") -> void:
	_message = message


## BROADCAST_CONSTANT.getWidgetType(membershipId): 7 (Con Bang) / 6 (Than Long) have their own widget
static func getWidgetType(membershipId: int = 0) -> int:
	match membershipId:
		MemberShipConstants.MEMBER_ID.CON_BANG:
			return WIDGET.CON_BANG
		MemberShipConstants.MEMBER_ID.THAN_LONG:
			return WIDGET.THAN_LONG
	return WIDGET.NORMAL


## BroadcastData.htmlFormat(key): the localized broadcast texts use CustomRichText tags (`<stroke = 3;#000000>`,
## `<color = #FFFF00>`); the broadcast view is HtmlText now, so convert at runtime. Plain strings stay as they are.
static func htmlFormat(key: String) -> String:
	var raw := Localization.text(key)
	if raw == "":
		return ""
	if not _htmlFormatCache.has(raw):
		_htmlFormatCache[raw] = HtmlText.richTextStrToHtmlStr(raw)
	return _htmlFormatCache[raw]


## getMessage(decorateName): built here, not at init, because the name colour depends on the widget the
## broadcast runs on. decorateName(name) -> String wraps the player name in its own HtmlText tag.
func getMessage(decorateName: Callable = Callable()) -> String:
	if _messageBuilder.is_valid():
		return _messageBuilder.call(decorateName)
	return _message


## hasMessage: anything to scroll, without building the string
func hasMessage() -> bool:
	return _messageBuilder.is_valid() or _message != ""


func getMembershipId() -> int:
	return _membershipId


func getType() -> int:
	return _type


func initTypeFish(playerName: String, fishType: int, reward: float, roomType: int, membershipId: int = 0) -> void:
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
	var format := htmlFormat("TXT_FISH_BROADCAST")
	var fishName := HIGHLIGHT_FORMAT % Localization.text("fish_name_%d" % fishType).to_upper()
	var rewardText := MeowUtils.formatNumber(reward, 13, true)
	# Arabic reads right to left, so its format takes the arguments in reverse order
	_messageBuilder = func(decorateName: Callable) -> String:
		var n: String = decorateName.call(playerName) if decorateName.is_valid() else playerName
		if GC.DEFAULT_LANGUAGE == LangsConfig.SA:
			return StrUtils.formatStr(format, [rewardText, fishName, n])
		return StrUtils.formatStr(format, [n, fishName, rewardText])
	_membershipId = membershipId
	_type = TYPE.FISH


## "<pegasus> appears in <map>" (txt_pegasus_broadcast)
func initTypePegasus(pegasusId: int, mapId: int) -> void:
	_message = htmlFormat("txt_pegasus_broadcast").replace("@pegasusName@", Localization.text("fish_name_%d" % pegasusId)) \
		.replace("@mapName@", MapSagaUtils.getMapName(mapId))
	_type = TYPE.PEGASUS


func initTypeSlot3(playerName: String, reward: float) -> void:
	var format := htmlFormat("TXT_SLOT3_BROADCAST")
	var amount := MeowUtils.formatNumber(reward, 13, true)
	if GC.DEFAULT_LANGUAGE == LangsConfig.SA:
		_message = StrUtils.formatStr(format, [amount, playerName])
	else:
		_message = StrUtils.formatStr(format, [playerName, amount])
	_type = TYPE.SLOT3

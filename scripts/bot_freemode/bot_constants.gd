## BotConstants — src/game/bot-freemode/BotConstants.js: client bots of the freemode room (GAME_FUNCTION.USE_BOT_CLIENT,
## on in the dev server): action ids + weights, the fish a bot may catch, its items, the probabilities.
class_name BotConstants
extends RefCounted

## BotActionId
const ACTION_JOIN_ROOM := 0
const ACTION_FISH_SHOOT := 1
const ACTION_SEND_ITEM := 2
const ACTION_CHANGE_GUN := 3
const ACTION_LEAVE_ROOM := 5
const ACTION_IDLE := 6
const ACTION_CHAT_EMO := 7

const MAX_BOT_COUNT := 2
const MAX_BOT_NUM := 3
const SUPER_BOT_ENABLED := false

## BotProbabilityConstants
const P_HAS_VIP := 0.3
const P_ADD_2ND_BOT := 0.5
const P_CHAT_EMO_ON_END_WAVE := 0.3
const P_USE_ITEM_SKILL := 0.2
const P_CONTINUOUS_SHOOTING := 0.7
const P_SEND_ITEM_ON_OUT_OF_GOLD := 0.7

## DefaultWeightBotAction (out of 100)
const DEFAULT_WEIGHTS := {ACTION_FISH_SHOOT: 75.0, ACTION_CHANGE_GUN: 10.0, ACTION_LEAVE_ROOM: 2.0, ACTION_IDLE: 10.0}

const T := RoomConstants.FishType
## CatchableByBot
const CATCHABLE := [T.FISH_BOSS, T.FISH_NEMO, T.FISH_CAXANH, T.FISH_CABACHTUOC, T.FISH_CACHIM, T.FISH_CADENLONG,
	T.FISH_CAXANHDAI, T.FISH_RUA, T.FISH_STARFISH, T.FISH_CAXANHTENLUA, T.FISH_CADUOI, T.FISH_TIENCADO,
	T.FISH_TIENCAHONG, T.FISH_TIENCAHOCSINH, T.FISH_CADENPIN, T.FISH_TIENCAVANG, T.FESTIVAL_FISH, T.FISH_CATHANTAI,
	T.SEA_HORSE, T.FISH_COC, T.HERMIT_CRAB, T.JELLY_FISH,
	# aquarium zone
	T.GUPPY, T.GOLDFISH, T.KOI_FISH, T.SWORDFISH, T.SEA_DOG, T.SAILOR_MERMAID, T.SHARK_MERMAID, T.BUSINESS_MERMAID,
	# dragon-palace zone
	T.AXOLOTL, T.OTTER, T.RED_DRAGON, T.BLUE_DRAGON, T.BROWN_DRAGON, T.GREEN_DRAGON, T.IRON_DRAGON, T.FAIRY_DRAGON,
	T.THUNDER_DRAGON, T.DARK_DRAGON, T.LIGHT_DRAGON, T.WHALE,
	# kylin cave
	T.HORSE_GREEN, T.HORSE_BROWN, T.HORSE_PURPLE, T.HORSE_EARTH, T.HORSE_FIRE, T.HORSE_MOUNTAIN, T.UNICORN_BUTTERFLY,
	T.UNICORN_FAIRY, T.UNICORN_DRAGON, T.MERMAID_UNICORN]

const I := ItemConstants.ITEM_ID
## EnabledItemInteractForBot / EnabledItemForBot
const ITEMS_INTERACT := [I.ROSE, I.RING, I.HEART]
const ITEMS_SKILL := [I.X2EXP, I.TRACKER, I.SPEED_UP]

## BotConstants.fishesCanNotCatch (events add / remove fish types)
static var fishesCanNotCatch: Array = []


static func addFishToBotCanNotCatch(fishType: int) -> void:
	if not fishesCanNotCatch.has(fishType):
		fishesCanNotCatch.append(fishType)


static func removeFishFromBotCanNotCatch(fishType: int) -> void:
	var i := fishesCanNotCatch.find(fishType)
	if i >= 0:
		fishesCanNotCatch[i] = -1


## Utility.random(min, max, asFloat): uniform in [min, max), rounded unless asFloat
static func random(lo: float, hi: float, asFloat: bool = false) -> float:
	var r := randf() * (hi - lo) + lo
	return r if asFloat else roundf(r)

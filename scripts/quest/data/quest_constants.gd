## QuestConstants — ported from src/game/quest/data/QuestConstants.js (+ QuestUtils.js textures / colours)
class_name QuestConstants
extends RefCounted

const QUEST_STATUS := {
	"PROCESSING": 1,  # not finished yet
	"FINISHED": 2,  # finished, reward not claimed
	"CLAIMED": 3,
}

const QUEST_TYPE := {
	"NORMAL": 0,
	"SPECIAL": 1,
}

## server/data/dataQuest.xls
const QUEST_ACTION := {
	"FREEMODE_PLAY": 1, "FISH_CATCH": 2, "GUN_CATCH": 3, "BETMODE_PLAY": 4, "FRIEND_GIFT": 5, "FRIEND_MESSAGE": 6,
	"BETMODE_SCORE": 7, "BETMODE_WIN": 8, "FISH_COMBO": 9, "SNS_INVITE": 10, "PAYMENT_USE": 11, "INGAME_RECORD": 12,
	"INGAME_ITEM_USE": 13, "INGAME_SOLO_SEND": 14, "FINISH_ALL": 15, "IMAGE_SHARE": 16, "SNS_AUTHORIZE": 17,
	"FREEMODE_FIRE_SCORE": 18, "SEND_GIFT_FRIEND": 19, "INGAME_TICKET_CATCH": 20, "WHEEL_TURN": 21,
	"MG2_BET_SESSION": 22, "MG2_BET_TICKET": 23, "MG2_WIN": 24, "MG2_WIN_TOP": 25, "MINIGAME_PLAY": 26,
	"MINIGAME_WIN": 27, "USE_ITEM_BUFF": 28, "SLOT_3": 29, "BUY_ITEM": 30, "MG3_BET": 31, "MG5_BET": 32,
	"MG6_BET": 33, "USE_ANY_ITEM": 34, "EARN_GUILD_LEAGUE_SCORE": 35,
}

const MAX_REWARD_ITEMS := 3

const QUEST_LIST_RESPONSE_TYPE := {
	"FULL": 1,  # refresh the list
	"UPDATED": 2,  # some quests only
	"COMPLETED": 3,  # completed quests (like UPDATED)
}

const CLAIMED_RESULT_CODE := {
	"SUCCESS": 1,
	"FAILED": -1,
	"ALREADY_CLAIMED": -2,
	"NOT_COMPLETED": -3,
	"WRONG_ID": -4,
}

const QUEST_REBORN_BONUS_ITEM := [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEDAL,
	ItemConstants.ITEM_ID.EXP]

## CUSTOM_EVENT.QUEST_UPDATE_REDDOT (lobby red dot listens)
const EVENT_UPDATE_REDDOT := CustomEvent.QUEST_UPDATE_REDDOT


## QuestUtils.getQuestItemTexture(type, status)
static func getQuestItemTexture(type: int, status: int) -> String:
	match status:
		QUEST_STATUS.PROCESSING:
			return "box_purple.png" if type == QUEST_TYPE.SPECIAL else "box_blue.png"
		QUEST_STATUS.FINISHED:
			return "box_green.png"
	return ""


## QuestUtils.getStatusTexture(type, status)
static func getStatusTexture(type: int, status: int) -> String:
	match status:
		QUEST_STATUS.PROCESSING:
			return "arrow_purple.png" if type == QUEST_TYPE.SPECIAL else "arrow_blue.png"
		QUEST_STATUS.FINISHED:
			return "giftbox_green.png"
	return "arrow_purple.png"


## QuestUtils.getTextColor(type, status)
static func getTextColor(type: int, status: int) -> Color:
	match status:
		QUEST_STATUS.PROCESSING:
			return Color8(102, 45, 145) if type == QUEST_TYPE.SPECIAL else Color8(60, 91, 117)
		QUEST_STATUS.FINISHED:
			return Color8(24, 90, 0)
	return Color.WHITE

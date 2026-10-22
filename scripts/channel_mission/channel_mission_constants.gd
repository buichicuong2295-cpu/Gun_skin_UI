## ChannelMissionConstants — ported from src/game/channelMission/data/channelMissionConstants.js (+ QUIZ_STATUS of
## view/channelMissionHelpPopup.js)
class_name ChannelMissionConstants
extends RefCounted

const CHANNEL := ShopConstant.CHANNEL

## status of a mission
const STATUS := {
	PROCESSING = 1,  # not finished yet
	FINISHED = 2,  # finished, its reward not claimed yet
	CLAIMED = 3,  # finished and claimed
}

const ID := {
	READ_HELP_ZLP = 1,
	READ_HELP_ZING = 2,
	READ_HELP_ATM = 3,
	QUIZ = 4,
	LINK_TO_ZLP = 5,
	PAY_ZLP = 6,
	PAY_ZING = 7,
	PAY_ATM = 8,
}

const CLAIMED_RESULT_CODE := {
	SUCCESS = 1,
	FAILED = -1,
	ALREADY_CLAIMED = -2,
	NOT_COMPLETED = -3,
	WRONG_ID = -4,
}

## the quiz page of the help popup
const QUIZ_STATUS := {
	IDLE = 1,
	PLAYING = 2,
	REPLAY = 3,
}


static func getIcon(id: int) -> String:
	match id:
		ID.READ_HELP_ZLP, ID.LINK_TO_ZLP, ID.PAY_ZLP:
			return "mission_icon_zl.png"
		ID.READ_HELP_ZING, ID.PAY_ZING:
			return "mission_icon_zng.png"
		ID.READ_HELP_ATM, ID.PAY_ATM:
			return "mission_icon_am.png"
		ID.QUIZ:
			return "mission_icon_quiz.png"
	return "mission_icon_zl.png"


## the channels with a payment guide (the shop's help button)
static func hasHelp(channelID: int) -> bool:
	return channelID == CHANNEL.ZLP or channelID == CHANNEL.ZING or channelID == CHANNEL.ATM

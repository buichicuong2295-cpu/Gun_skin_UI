## MemberShipConstants — ported from src/game/member-ship/MemberShipConstants.js (MEMBER_SHIP_CONSTANTS)
class_name MemberShipConstants
extends RefCounted

## MEMBER_ID: the rank's fixed id, to look up its name / assets. NOT for comparing ranks: Con Bang (7) is below
## Than Long (6); compare with the rank (MemberShipCardInfo.getRank / MemberShipData.getCurrentRank).
const MEMBER_ID := {
	NOT_AVAILABLE = 0, CA_HE = 1, NOC_VANG = 2, TIEN_CA_VANG = 3, THAN_MA = 4, THAN_TAI = 5, THAN_LONG = 6, CON_BANG = 7,
	CA_HO = 8,  # between Noc Vang and Tien Ca Vang by rank (25), the newest id is the biggest
}

const BENEFIT := {
	HOW_TO_PAY = 101,
	MAP_SAGA = 1,
	REFRESH_QUEST = 2,
	BUFF_EVENT_TOKEN = 3,
	BUFF_GOLD_LOGIN = 4,
	BUFF_GOLD_SUPPORT = 5,
	COST = 6,
	STREAK_KEEP = 13,
}

## DOWN_INSURED: still a rank down, but the old rank's insurance limited it (insuranceApplied of 4038 / 4039)
const RATING := {DOWN = 1, KEEP = 2, UP = 3, DOWN_INSURED = 4}

const REMAIN_DAY_TO_NOTIFY_EXTEND := 10
const EXTEND_POPUP_SHOW_SESSION_TIME := 2

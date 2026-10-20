## MapSagaConstants — ported from src/game/map-saga/MapSagaConstant.js (MapSagaConstants + MapSagaEvents)
class_name MapSagaConstants
extends RefCounted

const CONDITION := {
	"NONE": 0,
	"VIP_GOLD_AT_LEAST": 1,
	"VIP_PLATINUM_AT_LEAST": 2,
	"CATCH_WEALTH_FISH": 3,
	"CATCH_DRAGON": 4,
	"CATCH_KING_DRAGON": 5,
	"CATCH_BOSS_LION": 6,
	"CATCH_FOX": 7,
	"CATCH_PHOENIX": 8,
}

const ROOM_TYPE := {
	"NORMAL": 1,
	"MEMBER_SHIP": 2,
}

const EVENT_NAME := {
	"UNLOCK_CONDITION": "MapSagaUnlockConditionEvent",
}

## MapSagaEvents.UPDATE_INFO
const EVENT_UPDATE_INFO := "MapSagaUpdateInfo"

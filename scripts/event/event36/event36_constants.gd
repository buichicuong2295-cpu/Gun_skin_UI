## Event36Constants — ported from src/game/event/event36/Event36Constants.js
## Event names of the EventBus custom events, dive outcomes, result codes.
class_name Event36Constants
extends RefCounted

const Event := {
	UpdateInfo = "Event36:UpdateInfo",
	UpdateToken = "Event36:UpdateToken",
	PreviewBetLevelChanged = "Event36:PreviewBetLevelChanged",
	SearchCleared = "Event36:SearchCleared",
	ChestOpenStarted = "Event36:ChestOpenStarted",
	ChestOpenEarnScoreReady = "Event36:ChestOpenEarnScoreReady",
	ChestOpenFinished = "Event36:ChestOpenFinished",
	ShipDiveResponseFinished = "Event36:ShipDiveResponseFinished",
	MineDetectorUsed = "Event36:MineDetectorUsed",
	BuoyUsed = "Event36:BuoyUsed",
}

const DiveOutcome := {
	CONTINUE = 1,
	BUSTED = 2,
	SURFACED_BY_BUOY = 3,
	SURFACED_AT_MAX_TIER = 4,
}

const ResultCode := {
	OUT_OF_TOKEN = 4,
}


## toNumber(value, fallback): numbers stay numbers, null -> fallback, numeric strings are parsed
static func toNumber(value, fallback: float = 0) -> float:
	if value == null:
		return fallback
	if value is int or value is float:
		return float(value)
	if value is bool:
		return 1.0 if value else 0.0
	if value is String and (value as String).is_valid_float():
		return (value as String).to_float()
	return fallback


static func isBombDiveOutcome(outcome) -> bool:
	var o := int(toNumber(outcome))
	return o == DiveOutcome.BUSTED or o == DiveOutcome.SURFACED_BY_BUOY

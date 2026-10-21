## LuckyStarConstants — ported from src/game/luckyStar/LuckyStarConstants.js (+ LuckyStarUtils)
## The lucky star ("Ngôi sao hy vọng") quest: catch N of a fish with a gun power within a time limit for gifts.
## Statuses, the fish that follow the active map, icon scales; + the helpers of other modules it needs
## (RoomUtil.gunPowerToGunInfo, Utility.milToTimeTourFormat).
class_name LuckyStarConstants
extends RefCounted

## STATUS
const STATUS_WAITING := 0
const STATUS_IN_PROGRESS := 1
const STATUS_COMPLETE := 2
const STATUS_FAIL := 3
const STATUS_END := 4
const STATUS_WAIT_TO_NEXT := 5

## fish replaced by the active map's unique fish
const EXTEND_FISH := [RoomConstants.FishType.FISH_CATHANTAI]
const GUN_POWER_WITH_BIG_POPUP := 20000


## LuckyStarUtils.getScaleIcon
static func getScaleIcon(id: int) -> float:
	match id:
		ItemConstants.ITEM_ID.GOLD:
			return 0.7
		ItemConstants.ITEM_ID.MEDAL:
			return 0.9
	return 1.0


## RoomUtil.gunPowerToGunInfo: the first super mode whose multiplier brings the power to <= 10000
## -> {gunId, gunModeId, gunModeValue, normalizeGunPower}
static func gunPowerToGunInfo(gunPower: int) -> Dictionary:
	var superModeId := RoomConstants.GunModeId.NORMAL
	var superModeValue := 1
	var modes: Array = RoomModule.getInstance().getListSuperMode()
	var normalized := float(gunPower)
	for i in modes.size():
		var mode := absi(int(modes[i]))
		if mode <= 0:
			continue
		normalized = float(gunPower) / mode
		if normalized <= 10000:
			superModeId = i
			superModeValue = mode
			break
	var gunId := RoomModule.getInstance().getGunClientID(int(normalized))
	return {"gunId": gunId, "gunModeId": superModeId, "gunModeValue": superModeValue, "normalizeGunPower": int(normalized)}


## Utility.milToTimeTourFormat(totalSec, isHideDay, isHideHour)
static func milToTimeTourFormat(totalSec: float, isHideDay: bool = false, isHideHour: bool = false) -> String:
	var t := int(max(totalSec, 0))
	var second := t % 60
	var minute := t / 60 % 60
	var hour := t / 3600 % 24
	var day := t / 86400
	var hms := "%02d:%02d:%02d" % [hour, minute, second]
	if day > 0:
		return "%d %s %s" % [day, Localization.text("day_text"), hms]
	if isHideDay:
		if hour > 0:
			return hms
		if isHideHour:
			return "%02d:%02d" % [minute, second]
	return hms

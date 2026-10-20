## TimeUtil — ported subset of src/utils/TimeUtil.js (+ GameUtils.formatCountdownTime / formatCountdownTime2)
## JS TimeUtil.getInstance().x(...) -> TimeUtil.x(...)
class_name TimeUtil
extends RefCounted


static func now() -> float:
	return Time.get_unix_time_from_system()


static func _pad(v: int) -> String:
	return ("0" + str(v)) if v < 10 else str(v)


static func toHHMMSS(seconds: float) -> String:
	if seconds <= 0:
		return "00:00:00"
	var second := int(floor(fmod(seconds, 60)))
	var minute := int(floor(fmod(seconds / 60, 60)))
	var hour := int(floor(seconds / 3600))
	return _pad(hour) + ":" + _pad(minute) + ":" + _pad(second)


static func toMMSS(seconds: float) -> String:
	if seconds <= 0:
		return "00:00"
	var second := int(floor(fmod(seconds, 60)))
	var minute := int(floor(fmod(seconds / 60, 60)))
	return _pad(minute) + ":" + _pad(second)


static func toDDHH(seconds: float) -> String:
	if GC.DEFAULT_LANGUAGE == LangsConfig.TW:
		return toDDHH_TW(seconds)
	if seconds <= 0:
		return "0d0h"
	var day := int(floor(seconds / 86400))
	var hour := int(floor(fmod(seconds / 3600, 24)))
	return _pad(day) + "d " + _pad(hour) + "h"


static func toDDHH_TW(seconds: float) -> String:
	var strDay := "0"
	var strHour := "0"
	if seconds > 0:
		strDay = _pad(int(floor(seconds / 86400)))
		strHour = _pad(int(floor(fmod(seconds / 3600, 24))))
	return strDay + Localization.text("day_text") + " " + strHour + Localization.text("hour_text")


static func getSecondsLeft(expiredTimeSec: float) -> float:
	return expiredTimeSec - now()


static func isExpired(expiredTimeSec: float) -> bool:
	return now() >= expiredTimeSec


## GameUtils.formatCountdownTime
static func formatCountdownTime(seconds: float) -> String:
	return toDDHH(seconds) if floor(seconds / 86400) > 0 else toHHMMSS(seconds)


## GameUtils.formatCountdownTime2
static func formatCountdownTime2(seconds: float) -> String:
	if floor(seconds / 86400) > 0:
		return toDDHH(seconds)
	if floor(seconds / 3600) > 0:
		return toHHMMSS(seconds)
	return toMMSS(seconds)


## TimeUtil.formatDurationTime(seconds, maxUnit): "1 day 2 hours", at most maxUnit units, always at least one
static func formatDurationTime(seconds: float, maxUnit: int = 4) -> String:
	var day := int(floor(seconds / 86400))
	var hour := int(floor(fmod(seconds / 3600, 24)))
	var minute := int(floor(fmod(seconds, 3600) / 60))
	var second := int(floor(fmod(seconds, 60)))
	var parts := []
	if day > 0:
		parts.append(str(day) + " " + Localization.text("day_text"))
	if hour > 0 and parts.size() < maxUnit:
		parts.append(str(hour) + " " + Localization.text("hour_text"))
	if minute > 0 and parts.size() < maxUnit:
		parts.append(str(minute) + " " + Localization.text("minute_text"))
	if parts.size() < 1 or (second > 0 and parts.size() < maxUnit):
		parts.append(str(second) + " " + Localization.text("second_text"))
	var res := " ".join(parts)
	if GC.DEFAULT_LANGUAGE == LangsConfig.SA:
		var words := res.split(" ")
		words.reverse()
		res = " ".join(words)
	return res

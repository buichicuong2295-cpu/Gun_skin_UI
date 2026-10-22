## GuildContributeConfigData — ported from src/game/guild/data/GuildContributeConfigData.js (+ GuildWeeklyContributeData
## and GuildContributeConfigItemInfo.js as inner classes WeeklyContributeData / ItemInfo)
## Contributions: daily count / limit, the contribute types (cost, point, free count), the guild's weekly exp goal and
## warnings, last week's exp, the members' weekly points.
class_name GuildContributeConfigData
extends RefCounted

var _limitPerDay := 0
var _dailyCount := 0
var _contributeItems: Array = []  # ItemInfo
var _guildWeeklyContrib = null  # WeeklyContributeData
var _lastGuildWeeklyExpCnt := 0
var _lastGuildWeeklyExpMax := 0
var _topWeeklyContributeMap: Dictionary = {}  # userId -> point


## ica.proto.guild.ResponseGuildContributeInfo
static func parseFromFlatObj(o: Dictionary) -> GuildContributeConfigData:
	var info := GuildContributeConfigData.new()
	info.setDailyCount(int(o.get("dailyCount", 0)))
	info.setLimitPerDay(int(o.get("limitPerDay", 0)))
	var byId := {}
	var items := []
	for t in o.get("contribType", []):
		if t == null or t.is_empty():
			continue
		var it := ItemInfo.parseFromFlatObj(t)
		byId[it.getId()] = it
		items.append(it)
	info.setContributeItems(items)
	for f in o.get("free", []):
		var it = byId.get(int(f.get("id", 0)))
		if it:
			it.setFreeCnt(int(f.get("count", 0)))
	if o.get("guildWeeklyContrib") != null:
		info.setGuildWeeklyContrib(WeeklyContributeData.parseFromFlatObj(o["guildWeeklyContrib"]))
	if o.get("lastExp") != null:
		info.setLastGuildWeeklyExpCnt(int(o["lastExp"].get("current", 0)))
		info.setLastGuildWeeklyExpMax(int(o["lastExp"].get("max", 0)))
	var top := {}
	for w in o.get("topWeeklyContribute", []):
		top[int(w.get("userID", 0))] = float(w.get("point", 0))
	info.setTopWeeklyContributeMap(top)
	return info


func getLimitPerDay() -> int: return _limitPerDay
func setLimitPerDay(value: int) -> void: _limitPerDay = value
func getDailyCount() -> int: return _dailyCount
func setDailyCount(value: int) -> void: _dailyCount = value
func getContributeItems() -> Array: return _contributeItems
func setContributeItems(value: Array) -> void: _contributeItems = value
func getGuildWeeklyContrib(): return _guildWeeklyContrib
func setGuildWeeklyContrib(value) -> void: _guildWeeklyContrib = value
func getLastGuildWeeklyExpCnt() -> int: return _lastGuildWeeklyExpCnt
func setLastGuildWeeklyExpCnt(value: int) -> void: _lastGuildWeeklyExpCnt = value
func getLastGuildWeeklyExpMax() -> int: return _lastGuildWeeklyExpMax
func setLastGuildWeeklyExpMax(value: int) -> void: _lastGuildWeeklyExpMax = value
func getTopWeeklyContributeMap() -> Dictionary: return _topWeeklyContributeMap
func setTopWeeklyContributeMap(value: Dictionary) -> void: _topWeeklyContributeMap = value


func hasReachLimit() -> bool:
	return _dailyCount >= _limitPerDay


func hasFreeCount() -> bool:
	return _contributeItems.any(func(i): return i.getFreeCnt() > 0)


func onContribute(contributeItemId: int) -> void:
	_dailyCount += 1
	for it in _contributeItems:
		if it.getId() == contributeItemId:
			it.decreaseFreeCnt()
			return


func addContributePoint(point: float) -> void:
	var me := GuildUtils.myUserId()
	_topWeeklyContributeMap[me] = float(_topWeeklyContributeMap.get(me, 0)) + point
	if _guildWeeklyContrib:
		_guildWeeklyContrib.addExp(point)


## GuildWeeklyContributeData: the guild's weekly exp goal; missing it gives a warning (too many = guild deleted)
class WeeklyContributeData extends RefCounted:
	var _curExp := 0.0
	var _maxExp := 0.0
	var _warningCnt := 0
	var _warningMax := 0
	var _lastExpCnt := 0
	var _lastExpMax := 0
	var _resetTimeMs := 0.0

	## ica.proto.guild.GuildWeeklyContribute
	static func parseFromFlatObj(o: Dictionary) -> WeeklyContributeData:
		var info := WeeklyContributeData.new()
		var exp_: Dictionary = o.get("exp") if o.get("exp") != null else {}
		var warning: Dictionary = o.get("warning") if o.get("warning") != null else {}
		info.setCurExp(float(exp_.get("current", 0)))
		info.setMaxExp(float(exp_.get("max", 0)))
		info.setWarningCnt(int(warning.get("current", 0)))
		info.setWarningMax(int(warning.get("max", 0)))
		info.setResetTimeMs(float(o.get("resetTimeMs", 0)))
		return info

	func getCurExp() -> float: return _curExp
	func setCurExp(value: float) -> void: _curExp = value
	func getMaxExp() -> float: return _maxExp
	func setMaxExp(value: float) -> void: _maxExp = value
	func getWarningCnt() -> int: return _warningCnt
	func setWarningCnt(value: int) -> void: _warningCnt = value
	func getWarningMax() -> int: return _warningMax
	func setWarningMax(value: int) -> void: _warningMax = value
	func getLastExpCnt() -> int: return _lastExpCnt
	func setLastExpCnt(value: int) -> void: _lastExpCnt = value
	func getLastExpMax() -> int: return _lastExpMax
	func setLastExpMax(value: int) -> void: _lastExpMax = value
	func getResetTimeMs() -> float: return _resetTimeMs
	func setResetTimeMs(value: float) -> void: _resetTimeMs = value
	func addExp(e: float) -> void: _curExp += e
	func hasReachMaxExp() -> bool: return _curExp >= _maxExp
	func hasReachWarningCnt() -> bool: return _warningCnt >= _warningMax
	func getRemainWarningCnt() -> int: return maxi(0, _warningMax - _warningCnt)


## GuildContributeConfigItemInfo: one contribute type (item, cost, point, free count)
class ItemInfo extends RefCounted:
	var _id := 0
	var _itemId := 0
	var _cost := 0.0
	var _point := 0.0
	var _freeCnt := 0

	## ica.proto.guild.ContributeType
	static func parseFromFlatObj(o: Dictionary) -> ItemInfo:
		var info := ItemInfo.new()
		info.setId(int(o.get("id", 0)))
		info.setItemId(int(o.get("itemId", 0)))
		info.setCost(float(o.get("cost", 0)))
		info.setPoint(float(o.get("point", 0)))
		return info

	func getId() -> int: return _id
	func setId(value: int) -> void: _id = value
	func getItemId() -> int: return _itemId
	func setItemId(value: int) -> void: _itemId = value
	func getCost() -> float: return _cost
	func setCost(value: float) -> void: _cost = value
	func getPoint() -> float: return _point
	func setPoint(value: float) -> void: _point = value
	func getFreeCnt() -> int: return _freeCnt
	func setFreeCnt(value: int) -> void: _freeCnt = value

	func decreaseFreeCnt() -> void:
		if _freeCnt > 0:
			_freeCnt -= 1

	func isFree() -> bool: return _freeCnt > 0

## EventManager — ported from src/game/lobby/logic/EventManager.js (+ LobbyScene.getEventIcon)
## Which events the lobby shows (EventInfoObject = {id, time, reddot, active}), their data by id / token id.
## Only ported events have data here; the others return null until they are ported (they are hidden like events the
## server has turned off). TODO: CARD_COLLECTION, PICK_LUCK and the other events.
class_name EventManager
extends RefCounted

const EID := EventConstant.EVENT_ID
const IID := ItemConstants.ITEM_ID

static var _instance: EventManager = null

var _eventMenu = null  # EventMenu (Type.Event)
var _featureMenu = null  # EventMenu (Type.Feature)


static func getInstance() -> EventManager:
	if _instance == null:
		_instance = EventManager.new()
		ItemHint.eventNameByToken = _instance.getEventNameByToken
	return _instance


func getEventMenu(): return _eventMenu if is_instance_valid(_eventMenu) else null
func setEventMenu(eventMenu) -> void: _eventMenu = eventMenu
func getFeatureMenu(): return _featureMenu if is_instance_valid(_featureMenu) else null
func setFeatureMenu(featureMenu) -> void: _featureMenu = featureMenu


func setMenuType(menu, type: int) -> void:
	match type:
		EventMenu.Type.Event:
			_eventMenu = menu
		EventMenu.Type.Feature:
			_featureMenu = menu


## @return EventInfoObject or null
func getEventInfo(eventId: int):
	var eventData := getEventDataById(eventId)
	if eventData and eventData.isAvailable():
		var time = eventData.getTimeLeft()
		if eventId == EID.EVENT_36 and eventData.has_method("isRanking") and eventData.isRanking():
			time = -1
		return {"id": eventId, "time": time, "reddot": eventData.hasReddot()}
	if eventId == EID.EVENT_ALL:
		return getLastEventInfo()
	match eventId:
		EID.SKIN_PUZZLE_DEMO:
			return {"id": eventId, "reddot": false}
		EID.STREAK:
			if StreakManager.getInstance().isEnabled():
				return {"id": EID.STREAK, "reddot": StreakManager.getInstance().hasRedDot()}
		EID.LUCKY_STAR:
			var ls := LuckyStarManager.getInstance()
			var reddot := UnlockFeatureData.getInstance().checkRedDotFeature(UnlockFeatureData.FEATURE_ID.HOPE_STAR)
			var info := ls.getLuckyStarInfo()
			var serverTime := SystemModule.getInstance().getTimeServer() / 1000.0
			if info:
				info.updateStatus()
				if info.getStatus() in [LuckyStarConstants.STATUS_WAITING, LuckyStarConstants.STATUS_IN_PROGRESS]:
					var remain := -1.0
					if info.isStarted():
						remain = info.getExpireTime() - serverTime
					return {"id": eventId, "time": remain, "reddot": reddot, "active": true}
			else:
				var nextInfo := ls.getLuckyStarNextInfo()
				if nextInfo:
					return {"id": eventId, "time": nextInfo.getCoolDown() - serverTime, "reddot": reddot, "active": false}
		EID.EVENT_01:
			var acc := AccumulatePayModule.getInstance()
			if acc.haveAccumulate():
				return {"id": eventId, "time": acc.getRemainTime(), "reddot": acc.haveReddot()}
	# TODO: CARD_COLLECTION branch (module not ported yet)
	return null


func getLastEventInfo():
	var eventsInfo := getEvents()
	if eventsInfo.is_empty():
		return null
	var hasReddot := false
	# Array.reduce(fn) without an initial value: the first element starts the fold
	var nearest: Dictionary = eventsInfo[0]
	for i in range(1, eventsInfo.size()):
		var event1: Dictionary = nearest
		var event2: Dictionary = eventsInfo[i]
		hasReddot = hasReddot or event1["reddot"] or event2["reddot"]
		if EventConstant.EVENT_HAS_RANKING.has(event1["id"]) and event1["time"] < 0:
			nearest = event2
		elif EventConstant.EVENT_HAS_RANKING.has(event2["id"]) and event2["time"] < 0:
			nearest = event1
		else:
			nearest = event1 if event1["time"] < event2["time"] else event2
	return {"id": EID.EVENT_ALL, "time": nearest["time"], "reddot": hasReddot}


## @return EventInfoObject[]
func getIcons(type: int) -> Array:
	var eventIds := []
	match type:
		EventMenu.Type.Event:
			eventIds = [EID.EVENT_ALL]
		EventMenu.Type.Feature:
			eventIds = [EID.STREAK, EID.PICK_LUCK, EID.PROPHECY, EID.CARD_COLLECTION]
			if OS.is_debug_build():
				eventIds.append(EID.SKIN_PUZZLE_DEMO)
	var events := []
	for eventId in eventIds:
		var info = getEventInfo(eventId)
		if info:
			events.append(info)
	return events


## @return EventInfoObject[]
func getEvents() -> Array:
	var events := []
	for eventId in [EID.EVENT_01, EID.EVENT_22, EID.EVENT_21, EID.EVENT_16, EID.EVENT_23, EID.EVENT_24,
			EID.EVENT_25, EID.EVENT_27, EID.EVENT_28, EID.EVENT_37, EID.EVENT_30, EID.EVENT_31, EID.EVENT_33, EID.EVENT_35,
			EID.EVENT_36]:
		var info = getEventInfo(eventId)
		if info:
			events.append(info)
	return events


func refreshMenu() -> void:
	refreshEventMenu()
	refreshFeatureMenu()


func refreshEventMenu() -> void:
	if getEventMenu():
		_eventMenu.loadEvents(getIcons(EventMenu.Type.Event), false)


func refreshFeatureMenu() -> void:
	if getFeatureMenu():
		_featureMenu.loadEvents(getIcons(EventMenu.Type.Feature), false)


func refreshEvent(id: int) -> void:
	if getEventMenu():
		_eventMenu.refreshEvent(id)
	if getFeatureMenu():
		_featureMenu.refreshEvent(id)


## LobbyScene.getEventIcon(id) = LobbyScene.instance._eventMenu.getEventItem(id): the icon inside the all-events
## drop-down, or the all-events icon itself while the drop-down is closed
func getEventIcon(id: int):
	return getEventMenu().getEventItem(id) if getEventMenu() else null


func getEventDataById(eventId: int) -> RootEventData:
	match eventId:
		EID.EVENT_22:
			return Event22Data.getInstance()
		EID.EVENT_30:
			return Event30Manager.getInstance().getData()
		EID.EVENT_15:
			return Event15Data.getInstance()
		EID.EVENT_23:
			return Event23Manager.getInstance().getData()
		EID.EVENT_24:
			return Event24Manager.getInstance().getData()
		EID.EVENT_25:
			return Event25Data.getInstance()
		EID.EVENT_27:
			return Event27Manager.getInstance().getData()
		EID.EVENT_28:
			return Event28Manager.getInstance().getData()
		EID.EVENT_37:
			return Event37Manager.getInstance().getData()
		EID.EVENT_31:
			return Event31Data.getInstance()
		EID.EVENT_33:
			return Event33Manager.getInstance().getData()
		EID.EVENT_35:
			return Event35Manager.getInstance().getData()
		EID.EVENT_16:
			return Event16Data.getInstance()
		EID.EVENT_36:
			return _getEvent36Data()
		EID.PROPHECY:
			return ProphecyManager.getInstance().getData()
	return null


func getCurrentEventsHaveToken() -> Array:
	var havingTokenEvents := [EID.EVENT_16, EID.EVENT_21, EID.EVENT_22, EID.EVENT_28, EID.EVENT_27,
		EID.EVENT_37, EID.EVENT_30, EID.EVENT_33, EID.EVENT_35, EID.EVENT_36]
	var ids := []
	for event in getEvents():
		if event and havingTokenEvents.has(event["id"]):
			ids.append(event["id"])
	return ids


## tokens: EventGiftData[] (earnToken) or ItemGiftData[] (earnToken2) — same handling
func earnToken(tokens: Array) -> void:
	for tokenInfo in tokens:
		if tokenInfo:
			var data := getEventDataByTokenId(tokenInfo.getID())
			if data:
				data.earnToken(tokenInfo.getAmount())
	EventBus.dispatchCustomEvent(CustomEvent.EARN_TOKEN_EVENT)


func earnToken2(tokens: Array) -> void:
	earnToken(tokens)


func getEventDataByTokenId(tokenId: int) -> RootEventData:
	match tokenId:
		IID.EVENT_22_TOKEN:
			return Event22Data.getInstance()
		IID.EVENT_30_TOKEN:
			return Event30Manager.getInstance().getData()
		IID.EVENT_27_TOKEN, IID.EVENT_32_TOKEN:
			return Event27Manager.getInstance().getData()
		IID.EVENT_28_TOKEN:
			return Event28Manager.getInstance().getData()
		IID.EVENT_37_TOKEN:
			return Event37Manager.getInstance().getData()
		IID.EVENT_31_TOKEN:
			return Event31Data.getInstance()
		IID.EVENT_33_TOKEN:
			return Event33Manager.getInstance().getData()
		IID.EVENT_35_TOKEN:
			return Event35Manager.getInstance().getData()
		IID.EVENT16_FRUIT_BASKET:
			return Event16Data.getInstance()
		IID.EVENT_36_TOKEN:
			return _getEvent36Data()
	return null


## Event36Manager.getInstance().getData() — Event36 is ported by another session: looked up at run time so this file
## parses before it exists (returns null = event hidden until then)
func _getEvent36Data() -> RootEventData:
	var manager = getEvent36Manager()
	return manager.getData() if manager and manager.has_method("getData") else null


## Event36Manager.getInstance() or null (not ported yet)
static func getEvent36Manager():
	var c := NotifyUtil.globalClass("Event36Manager")
	return c.getInstance() if c else null


## RankingCommonModule.getInstance() or null (`typeof RankingCommonModule !== "undefined"`): ranking-common is ported
## by another session
static func getRankingCommonModule():
	var c := NotifyUtil.globalClass("RankingCommonModule")
	return c.getInstance() if c else null


## RankingCommonModule.getInstance().onEventT1InfoResponse() (Event28 / 30 / 31 info), when ported
static func notifyRankingCommonEventT1Info() -> void:
	var m = getRankingCommonModule()
	if m and m.has_method(&"onEventT1InfoResponse"):
		m.onEventT1InfoResponse()


## RankingCommonModule.getInstance().isEventT1InfoPending(), false when not ported
static func isRankingCommonEventT1InfoPending() -> bool:
	var m = getRankingCommonModule()
	return bool(m.isEventT1InfoPending()) if m and m.has_method(&"isEventT1InfoPending") else false


func getEventNameByToken(tokenId: int):
	match tokenId:
		IID.EVT04_TOKEN: return Localization.text("TXT_EVENT04")
		IID.EVENT15_PIGGY_TOKEN: return Localization.text("TXT_EVENT15")
		IID.EVENT_21_TOKEN: return Localization.text("TXT_EVENT21")
		IID.EVENT_22_TOKEN: return Localization.text("TXT_EVENT22")
		IID.EVENT_24_TICKET: return Localization.text("TXT_EVENT24")
		IID.EVENT_27_TOKEN, IID.EVENT_32_TOKEN: return Localization.text(Event27Manager.getInstance().getEventNameKey())
		IID.EVENT_28_TOKEN, IID.EVENT_37_TOKEN: return Localization.text("TXT_EVENT28")
		IID.EVENT_30_TOKEN, IID.EVENT_30_SUB_TOKEN: return Localization.text("TXT_EVENT30")
		IID.EVENT_31_TOKEN: return Localization.text("TXT_EVENT31")
		IID.EVENT_33_TOKEN, IID.EVENT_33_SUB_TOKEN: return Localization.text("TXT_EVENT33")
		IID.EVENT16_FRUIT_BASKET: return Event16Manager.getInstance().getConfig().getEventName()
		IID.EVENT_35_TOKEN: return Localization.text(Event35Data.getEventNameKey())
		IID.EVENT_36_TOKEN: return Localization.text("TXT_EVENT36")
	return null

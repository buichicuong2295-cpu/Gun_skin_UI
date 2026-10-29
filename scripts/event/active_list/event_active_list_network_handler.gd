## EventActiveListNetworkHandler — ported from src/game/event/active-list/EventActiveListNetworkHandler.js
## EVENT_ACTIVE_LIST_INFO: which events run now / are visible, and when to ask again. On lobby enter (or at the
## server's nextRefreshAt boundary while in the lobby) the info request of every visible / just-removed event is sent.
class_name EventActiveListNetworkHandler
extends RootNetworkHandler

const EID := EventConstant.EVENT_ID
const TEST_LOG_PREFIX := "[ActiveEventListTest]"

static var _instance: EventActiveListNetworkHandler = null

var _activeEventIds = null  # Array or null (no response yet)
var _visibleEventIds = null
var _nextRefreshAt: float = 0
var _bannerVisibleUntil: float = 0
var _timerGen := 0  # setTimeout handle: bump to cancel
var _menuTimerGen := 0
var _dirty := false
var _refreshInfoOnNextResponse := false
var _clearDirtyOnNextResponse := false


static func getInstance() -> EventActiveListNetworkHandler:
	if _instance == null:
		_instance = EventActiveListNetworkHandler.new()
	return _instance


func onDisconnect() -> void:
	_activeEventIds = null
	_visibleEventIds = null
	_nextRefreshAt = 0
	_bannerVisibleUntil = 0
	_dirty = false
	_refreshInfoOnNextResponse = false
	_clearDirtyOnNextResponse = false
	_clearTimer()
	_clearMenuRefreshTimer()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		ProtoCmd.EVENT_ACTIVE_LIST_INFO:
			onInfoResponse(Proto.decode("event_active_list.ResponseActiveEventListInfo", InPacket.new(data).getFlatBuffer()))
			return true
	return false


func refreshOnLobbyEnter() -> void:
	var now := _getNowSec()
	_log("lobby-enter", {"now": now, "nextRefreshAt": _nextRefreshAt, "dirty": _dirty})
	if not _nextRefreshAt:
		_sendInfoRequest(true, true)
		return
	if _dirty or now >= _nextRefreshAt:
		_sendInfoRequest(true, true)
		return
	_scheduleNextRefresh()


func _sendInfoRequest(refreshEventInfo: bool, clearDirtyOnResponse: bool) -> void:
	_refreshInfoOnNextResponse = refreshEventInfo
	_clearDirtyOnNextResponse = clearDirtyOnResponse
	_log("request-active-list", {"refreshEventInfo": refreshEventInfo, "clearDirtyOnResponse": clearDirtyOnResponse})
	sendProtobuf(ProtoCmd.EVENT_ACTIVE_LIST_INFO)


func onInfoResponse(response: Dictionary) -> void:
	var shouldRefreshInfo := _refreshInfoOnNextResponse
	var shouldClearDirty := _clearDirtyOnNextResponse
	var isFirstActiveListResponse: bool = _visibleEventIds == null and _activeEventIds == null
	var oldActiveEventIds: Array = _activeEventIds if _activeEventIds != null else []
	var oldVisibleEventIds: Array = _visibleEventIds if _visibleEventIds != null else oldActiveEventIds
	var newActiveEventIds: Array = response.get("activeEventIds", [])
	var newVisibleEventIds := _getVisibleEventIds(response, newActiveEventIds)
	var removedActiveEventIds := _getRemovedEventIds(oldActiveEventIds, newActiveEventIds)
	var removedVisibleEventIds := _getRemovedEventIds(oldVisibleEventIds, newVisibleEventIds)
	_refreshInfoOnNextResponse = false
	_clearDirtyOnNextResponse = false
	if shouldClearDirty:
		_dirty = false
	_activeEventIds = newActiveEventIds
	_visibleEventIds = newVisibleEventIds
	_nextRefreshAt = float(response.get("nextRefreshAt", 0))
	_bannerVisibleUntil = float(response.get("bannerVisibleUntil", 0))
	_log("response-active-list", {"activeEventIds": newActiveEventIds, "visibleEventIds": newVisibleEventIds,
		"nextRefreshAt": _nextRefreshAt, "shouldRefreshInfo": shouldRefreshInfo})
	_scheduleNextRefresh()
	_cleanupEventCollectMilestones(removedActiveEventIds)
	if shouldRefreshInfo:
		_requestEventInfos(_mergeEventIds(newVisibleEventIds, removedVisibleEventIds))
		if not isFirstActiveListResponse:
			_scheduleLobbyMenuRefresh()


func getActiveEventIds() -> Array:
	return _activeEventIds if _activeEventIds != null else []


func getVisibleEventIds() -> Array:
	return _visibleEventIds if _visibleEventIds != null else []


func _scheduleNextRefresh() -> void:
	_clearTimer()
	if not _nextRefreshAt:
		_log("schedule-skip", {"reason": "missing-next-refresh"})
		return
	var delay: float = max(0.0, _nextRefreshAt - _getNowSec())
	var gen := _timerGen
	(Engine.get_main_loop() as SceneTree).create_timer(delay).timeout.connect(func():
		if gen != _timerGen:
			return
		_timerGen += 1
		if ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY:
			_log("boundary-hit-lobby")
			_sendInfoRequest(true, true)
		else:
			_dirty = true
			_log("boundary-hit-non-lobby")
			_sendInfoRequest(false, false))


func _clearTimer() -> void:
	_timerGen += 1


func _clearMenuRefreshTimer() -> void:
	_menuTimerGen += 1


func _getNowSec() -> float:
	var serverTime := SystemModule.getInstance().getTimeServer()
	if serverTime > 0:
		return serverTime * 0.001 if serverTime > 10000000000 else serverTime
	return TimeUtil.now()


static func _getRemovedEventIds(oldEventIds: Array, newEventIds: Array) -> Array:
	return oldEventIds.filter(func(eventId): return not newEventIds.has(eventId))


static func _getAddedEventIds(oldEventIds: Array, newEventIds: Array) -> Array:
	return newEventIds.filter(func(eventId): return not oldEventIds.has(eventId))


static func _getVisibleEventIds(response: Dictionary, activeEventIds: Array) -> Array:
	var visible: Array = response.get("visibleEventIds", [])
	return visible if not visible.is_empty() else activeEventIds


static func _mergeEventIds(first: Array, second: Array) -> Array:
	var eventIds := []
	for ids in [first, second]:
		for eventId in ids:
			if not eventIds.has(eventId):
				eventIds.append(eventId)
	return eventIds


func _requestEventInfos(eventIds: Array) -> void:
	var requested := {}
	for eventId in eventIds:
		if requested.has(eventId):
			continue
		requested[eventId] = true
		_log("request-event-info", {"eventId": eventId})
		_requestEventInfo(int(eventId))


## (14 is not used)
func _requestEventInfo(eventId: int) -> void:
	match eventId:
		EID.EVENT_01:
			AccumulatePayModule.getInstance().sendInfoRequest()
			return
		EID.EVENT_22:
			Event22NetworkHandler.getInstance().sendInfoRequest()
			return
		EID.EVENT_25:
			Event25Manager.getInstance().getNetworkHandler().sendInfoRequest()
			return
		EID.EVENT_30:
			Event30Manager.getInstance().getNetwork().sendInfoRequest()
			return
		EID.EVENT_27:
			Event27Manager.getInstance().getNetwork().sendInfoRequest()
			return
		EID.EVENT_28:
			Event28Manager.getInstance().getNetwork().sendInfoRequest()
			return
		EID.EVENT_37:
			Event37Manager.getInstance().getNetwork().sendInfoRequest()
			return
		EID.EVENT_31:
			Event31NetworkHandler.getInstance().sendInfoRequest()
			return
		EID.EVENT_33:
			Event33Manager.getInstance().getNetwork().sendInfoRequest()
			return
		EID.EVENT_35:
			Event35Manager.getInstance().getNetwork().sendInfoRequest()
			return
		EID.EVENT_16:
			Event16NetworkHandler.getInstance().sendInfoRequest()
			return
	_log("request-event-info-skip", {"eventId": eventId, "reason": "no-client-handler"})


## the room's item collector loses the milestones of the events that stopped
func _cleanupEventCollectMilestones(eventIds: Array) -> void:
	for itemId in _getCollectMilestoneItemIds(eventIds):
		_log("remove-collect-milestone", {"itemId": itemId})
		FreemodeData.getInstance().removeMilestone(itemId)


func _getCollectMilestoneItemIds(eventIds: Array) -> Array:
	var itemIds := []
	for eventId in eventIds:
		var ids := []
		match int(eventId):
			EID.EVENT_27:
				ids = [ItemConstants.ITEM_ID.EVENT_27_TOKEN, ItemConstants.ITEM_ID.EVENT_32_TOKEN]
			EID.EVENT_33:
				ids = [ItemConstants.ITEM_ID.EVENT_33_TOKEN]
		for id in ids:
			if not itemIds.has(id):
				itemIds.append(id)
	return itemIds


func _scheduleLobbyMenuRefresh() -> void:
	_clearMenuRefreshTimer()
	var gen := _menuTimerGen
	(Engine.get_main_loop() as SceneTree).create_timer(1.0).timeout.connect(func():
		if gen != _menuTimerGen:
			return
		if ScreenMgr.getCurScreenId() != ScreenMgr.SCREEN_ID.LOBBY:
			_log("menu-refresh-skip", {"reason": "not-lobby"})
			return
		var layer = ScreenMgr.getCurrScreen()  # MainMenuManager.getMainMenuLayer()
		if is_instance_valid(layer) and layer.has_method("loadEvents"):
			layer.loadEvents()
		else:
			EventManager.getInstance().refreshMenu())


## Mail box "Sự kiện Hot" widget stays visible only within the 24h window (tunable server-side) from the start of
## the current cycle. Server owns the deadline; do not hardcode a duration client-side.
func isHotEventBannerVisible() -> bool:
	if not _bannerVisibleUntil:
		return false
	return _getNowSec() < _bannerVisibleUntil


## @return epoch seconds, 0 if unset / info not loaded yet
func getBannerVisibleUntil() -> float:
	return _bannerVisibleUntil


func _log(label: String, data = null) -> void:
	if OS.is_debug_build():
		print(TEST_LOG_PREFIX, " ", label, " ", data if data != null else "")

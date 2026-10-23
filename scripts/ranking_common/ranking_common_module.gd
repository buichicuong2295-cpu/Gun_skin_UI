## RankingCommonModule — ported from src/game/ranking-common/RankingCommonModule.js
## The ranking hub: RANKING_INFO says which rankings to show (tabs) and which one leads (the lobby icon); each type
## is available when its feature is unlocked and has a table (royal: users, free mode: a rank list, NocIndex:
## users, guild: no guild yet or league guilds, event T1: the running event 28 / 30 / 31 / 36 with a ranking,
## endless boss: a table / reward / users). The red dots, the remaining times and the ranks come from the features.
## createRankingView(type) builds the feature's own ranking view to embed in RankingCommonPopup; when a type has
## none, openExternalRanking(type) opens the feature itself.
## The guild and event modules are looked up at run time (other sessions port them; no compile dependency), like
## the JS `typeof X !== "undefined"` guards; the "embedding" hints of a view are set as metas (rc_*) on it.
## Resources are all local here: the JS loaders (ResourceDownloader / LoaderJS / sprite sheets) call back at once.
class_name RankingCommonModule
extends RefCounted

const T := ProtoEnum.ranking.RankingType
const NOC_INDEX_REQUIRED_LEVEL := 220
const EVENT_T1_IDS := [28, 30, 31, 36]

static var _instance: RankingCommonModule = null
static var _classCache: Dictionary = {}

var _data: RankingCommonData = null
var _network: RankingCommonNetworkHandler = null
var _icon: Control = null
var _popup: Control = null
var _eventT1InfoPending := false


static func getInstance() -> RankingCommonModule:
	if _instance == null:
		_instance = RankingCommonModule.new()
	return _instance


func _init() -> void:
	_data = RankingCommonData.new()
	_network = RankingCommonNetworkHandler.getInstance()


func clearLogin() -> void:
	_data.clear()
	_icon = null
	_popup = null
	_eventT1InfoPending = false


func getNetwork() -> RankingCommonNetworkHandler: return _network
func getData() -> RankingCommonData: return _data
func setIcon(icon: Control) -> void: _icon = icon
func getIcon() -> Control: return _icon if is_instance_valid(_icon) else null
func setPopup(popup: Control) -> void: _popup = popup
func getPopup() -> Control: return _popup if is_instance_valid(_popup) and _popup.is_inside_tree() else null


# ──────────────────────── run-time lookups (JS typeof guards) ────────────────────────

## a global class by name, null when it is not ported (or does not compile)
static func findClass(className: String) -> Script:
	if not _classCache.has(className):
		_classCache[className] = NotifyUtil.globalClass(className)
	return _classCache[className]


## X.getInstance() of a run-time class, or null
static func findInstance(className: String) -> Object:
	var c := findClass(className)
	return c.call(&"getInstance") if c else null


## obj[method](...args) when it has it (cc.isFunction(obj.method)), else null
static func callIf(obj, method: StringName, args: Array = []):
	if obj is Object and is_instance_valid(obj) and (obj as Object).has_method(method):
		return (obj as Object).callv(method, args)
	return null


static func hasFn(obj, method: StringName) -> bool:
	return obj is Object and is_instance_valid(obj) and (obj as Object).has_method(method)


# ──────────────────────── types ────────────────────────

func getPriorityType() -> int:
	return _data.getPriorityType()


func getDisplayTypes() -> Array:
	return _data.getDisplayTypes()


func getAvailableDisplayTypes() -> Array:
	return getDisplayTypes().filter(func(t): return isDisplayTypeAvailable(t))


## the priority type when available, else the first available type, else null (no icon)
func getAvailablePriorityType():
	var priority := getPriorityType()
	if isDisplayTypeAvailable(priority):
		return priority
	var types := getAvailableDisplayTypes()
	return types[0] if not types.is_empty() else null


func isDisplayTypeAvailable(type) -> bool:
	if type == null or not _isDisplayTypeUnlocked(type):
		return false
	match type:
		T.Royal:
			return _hasRoyalRanking()
		T.FreeMode:
			return _hasFreeModeRanking()
		T.NocIndex:
			return _hasNocIndexRanking()
		T.Guild:
			return _hasGuildRanking()
		T.EventT1:
			return not getCurrentEventT1RankingInfo().is_empty()
		T.EndlessBossPower, T.EndlessBossMemberShip:
			return _hasEndlessBossRanking(type)
	return false


func _isDisplayTypeUnlocked(type) -> bool:
	match type:
		T.NocIndex:
			return isNocIndexUnlocked()
		T.Guild:
			return isGuildUnlocked()
		T.EndlessBossPower, T.EndlessBossMemberShip:
			return isEndlessBossUnlocked()
	return true


func isNocIndexUnlocked() -> bool:
	if not SystemModule.isOn("NOCINDEX_FEATURE_ENABLED"):
		return false
	var me := LobbyModule.getInstance().getMyUserInfo()
	return int(me.get("levelReborn", 0)) > 0 or int(me.get("level", 0)) >= NocIndexConstants.RequiredLevel


func isGuildUnlocked() -> bool:
	var manager := findInstance("GuildManager")
	if manager == null:
		return true
	var info = callIf(manager, &"getGuildCommonInfo")
	if hasFn(info, &"isUnlockFeature"):
		return bool(info.isUnlockFeature())
	var unlocked = callIf(manager, &"isUnlockFeature")
	return bool(unlocked) if unlocked != null else true


func isEndlessBossUnlocked() -> bool:
	return EndlessBossManager.getInstance().isUnlocked()


func _getUserRebornLevel() -> int:
	return int(LobbyModule.getInstance().getMyUserInfo().get("levelReborn", 0))


# ──────────────────────── event T1 (event 28 / 30 / 31 / 36) ────────────────────────

## {eventId, data} of the first running T1 event, {} when none (or the hub does not list EventT1)
func getCurrentEventT1Info() -> Dictionary:
	if RankingCommonCheat.enabled:
		var cheatId := RankingCommonCheat.getEventT1EventId()
		return {eventId = cheatId, data = _getEventT1DataByEventId(cheatId)}
	if not _hasRankingType(T.EventT1):
		return {}
	for eventId in EVENT_T1_IDS:
		var data = _getEventT1DataByEventId(eventId)
		if _isEventT1DataAvailable(data):
			return {eventId = eventId, data = data}
	return {}


## the running T1 event that has a ranking table, {} when none
func getCurrentEventT1RankingInfo() -> Dictionary:
	var info := getCurrentEventT1Info()
	return info if not info.is_empty() and _hasEventT1Ranking(info.data) else {}


func getCurrentEventT1EventId() -> int:
	return int(getCurrentEventT1Info().get("eventId", 0))


func getCurrentEventT1Data():
	return getCurrentEventT1Info().get("data")


func getCurrentEventT1RankingEventId() -> int:
	return int(getCurrentEventT1RankingInfo().get("eventId", 0))


func getCurrentEventT1RankingData():
	return getCurrentEventT1RankingInfo().get("data")


func getCurrentEventT1ResourceEventId() -> int:
	var id := getCurrentEventT1RankingEventId()
	return id if id else getCurrentEventT1EventId()


func _getEventT1DataByEventId(eventId: int):
	match eventId:
		28:
			return callIf(findInstance("Event28Manager"), &"getData")
		30:
			return callIf(findInstance("Event30Manager"), &"getData")
		31:
			return findInstance("Event31Data")
		36:
			return callIf(findInstance("Event36Manager"), &"getData")
	return null


func _isEventT1DataAvailable(data) -> bool:
	if hasFn(data, &"isAvailable"):
		return bool(data.isAvailable())
	if hasFn(data, &"isEnabled"):
		return bool(data.isEnabled())
	return false


func _hasEventT1Ranking(data) -> bool:
	if data == null:
		return false
	if hasFn(data, &"hasRanking"):
		return bool(data.hasRanking())
	var users = null
	if hasFn(data, &"getUsersRanking"):
		users = data.getUsersRanking()
	elif hasFn(data, &"getRankingUsers"):
		users = data.getRankingUsers()
	return users is Array and not (users as Array).is_empty()


func _markEventT1InfoPending() -> void:
	_eventT1InfoPending = true


## an event 28 / 30 / 31 / 36 info response (EventManager.notifyRankingCommonEventT1Info): the tab's time and the
## red dot wait for it after the hub asked the event info
func onEventT1InfoResponse() -> void:
	if not _eventT1InfoPending:
		return
	_eventT1InfoPending = false
	refreshReddot()


func isEventT1InfoPending() -> bool:
	return _eventT1InfoPending


func _hasRankingType(type: int) -> bool:
	return getDisplayTypes().has(type)


# ──────────────────────── data ────────────────────────

## ranking.CommonRankingInfo of the royal ranking (null before RANKING_DETAIL_INFO)
func getRoyalCommonInfo():
	return _data.getRoyalCommonInfo()


func hasInfo() -> bool:
	return _data.hasInfo()


func hasAnyReddot() -> bool:
	return getDisplayTypes().any(func(t): return hasReddotByType(t))


func hasReddotByType(type) -> bool:
	match type:
		T.Royal:
			var info = getRoyalCommonInfo()
			return info is Dictionary and bool(info.get("hasReward", false))
		T.FreeMode:
			return RankingNewModule.getInstance().hasReward()
		T.NocIndex:
			return NocIndexData.getInstance().getPendingDailyRankingReward() != null
		T.Guild:
			return _hasGuildRankingReddot()
		T.EventT1:
			return _hasEventT1RankingReddot()
		T.EndlessBossPower, T.EndlessBossMemberShip:
			return _hasEndlessBossRankingReddot(type)
	return false


## the red dots / times changed: the icon and the popup sync
func refreshReddot() -> void:
	EventBus.dispatchCustomEvent(RankingCommonConstants.Event.Reddot)
	callIf(getIcon(), &"updateInfo")
	callIf(getPopup(), &"syncData")


func _hasRoyalRanking() -> bool:
	var info = getRoyalCommonInfo()
	return info is Dictionary and not (info.get("users", []) as Array).is_empty()


func _hasFreeModeRanking() -> bool:
	return RankingNewModule.getInstance().hasRankList()


func _hasNocIndexRanking() -> bool:
	return not NocIndexData.getInstance().getUsersRanking().is_empty()


func _hasGuildRanking() -> bool:
	var manager := findInstance("GuildManager")
	if manager == null:
		return false
	if hasFn(manager, &"hasGuild") and not manager.hasGuild():
		return true
	var rankingData = callIf(manager, &"getGuildRankingData")
	return rankingData is Dictionary and not (rankingData.get("guilds", []) as Array).is_empty()


func _endlessBossRanking(type) -> RankingDataBehavior:
	var data := EndlessBossManager.getInstance().getData()
	return data.getRankingData(RankingCommonConstants.getEndlessBossRankingType(type)) if data else null


func _hasEndlessBossRanking(type) -> bool:
	var ranking := _endlessBossRanking(type)
	if ranking == null:
		return false
	return ranking.hasCurrentTable() or ranking.hasReward() or ranking.getNumUser() > 0 or ranking.hasRanking()


func _hasGuildRankingReddot() -> bool:
	var manager := findInstance("GuildManager")
	if hasFn(manager, &"checkAndRequestClaimRankUserReward"):
		return bool(manager.checkAndRequestClaimRankUserReward())
	var league = callIf(manager, &"getMyGuildLeagueInfo")
	return hasFn(league, &"hasTopRankReward") and bool(league.hasTopRankReward())


func _hasEventT1RankingReddot() -> bool:
	if _eventT1InfoPending:
		return false
	var data = getCurrentEventT1RankingData()
	if hasFn(data, &"hasRankingReward"):
		return bool(data.hasRankingReward())
	if hasFn(data, &"hasReward"):
		return bool(data.hasReward())
	return false


func _hasEndlessBossRankingReddot(type) -> bool:
	var ranking := _endlessBossRanking(type)
	return ranking != null and ranking.hasReddot()


# ──────────────────────── network ────────────────────────

## ranking.ResponseRankingInfo: the types, then every type's own ranking is asked
func onInfoResponse(response) -> void:
	if not response is Dictionary:
		return
	_data.hydrateInfo(response)
	requestAllDisplayRankingInfo()
	EventBus.dispatchCustomEvent(RankingCommonConstants.Event.Info, response)


## ranking.ResponseRankingDetailInfo (royal)
func onDetailInfoResponse(response) -> void:
	var detail := _data.hydrateDetailInfo(response)
	if detail == null or detail.getType() != T.Royal:
		return
	EventBus.dispatchCustomEvent(RankingCommonConstants.Event.DetailInfo, detail)


func requestRoyalDetailInfo() -> void:
	if RankingCommonCheat.enabled:
		onDetailInfoResponse(RankingCommonCheat.createDetailResponse(T.Royal))
		return
	_network.sendDetailInfoRequest(T.Royal)


func requestPriorityRankingInfo() -> void:
	requestRankingByType(getPriorityType())


func requestAllDisplayRankingInfo() -> void:
	var seen := []
	for type in getDisplayTypes():
		if seen.has(type):
			continue
		seen.append(type)
		if type == T.Royal:
			requestRoyalDetailInfo()
		else:
			loadRankingViewResources(type, requestRankingByType.bind(type))


## RANKING_INFO (the lobby icon asks it on enter)
func requestInfo() -> void:
	if RankingCommonCheat.enabled:
		onInfoResponse(RankingCommonCheat.createInfoResponse(RankingCommonCheat.priorityType))
		return
	_network.sendInfoRequest()


func requestRankingByType(type) -> void:
	match type:
		T.FreeMode:
			_requestFreeModeRanking()
		T.NocIndex:
			NocIndexNetworkHandler.getInstance().sendRankingRequest("ranking-common")
		T.Guild:
			_requestGuildRanking()
		T.EventT1:
			_requestEventT1Ranking()
		T.EndlessBossPower, T.EndlessBossMemberShip:
			EndlessBossManager.getInstance().getNetwork().sendRankingInfoRequest(
				RankingCommonConstants.getEndlessBossRankingType(type))
		T.Royal:
			requestRoyalDetailInfo()


func _requestFreeModeRanking() -> void:
	var m := RankingNewModule.getInstance()
	if not m.hasValidListRequestInfo():
		m.checkAndReqInfo()
		return
	m.getNetwork().sendRankingListRequest(true)


func _requestGuildRanking() -> void:
	var manager := findInstance("GuildManager")
	var network = callIf(manager, &"getNetwork")
	if network == null:
		return
	if callIf(manager, &"getMyGuildInfo") == null:
		callIf(network, &"sendMyGuildInfo2Request")
	callIf(network, &"sendGetMyGuildLeagueInfo", [func(_r = null): callIf(network, &"sendGetLeagueRanking")])


func _requestEventT1Ranking() -> void:
	match getCurrentEventT1EventId():
		28:
			if findClass("Event28RankingPopup") == null:
				return
			var m := findInstance("Event28Manager")
			var net = callIf(m, &"getNetwork")
			if hasFn(net, &"sendInfoRequest"):
				_markEventT1InfoPending()
				net.sendInfoRequest()
				return
			callIf(m, &"requestRankingInfo")
		30:
			if findClass("Event30RankingPopup") == null:
				return
			var net = callIf(findInstance("Event30Manager"), &"getNetwork")
			if hasFn(net, &"sendInfoRequest"):
				_markEventT1InfoPending()
				net.sendInfoRequest()
			callIf(net, &"sendRankingInfoRequest")
		31:
			if findClass("Event31RankingPopup") == null:
				return
			var net := findInstance("Event31NetworkHandler")
			if hasFn(net, &"sendInfoRequest"):
				_markEventT1InfoPending()
				net.sendInfoRequest()
				return
			callIf(net, &"sendEvent31RankingInfoRequest")
		36:
			if findClass("Event36RankingPopup") == null:
				return
			var m := findInstance("Event36Manager")
			var net = callIf(m, &"getNetwork")
			if hasFn(net, &"sendInfoRequest"):
				_markEventT1InfoPending()
				net.sendInfoRequest()
			callIf(m, &"requestRankingInfo")


# ──────────────────────── views ────────────────────────

## RankingCommonModule.showPopup(parent): the hub popup (once) on the popup parent
func showPopup(parent: Node = null) -> Node:
	parent = parent if parent else PopupManager.getParentForPopup()
	if not is_instance_valid(parent):
		return null
	return PopupManager.showLayerClass(RankingCommonPopup, "RankingCommonPopup", true, parent)


## the feature's ranking view to embed for a type, null when it has none (the popup then opens the feature)
func createRankingView(type) -> Control:
	match type:
		T.Royal:
			return _createRoyalRankingView()
		T.FreeMode:
			return _createFreeModeRankingView()
		T.Guild:
			return _createGuildRankingView()
		T.NocIndex:
			return _createNocIndexRankingView()
		T.EventT1:
			return _createEventT1RankingView()
		T.EndlessBossPower, T.EndlessBossMemberShip:
			return _createEndlessBossRankingView(RankingCommonConstants.getEndlessBossRankingType(type))
	return null


## the JS loads the type's resources then calls back; all local here: true and the callback at once
## (false: no resource group for the type, like the JS)
func loadRankingViewResources(type, callback: Callable = Callable()) -> bool:
	if type == T.Royal or type == null:
		return false
	if callback.is_valid():
		callback.call()
	return true


func shouldLoadBeforeCreate(type) -> bool:
	return type == T.Guild or type == T.EventT1


func openExternalRanking(type) -> void:
	match type:
		T.FreeMode:
			RankingNewModule.getInstance().showFeature()
		T.NocIndex:
			NocIndexManager.getInstance().goToMinigame()
		T.Guild:
			_openGuildRanking()
		T.EventT1:
			_openEventT1Ranking()
		T.EndlessBossPower, T.EndlessBossMemberShip:
			_openEndlessBossRanking(RankingCommonConstants.getEndlessBossRankingType(type))


static func _hint(view: Node, key: StringName, value) -> void:
	view.set_meta(key, value)


func _createRoyalRankingView() -> Control:
	var view := RankingCommonRoyalPopup.new()
	_hint(view, &"rc_use_center", true)
	_hint(view, &"rc_percent_y", 0.53)
	view.setData(getRoyalCommonInfo())
	return view


func _createFreeModeRankingView() -> Control:
	var view: Control = null
	if RankingNewModule.getInstance().hasValidListRequestInfo():
		view = RankingNewLayer.new()
	else:
		view = RankingNewViews.WelcomePopup.new()
	return _setupEmbeddedPopupOffsetY(view)


func _createGuildRankingView() -> Control:
	var cls := findClass("GuildLeagueDetailGuildTab")
	if cls == null:
		return null
	var view = cls.call(&"create")
	if not view is Control:
		return null
	_hint(view, &"rc_use_center", true)
	_hint(view, &"rc_percent_y", 0.08)
	_setupEmbeddedPopupOffsetY(view)
	var tab = callIf(view, &"getTabWidget")
	if tab is CanvasItem:
		(tab as CanvasItem).visible = false
	callIf(view, &"syncData")
	return view


## NocIndexRankingTab outside its scene: its layout is adopted from a fresh instance; syncData = onTabSelected
func _createNocIndexRankingView() -> Control:
	var ps := load(Ccs.NocIndexRankingTab) as PackedScene
	if ps == null:
		return null
	var holder := Control.new()
	var placeholder := ps.instantiate() as Control
	placeholder.name = "_ranking"
	holder.add_child(placeholder)
	var view := NocIndexRankingTab.adoptFrom(placeholder)
	holder.remove_child(view)
	holder.free()
	_hint(view, &"rc_use_center", true)
	_hint(view, &"rc_percent_y", 1.0)
	_hint(view, &"rc_fit_size", Vector2(760, 560))
	_hint(view, &"rc_fit_bottom_spacing", 50.0)
	_hint(view, &"rc_fit_extra_height", 125.0)
	return view


func _createEventT1RankingView() -> Control:
	var view = null
	var eventId := getCurrentEventT1RankingEventId()
	if eventId in EVENT_T1_IDS:
		var cls := findClass("Event%dRankingPopup" % eventId)
		if cls:
			view = cls.call(&"create") if hasStatic(cls, &"create") else cls.new()
	if not view is Control:
		return null
	view = _setupEmbeddedPopupOffsetY(view)
	_setEmbedded(view)
	_hint(view, &"rc_scale", 0.9)
	_hint(view, &"rc_ignore_show_action", true)
	return view


func _createEndlessBossRankingView(type: int) -> Control:
	var view := EndlessBossRankingPopup.create()
	_setupEmbeddedPopupOffsetY(view)
	_setEmbedded(view)
	if view.has_method(&"selectDefaultTab"):
		view.selectDefaultTab()
	else:
		view.setRankingType(type)
	view.setSelected(true)
	view.visible = true
	return view


static func hasStatic(cls: Script, method: StringName) -> bool:
	for m in cls.get_script_method_list():
		if m["name"] == method and (int(m["flags"]) & METHOD_FLAG_STATIC):
			return true
	return false


## view._rankingCommonEmbedded = true (the views that know the flag have the property)
static func _setEmbedded(view: Object) -> void:
	view.set_meta(&"rc_embedded", true)
	if "_rankingCommonEmbedded" in view:
		view.set("_rankingCommonEmbedded", true)


static func _setupEmbeddedPopupOffsetY(view: Control) -> Control:
	if view == null:
		return null
	view.set_meta(&"rc_offset_parent_height_y", 0.05)
	view.set_meta(&"rc_hide_black_layer", true)
	return view


func _openGuildRanking() -> void:
	var cls := findClass("GuildLeagueRankingGuildPopup")
	if cls and hasStatic(cls, &"showPopup"):
		cls.call(&"showPopup", PopupManager.getParentForPopup())
		return
	callIf(findInstance("GuildManager"), &"showPopupFeature")


func _openEventT1Ranking() -> void:
	match getCurrentEventT1RankingEventId():
		28:
			var m := findInstance("Event28Manager")
			var scene = callIf(m, &"getScene")
			if hasFn(scene, &"showRankingPopup"):
				scene.showRankingPopup()
				return
			callIf(m, &"play")
		30:
			var m := findInstance("Event30Manager")
			if callIf(m, &"getPopup"):
				callIf(m, &"showRankingPopup")
				callIf(callIf(m, &"getNetwork"), &"sendRankingInfoRequest")
				return
			callIf(m, &"showPopup")
		31:
			callIf(findInstance("Event31Module"), &"showRankingPopup")
		36:
			var m := findInstance("Event36Manager")
			var popup = callIf(m, &"getPopup")
			if hasFn(popup, &"showRankingPopup"):
				popup.showRankingPopup()
				callIf(m, &"requestRankingInfo")
				return
			callIf(m, &"showPopup")


func _openEndlessBossRanking(type: int) -> void:
	var manager := EndlessBossManager.getInstance()
	var layer = manager.getLayer()
	if hasFn(layer, &"showRankingPopup"):
		layer.showRankingPopup(type)
		return
	manager.getNetwork().sendInfoRequest()


# ──────────────────────── cheat ────────────────────────

## RankingCommonModule.cheatAddFullData(enabled, priorityType): the fake royal ranking + every type listed
static func cheatAddFullData(on: bool, priority = null) -> void:
	RankingCommonCheat.setEnabled(on, priority)
	var module := getInstance()
	if not RankingCommonCheat.enabled:
		module.clearLogin()
		EventBus.dispatchCustomEvent(RankingCommonConstants.Event.Info, null)
		return
	var info := RankingCommonCheat.createInfoResponse(RankingCommonCheat.priorityType)
	module._data.hydrateInfo(info)
	module._data.hydrateDetailInfo(RankingCommonCheat.createDetailResponse(T.Royal))
	EventBus.dispatchCustomEvent(RankingCommonConstants.Event.Info, info)
	EventBus.dispatchCustomEvent(RankingCommonConstants.Event.DetailInfo, module._data.getRoyalDetailInfo())
	callIf(module.getIcon(), &"updateInfo")
	callIf(module.getPopup(), &"syncData")


static func cheatToggle() -> void:
	cheatAddFullData(not RankingCommonCheat.enabled)

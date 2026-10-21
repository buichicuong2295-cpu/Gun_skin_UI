## MapSagaModule — ported from src/game/map-saga/MapSagaModule.js
## Map data (normal / aquarium / dragon / vip gold / vip platinum), active + trial map, fish lookups.
## The progress of the aquarium / dragon palace quests is notified when a counted fish is caught.
class_name MapSagaModule
extends RefCounted

const ROOM_TYPE := RoomConstants.ROOM_TYPE
const FT := RoomConstants.FishType

static var _instance: MapSagaModule = null

var _popup = null
var _mapFishes: Dictionary = {}  # fishId -> [fishId] (MAP_SAGA_MAP_FISH, JS Map)
var _mapUniqueFishes: Dictionary = {}
var _trialMapId: int = ROOM_TYPE.NORMAL
var _trialMapCount := 0
var _lockMapIds: Array = []
var _unlockIds: Array = []
var _activeMapId: int = ROOM_TYPE.NORMAL

var _mapNormal: MapNormal
var _mapAquarium: MapAquarium
var _mapDragon: MapDragon
var _mapVipGold: MapVipGold
var _mapVipPlatinum: MapVipPlatinum
var _maps: Array = []
var _allMaps: Array = []


static func getInstance() -> MapSagaModule:
	if _instance == null:
		_instance = MapSagaModule.new()
	return _instance


func _init() -> void:
	_initData()
	_initMapData()


func reset() -> void:
	_initData()
	_initMapData()
	clearOnLogin()


func clearOnLogin() -> void:
	_lockMapIds = []
	_unlockIds = []
	_trialMapCount = 0


func _initData() -> void:
	_lockMapIds = []
	_unlockIds = []
	_activeMapId = ROOM_TYPE.NORMAL
	_trialMapCount = 0


func _initMapData() -> void:
	_mapNormal = MapNormal.new()
	_mapAquarium = MapAquarium.new()
	_mapDragon = MapDragon.new()
	_mapVipGold = MapVipGold.new()
	_mapVipPlatinum = MapVipPlatinum.new()
	_maps = [_mapAquarium, _mapDragon, _mapVipGold, _mapVipPlatinum]
	_allMaps = [_mapNormal, _mapAquarium, _mapDragon, _mapVipGold, _mapVipPlatinum]


func getTrialMapId() -> int: return _trialMapId
func setTrialMapId(id: int) -> void: _trialMapId = id
func getTrialMapCount() -> int: return _trialMapCount
func setTrialMapCount(count: int) -> void: _trialMapCount = count


func hasTrialMapSagaToTry() -> bool:
	if _trialMapId <= 0:
		return false
	if MemberShipModule.getInstance().isActive():
		return false
	return true


func getPopup(): return _popup
func setPopup(popup) -> void: _popup = popup
func setMapFishes(mapFishes: Dictionary) -> void: _mapFishes = mapFishes
func getMapFishes() -> Dictionary: return _mapFishes
func setMapUniqueFishes(mapFishes: Dictionary) -> void: _mapUniqueFishes = mapFishes


func getSuitableMapFish(fishId: int) -> int:
	return getMapFish(_mapFishes, fishId, -1)


func getSuitableMapUniqueFish(fishId: int, mapId: int) -> int:
	return getMapFish(_mapUniqueFishes, fishId, mapId)


## mapId -1 = JS undefined (active map)
func getMapFish(map: Dictionary, fishId: int, mapId: int) -> int:
	var defaultMap := getActiveMapData() if mapId == -1 else getMapData(mapId)
	if defaultMap.hasFish(fishId):
		return fishId
	for id in map.get(fishId, []):
		if defaultMap.hasFish(id):
			return id
	return fishId


func getMapData(mapId: int) -> MapSagaBase:
	match mapId:
		ROOM_TYPE.NORMAL: return _mapNormal
		ROOM_TYPE.VIP_GOLD: return _mapVipGold
		ROOM_TYPE.VIP_PLATINUM: return _mapVipPlatinum
		ROOM_TYPE.AQUARIUM: return _mapAquarium
		ROOM_TYPE.DRAGON_PALACE: return _mapDragon
	return null


func getAvailableMapIds() -> Array:
	var ids := [ROOM_TYPE.NORMAL]
	for map in _maps:
		if map and map.isEnabled():
			ids.append(map.getMapId())
	return ids


func showMainPopup() -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node("MapSagaMainPopup"):
		return
	var popup := MapSagaPopup.create()
	popup.name = "MapSagaMainPopup"
	parent.add_child(popup)
	popup.show_popup()


func hideMainPopup() -> void:
	if is_instance_valid(_popup):
		_popup.hide_popup()


## JS downloads the map saga resource group first (bundled here)
func showPopupMapInfo(mapId: int) -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return
	if parent.has_node("MapSagaInfoPopup"):
		return
	var popup := MapSagaInfoPopup.create(mapId)
	popup.name = "MapSagaInfoPopup"
	parent.add_child(popup)
	popup.setMapInfo(getMapData(mapId))
	popup.show_popup()


func getPopupMapInfo() -> Node:
	var parent := PopupManager.getParentForPopup()
	return parent.get_node_or_null("MapSagaInfoPopup") if parent else null


func hideAllPopups() -> void:
	var popupInfo = getPopupMapInfo()
	if is_instance_valid(popupInfo):
		popupInfo.hide_popup()
	if is_instance_valid(_popup):
		_popup.hide_popup()


func saveLockMapIds() -> void:
	_lockMapIds = []
	for map in _maps:
		if map and map.isEnabled() and not map.isUnlocked():
			_lockMapIds.append(map.getMapId())


func getLockMapIds() -> Array:
	return _lockMapIds


func saveUnlockIds(ids: Array) -> void:
	_unlockIds = ids


func activeMap(mapId: int) -> void:
	_activeMapId = mapId


func getActiveMapId() -> int:
	return _activeMapId


func getActiveMapData() -> MapSagaBase:
	return getMapData(_activeMapId)


## a Pegasus goes to the map it is out on
func getSuitableMap(fishType: int) -> MapSagaBase:
	if fishType in [FT.PEGASUS_WHITE, FT.PEGASUS_SKY, FT.PEGASUS_DIVINE] and PegasusBroadcast.getPegasusId() > 0:
		if PegasusBroadcast.getPegasusMapId() > 0:
			return getMapData(PegasusBroadcast.getPegasusMapId())
	var isHavingMembershipCard := MemberShipModule.getInstance().isActive()
	var defaultMap := getActiveMapData()
	var isUnlocked := true if defaultMap.getMapId() == ROOM_TYPE.NORMAL else defaultMap.isUnlocked() and isHavingMembershipCard
	if fishType == FT.NONE or (defaultMap.hasFish(fishType) and isUnlocked):
		return defaultMap
	if _mapNormal.hasFish(fishType):
		return _mapNormal
	for map in _maps:
		if map and map.hasFish(fishType):
			return map
	return _mapNormal


func hasAnimVisit() -> bool:
	var key := "MapSagaPopupVisit_" + str(UserData.currentUserId)
	if not UserData.getBoolFromKey(key, false):
		UserData.setBoolFromKey(key, true)
		return true
	return false


## notifyCondition(mapId): the map's first quest progress as a notification card
func notifyCondition(mapId: int) -> void:
	var mapData := getMapData(mapId)
	var condition := mapData.getFirstCondition() if mapData else null
	if condition:
		NotificationLayer.getInstance().notifyMapSagaProgress(mapId, condition)


func onFishCaught(fishType: int) -> void:
	match fishType:
		FT.FISH_CATHANTAI:
			var aquarium := getMapData(ROOM_TYPE.AQUARIUM)
			if not aquarium.isUnlocked():
				aquarium.getFirstCondition().updateProgress(1)
				notifyCondition(ROOM_TYPE.AQUARIUM)
		FT.DRAGON:
			var dragonPalace := getMapData(ROOM_TYPE.DRAGON_PALACE)
			if not dragonPalace.isUnlocked():
				dragonPalace.getFirstCondition().updateProgress(1)
				notifyCondition(ROOM_TYPE.DRAGON_PALACE)


func onActiveMemberShipCard() -> void:
	pass


func checkAndShowPopupUnlock() -> void:
	if _unlockIds.is_empty():
		return
	var id: int = _unlockIds.pop_front()
	var popup_name := "MapSagaUnlockPopup_%d" % id
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node(popup_name):
		return
	var popup := MapSagaUnlockPopup.create()
	popup.name = popup_name
	parent.add_child(popup)
	popup.setInfo(id)
	popup.show_popup()


## zOrder 100 in JS: added last, so it is on top of the other popups
func showLockPopup(id: int) -> void:
	var popup_name := "MapSagaLockPopup_%d" % id
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node(popup_name):
		return
	var popup := MapSagaLockPopup.new()
	popup.name = popup_name
	parent.add_child(popup)
	popup.setMapInfo(id)
	popup.show_popup()


func isCurMapHasFish(fishType: int) -> bool:
	var map := getActiveMapData()
	return map != null and map.hasFish(fishType)


func getMapHaveFish(fishType: int, checkMemberShip: bool) -> MapSagaBase:
	for map in _allMaps:
		if map and map.isUnlocked() and map.isEnabled() and map.hasFish(fishType):
			if not checkMemberShip or map.canJoinNow():
				return map
	return null


func gotoMapHaveFish(fishType: int) -> void:
	var mapHasFish := getMapHaveFish(fishType, true)
	if mapHasFish:
		mapHasFish.checkAndSendJoinRoomRequest()

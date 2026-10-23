## MapSagaBase — ported from src/game/map-saga/logic/MapSagaBase.js
## Base map data: unlock conditions, membership room type, join checks and the fish list.
class_name MapSagaBase
extends RefCounted

const ROOM_TYPE := RoomConstants.ROOM_TYPE

var _conditions: Array = []  # MapSagaCondition[]
var _roomType: int = MapSagaConstants.ROOM_TYPE.NORMAL


func setInfo(_info) -> void:
	pass


func setRoomType(type: int) -> void:
	_roomType = type


func isMemberShipRoomType() -> bool:
	return _roomType == MapSagaConstants.ROOM_TYPE.MEMBER_SHIP


func setConditions(conditions: Array) -> void: _conditions = conditions
func getConditions() -> Array: return _conditions


func getFirstCondition() -> MapSagaCondition:
	return _conditions[0] if not _conditions.is_empty() else null


func getMapId() -> int:
	return ROOM_TYPE.NONE


func canJoinByRoomType() -> bool:
	var isHavingMemberShip := MemberShipModule.getInstance().isActive()
	if _roomType == MapSagaConstants.ROOM_TYPE.MEMBER_SHIP:
		return isHavingMemberShip
	return true


func canJoinNow() -> bool:
	var checkTrial := MapSagaModule.getInstance().getTrialMapId() == getMapId()
	return checkTrial or (isUnlocked() and canJoinByRoomType())


func getMinGoldToJoinRoom() -> float:
	return 0


## @return true when the join request can be sent (subclasses send it)
func checkAndSendJoinRoomRequest(_callback: Callable = Callable()) -> bool:
	var checkGold := isEnoughGold()
	var checkConditions := isUnlocked()
	var checkMemberShip := canJoinByRoomType()
	var checkTrial := MapSagaModule.getInstance().getTrialMapId() == getMapId()
	if checkTrial:
		return checkGold
	return checkGold and checkConditions and checkMemberShip


func isEnoughGold() -> bool:
	var myInfo := LobbyModule.getInstance().getMyUserInfo()
	return myInfo["gold"] >= getMinGoldToJoinRoom()


func isUnlocked() -> bool:
	if MapSagaUtils.isDefaultMap(getMapId()):
		return true
	for condition in _conditions:
		if condition and not condition.hasDone():
			return false
	return true


func isEnabled() -> bool:
	if getMapId() == ROOM_TYPE.NORMAL:
		return true
	return _conditions.size() > 0


func showPopupLockFeature() -> void:
	var checkTrial := MapSagaModule.getInstance().getTrialMapId() == getMapId()
	if not isUnlocked() and not checkTrial:
		showPopupConditions()
		return
	if not canJoinByRoomType() and not checkTrial:
		showPopupBuyMemberShip()
		return
	if not isEnoughGold():
		showPopupNotEnoughGold()


## the first main menu offer, else the gold shop
func showOfferMainMenu() -> void:
	if not OfferManager.getInstance().showFirstOfferByType(OfferConstant.TYPE.MAIN_MENU):
		ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)


func showPopupNotEnoughGold() -> void:
	PopupManager.showPopupOutOfGold()


func showPopupConditions() -> void:
	MapSagaModule.getInstance().showPopupMapInfo(getMapId())


func showPopupBuyMemberShip() -> void:
	MemberShipModule.getInstance().showNotAvailablePopup()


func getHighlightFishType() -> int:
	return RoomConstants.FishType.NONE


func getFishIcon(_fishType: int) -> Variant:
	return null


func getFishes() -> Array:
	return []


func getUniqueFishes() -> Array:
	return []


func hasFish(type: int) -> bool:
	return getFishes().has(type)


func unlockCondition(conditionId: int) -> void:
	for condition in _conditions:
		if condition and condition.getCondition() == conditionId:
			condition.unlock()

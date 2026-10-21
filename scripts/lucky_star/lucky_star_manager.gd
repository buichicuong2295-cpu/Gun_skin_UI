## LuckyStarManager — ported from src/game/luckyStar/LuckyStarManager.js (+ the lucky star parts of RoomScene.js:
## addIconLuckyStar, luckyStarUpdate, luckyStarPopup, luckyStarReward, effectLuckyStarReward)
## The current / next quest, the popups (the "big gun" variants: the JS always uses them), the room icon.
## Lobby: LuckyStarManager.getInstance().showLuckyStarPopup(); room: addRoomIcon(room) in the feature column,
## showRoomPopup() from the icon; isEnabled() / hasRedDot() for the event menus.
class_name LuckyStarManager
extends RefCounted

const POPUP_NAME := "LuckyStarPopup"
const FINISH_NAME := "LuckyStarFinishPopup"
const FAIL_NAME := "LuckyStarFailPopup"

static var _instance: LuckyStarManager = null

var _luckyStarInfo: LuckyStarInfo = null
var _luckyStarNextInfo: LuckyStarInfo = null
var _roomIcon = null  # LuckyStarIcon


static func getInstance() -> LuckyStarManager:
	if _instance == null:
		_instance = LuckyStarManager.new()
	return _instance


func clearOnLogin() -> void:
	_luckyStarInfo = null
	_luckyStarNextInfo = null


func getLuckyStarInfo() -> LuckyStarInfo: return _luckyStarInfo
func setLuckyStarInfo(v: LuckyStarInfo) -> void: _luckyStarInfo = v
func getLuckyStarNextInfo() -> LuckyStarInfo: return _luckyStarNextInfo
func setLuckyStarNextInfo(v: LuckyStarInfo) -> void: _luckyStarNextInfo = v


## a quest (current or next) is known
func isEnabled() -> bool:
	return _luckyStarInfo != null or _luckyStarNextInfo != null


## the feature's red dot (UnlockFeatureData HOPE_STAR, cleared when the popup opens) or a result to see
func hasRedDot() -> bool:
	if _luckyStarInfo:
		_luckyStarInfo.updateStatus()
		if _luckyStarInfo.getStatus() in [LuckyStarConstants.STATUS_COMPLETE, LuckyStarConstants.STATUS_FAIL]:
			return true
	return false


func _parent() -> Node:
	return PopupManager.getParentForPopup()


func showLuckyStarPopup() -> Node:
	UserData.setNumberFromKey("luckyStar_active_date" + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)),
		Time.get_date_dict_from_system()["day"])
	var parent := _parent()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var popup := createPopup()
	PopupManager.showLayer(popup, POPUP_NAME, parent)
	popup.updateInfo()
	return popup


func createPopup() -> LuckyStarPopup:
	return LuckyStarPopup.create()


func createFinishPopup() -> LuckyStarFinishPopup:
	return LuckyStarFinishPopup.create()


func createFailPopup() -> LuckyStarFailPopup:
	return LuckyStarFailPopup.create()


## (the JS always answers true: the "2" popups)
func isBigGun() -> bool:
	return true


func popupResult(success: bool) -> void:
	var parent := _parent()
	if parent == null:
		return
	if success:
		if not parent.get_node_or_null(FINISH_NAME):
			PopupManager.showLayer(createFinishPopup(), FINISH_NAME, parent)
	elif not parent.get_node_or_null(FAIL_NAME):
		PopupManager.showLayer(createFailPopup(), FAIL_NAME, parent)


func unlockPopupLuckyStar() -> void:
	var parent := _parent()
	var popup = parent.get_node_or_null(POPUP_NAME) if parent else null
	if popup:
		popup.setUnlock()


func closePopupLuckyStar() -> void:
	var parent := _parent()
	var popup = parent.get_node_or_null(POPUP_NAME) if parent else null
	if popup:
		popup.hide_popup()


# ──────────────────────── Room (RoomScene.js) ────────────────────────

## addIconLuckyStar: the icon in the room's feature column when there is a quest (or the next one unlocks
## within 12 h); room.addFeatureNode(icon). Returns the icon or null.
func addRoomIcon(room: Node) -> LuckyStarIcon:
	var info := _luckyStarInfo if _luckyStarInfo else _luckyStarNextInfo
	if info == null or room == null:
		return null
	info.updateStatus()
	var status := info.getStatus()
	if _luckyStarInfo == null and _luckyStarNextInfo:
		var remain := _luckyStarNextInfo.getCoolDown() - TimeUtil.now()
		if remain < 0 or remain > 12 * 3600:
			return null
	var hasQuest := status in [LuckyStarConstants.STATUS_WAITING, LuckyStarConstants.STATUS_IN_PROGRESS,
		LuckyStarConstants.STATUS_COMPLETE, LuckyStarConstants.STATUS_WAIT_TO_NEXT]
	if getRoomIcon() or not hasQuest:
		return null
	var icon := LuckyStarIcon.create()
	icon.scale = Vector2.ONE * 0.8
	icon.name = "iconLuckyStar"
	_roomIcon = icon
	if room.has_method(&"addFeatureNode"):
		room.addFeatureNode(icon)
	return icon


func getRoomIcon() -> LuckyStarIcon:
	return _roomIcon if _roomIcon != null and is_instance_valid(_roomIcon) else null


## luckyStarUpdate: progress / start in the room
func roomUpdate() -> void:
	if _luckyStarInfo == null or not _luckyStarInfo.isStarted():
		return
	if getRoomIcon():
		_roomIcon.updateInfo()


## luckyStarPopup: the icon's tap in the room (finish / fail / quest popup, or the next quest's)
func showRoomPopup() -> void:
	if _luckyStarInfo == null:
		if _luckyStarNextInfo:
			showLuckyStarPopup()
		return
	_luckyStarInfo.updateStatus()
	var parent := _parent()
	if parent == null:
		return
	match _luckyStarInfo.getStatus():
		LuckyStarConstants.STATUS_COMPLETE:
			if not parent.get_node_or_null(FINISH_NAME):
				PopupManager.showLayer(createFinishPopup(), FINISH_NAME, parent)
		LuckyStarConstants.STATUS_FAIL:
			if not parent.get_node_or_null(FAIL_NAME):
				PopupManager.showLayer(createFailPopup(), FAIL_NAME, parent)
		LuckyStarConstants.STATUS_IN_PROGRESS, LuckyStarConstants.STATUS_WAITING:
			if not parent.get_node_or_null(POPUP_NAME):
				var popup := createPopup()
				PopupManager.showLayer(popup, POPUP_NAME, parent)
				popup.updateInfo()


## luckyStarReward: gold gift -> the finish popup gives it to the gun when it hides
func roomReward() -> void:
	if _luckyStarInfo == null or _luckyStarInfo.getGiftAmount(ItemConstants.ITEM_ID.GOLD) <= 0:
		return
	var parent := _parent()
	var popup = parent.get_node_or_null(FINISH_NAME) if parent else null
	if popup:
		popup.forReward()


## effectLuckyStarReward: the gold gift onto my gun
func effectRoomReward() -> void:
	if _luckyStarInfo == null:
		return
	var gold := _luckyStarInfo.getGiftAmount(ItemConstants.ITEM_ID.GOLD)
	var room = RoomScene.instance
	if gold > 0 and room and room.myGun and room.myGun.has_method(&"updateGoldFromLuckyStar"):
		room.myGun.updateGoldFromLuckyStar(gold)

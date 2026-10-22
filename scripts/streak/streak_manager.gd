## StreakManager — ported from src/game/streak/StreakManager.js (+ network/StreakNetworkHandler.js as Network)
## Daily streak: STREAK_INFO (streak, milestones, today's quest + week, restore info), STREAK_QUEST_UPDATE (quest
## progress, streak up), STREAK_CLAIM_QUEST / STREAK_CLAIM_MILESTONE (rewards), STREAK_RESTORE / STREAK_RESTORE_INFO
## (missed days: restore with gems or accept the lost streak). Events: CustomEvent.STREAK_UPDATE_DAY (streak),
## EVENT_REFRESH_RED_DOT. The lobby event icon registers itself with setIcon (setRedDotVisible / refreshSpine).
## StreakManager.getInstance().getData().getCurrentStreak() / showView() / hasRedDot().
class_name StreakManager
extends RefCounted

const EVENT_REFRESH_RED_DOT := "STREAK_REFRESH_RED_DOT"

static var _instance: StreakManager = null

var _data := StreakData.new()
var _network: Network = null
var _icon = null
var _view = null  # StreakPopup
var _previousMissedDays := 0
var _isLostStreak := false
var _pendingStreakUp := false
var _loginTime := 0.0
var _checkedLost := false


static func getInstance() -> StreakManager:
	if _instance == null:
		_instance = StreakManager.new()
	return _instance


func _init() -> void:
	_network = Network.new()
	_network._manager = self


func clearOnLogin() -> void:
	_checkedLost = false
	_data.reset()
	_previousMissedDays = 0
	_pendingStreakUp = false


func getData() -> StreakData:
	return _data


func getNetworkHandler() -> Network:
	return _network


func isEnabled() -> bool:
	return true


## missed days waiting for restore
func isStreakFreeze() -> bool:
	var r := _data.getRestoreInfo()
	return r != null and r.getMissedDays() > 0


## the streak went down since it was last seen (the cache keeps it)
func checkLostStreak() -> void:
	setIsLostStreak(_data.getLastStreak() > _data.getCurrentStreak())
	_data.setLastStreak(_data.getCurrentStreak())


func isLostStreak() -> bool: return _isLostStreak
func setIsLostStreak(v: bool) -> void: _isLostStreak = v
func getIcon(): return _icon
func setIcon(v) -> void: _icon = v
func getView(): return _view if _view != null and is_instance_valid(_view) else null
func setView(v) -> void: _view = v
func hasPendingStreakUp() -> bool: return _pendingStreakUp
func getLoginTime() -> float: return _loginTime
func setLoginTime(v: float) -> void: _loginTime = v


func showView(parent: Node = null) -> Node:
	var layer := StreakPopup.new()
	PopupManager.showLayer(layer, "StreakPopup", parent)
	return layer


func hideView() -> void:
	if getView():
		_view.hide_popup()


# ──────────────────────── Responses ────────────────────────

func onStreakInfoResponse(r: Dictionary) -> void:
	_data.setCurrentStreak(int(r.get("currentStreak", 0)))
	var ms: Array = r.get("milestones", []).duplicate()
	ms.sort_custom(func(a, b): return int(a.get("day", 0)) < int(b.get("day", 0)))
	_data.setMilestones(ms.map(func(m): return StreakData.MilestoneInfo.fromProto(m)))
	_data.setClaimedDay(int(r.get("claimedDay", 0)))
	var quest: Dictionary = r.get("dailyQuest", {}) if r.get("dailyQuest") else {}
	_data.setDailyQuest(StreakData.QuestInfo.fromProto(quest))
	_data.setRestoreInfo(StreakData.RestoreInfo.fromProto(r.get("restoreInfo")))
	_data.setUseDiamondCnt(int(r.get("useDiamondCnt", 0)))
	_data.setLastUpdatedQuestProgress(int(quest.get("current", 0)))
	_data.setTopPercent(int(r.get("topPercent", 0)))
	# LobbyModule (USER_INFO) checkLostStreak: here once per login, the streak being known
	if not _checkedLost:
		_checkedLost = true
		checkLostStreak()
	if getView():
		_view.refresh()
	refreshRedDot()


## progress (and maybe a streak up when today's quest gets done)
func onStreakQuestUpdateResponse(r: Dictionary) -> void:
	var cur := int(r.get("currentStreak", 0))
	_data.updateQuestProgress(int(r.get("progress", 0)))
	_data.setCurrentStreak(cur)
	_data.setTopPercent(int(r.get("topPercent", 0)))
	dispatchEventCurrentStreakChanged(cur)
	var q := _data.getDailyQuest()
	if q and q.isCompleted() and not q.isClaimed():
		_pendingStreakUp = true
		NotifyUtil.call_layer(&"notifyStreakComplete", [q, cur])
		if RoomScene.instance and RoomScene.instance.has_method(&"showFreemodeStreakIcon"):
			RoomScene.instance.showFreemodeStreakIcon()
	if getView():
		_view.onQuestUpdate(int(r.get("progress", 0)), cur)
	refreshRedDot()


func onStreakClaimQuestResponse(r: Dictionary) -> void:
	var code := int(r.get("resultCode", 0))
	if code != 1:
		PopupManager.showPopupSomethingWentWrong(code)
		return
	var q := _data.getDailyQuest()
	if q:
		q.setIsClaimed(true)
	var reward := RewardItemData.createFromProtoObject(r.get("reward", {}) if r.get("reward") else {})
	var rewards := [reward]
	_addItemsToInventory(rewards)
	if getView():
		_view.claimQuest(reward)
	else:
		RewardManager.showClaimItemLayer(rewards)
	# the congratulations popup
	_showDailyRewardPopup(rewards)
	_pendingStreakUp = false
	if RoomScene.instance and RoomScene.instance.has_method(&"hideFreemodeStreakIcon"):
		RoomScene.instance.hideFreemodeStreakIcon()
	refreshRedDot()


func onStreakClaimMilestoneResponse(r: Dictionary) -> void:
	var code := int(r.get("resultCode", 0))
	if code != 1:
		PopupManager.showPopupSomethingWentWrong(code)
		return
	_data.setClaimedDay(int(r.get("claimedDay", 0)))
	var rewards := _mergeItems(RewardItemData.createFromProtoObjectArr(r.get("rewards", [])))
	_addItemsToInventory(rewards)
	var rewardPopup := StreakRewardPopup.create()
	rewardPopup.setRewards(rewards, int(r.get("topPercent", 0)), _data.getCurrentStreak())
	PopupManager.showLayer(rewardPopup, "StreakRewardPopup")
	if getView():
		_view.claimMilestones(rewards)
	refreshRedDot()


func sendRestoreStreakRequest(isRestore: bool, missedDays: int) -> void:
	_previousMissedDays = missedDays
	_network.sendRestoreStreakRequest(isRestore)


func onRestoreStreakResponse(r: Dictionary) -> void:
	var cur := int(r.get("currentStreak", 0))
	_data.setCurrentStreak(cur)
	_data.setLastStreak(cur)
	dispatchEventCurrentStreakChanged(cur)
	_data.setRestoreInfo(StreakData.RestoreInfo.fromProto(r.get("restoreInfo")))
	if bool(r.get("isRestore", false)):
		_data.setUseDiamondCnt(_data.getUseDiamondCnt() + _previousMissedDays)
	_previousMissedDays = 0
	refreshIcon()
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["ticket"] = float(r.get("ticket", me.get("ticket", 0)))
	EventBus.dispatchCustomEvent(CustomEvent.PROFILE_UPDATED, me)
	if getView():
		_view.onRestoreResponse(r)


func onRestoreInfoResponse(r: Dictionary) -> void:
	var info := StreakData.RestoreInfo.fromProto(r.get("restoreInfo"))
	_data.setRestoreInfo(info)
	if getView():
		_view.onRestoreInfoResponse(info)


## CheatHandler: CHEAT_SUCCESSFUL of "streak;<streak>;<claimedDay>" (CheatResponse)
func onCheat(response) -> void:
	var arr := str(response.fullCommand).split(";")
	var currentStreak := int(arr[1]) if arr.size() > 1 else 0
	var claimedDay := int(arr[2]) if arr.size() > 2 else 0
	_data.setCurrentStreak(currentStreak)
	_data.setClaimedDay(claimedDay)
	_data.updateLastShownStreakCache()
	_data.setLastStreakIsCurrent()
	dispatchEventCurrentStreakChanged(currentStreak)
	refreshRedDot()
	if getView():
		getView().onCheatStreak(currentStreak)


func dispatchEventCurrentStreakChanged(cur: int) -> void:
	EventBus.dispatchCustomEvent(CustomEvent.STREAK_UPDATE_DAY, cur)


## StreakDailyRewardPopup: congratulations on claiming today's quest (rewards) + the week calendar
func _showDailyRewardPopup(rewards: Array) -> StreakDailyRewardPopup:
	var popup := StreakDailyRewardPopup.create()
	var dailyQuest := _data.getDailyQuest()
	var weekDays: Array = dailyQuest.getWeekDays() if dailyQuest else []
	var currentWeekDay := dailyQuest.getCurrentWeekDay() if dailyQuest else 0
	# today's status follows the claim of today's quest, not weekDays[today] from the server
	# (it may always say COMPLETED once the day changed)
	var isClaimedToday := not rewards.is_empty() or (dailyQuest != null and dailyQuest.isClaimed())
	weekDays = _weekDaysWithTodayOverride(weekDays, currentWeekDay, isClaimedToday)
	popup.setData(rewards, _data.getCurrentStreak(), weekDays, currentWeekDay, isClaimedToday)
	PopupManager.showLayer(popup, "StreakDailyRewardPopup")
	return popup


## a copy of weekDays with today's status from isClaimedToday (-1: pending, not missed); the data is not changed
static func _weekDaysWithTodayOverride(weekDays: Array, todayIdx: int, isClaimedToday: bool) -> Array:
	var cloned := weekDays.duplicate()
	if todayIdx < 0 or todayIdx >= cloned.size() or cloned[todayIdx] == null:
		return cloned
	var overridden := StreakData.WeekdayInfo.new()
	overridden.setReward(cloned[todayIdx].getReward())
	overridden.setStatus(StreakData.WEEKDAY_COMPLETED if isClaimedToday else -1)
	cloned[todayIdx] = overridden
	return cloned


## the popup with the week only (no rewards), to see the week's progress
func showDailyRewardPopup() -> StreakDailyRewardPopup:
	return _showDailyRewardPopup([])


func sendClaimQuestRequest() -> void:
	_network.sendProtobuf(ProtoCmd.STREAK_CLAIM_QUEST)


func sendClaimMilestoneRequest() -> void:
	_network.sendProtobuf(ProtoCmd.STREAK_CLAIM_MILESTONE)


func getDataForMP() -> EventGrandPrizeData:
	return _data.getDataForMP()


func sendInfoRequest() -> void:
	_network.sendProtobuf(ProtoCmd.STREAK_INFO)


## missed days, lost streak, quest / milestone to claim, VIP daily gifts to claim
func hasRedDot() -> bool:
	if isStreakFreeze() or isLostStreak() or _data.hasRedDot():
		return true
	var dataVip := VipData.getInstance()
	return dataVip.isAvailable() and dataVip.canClaimDailyGifts()


func refreshRedDot() -> void:
	if _icon != null and is_instance_valid(_icon) and _icon.has_method(&"setRedDotVisible"):
		_icon.setRedDotVisible(hasRedDot())
	EventBus.dispatchCustomEvent(EVENT_REFRESH_RED_DOT, hasRedDot())


func refreshIcon() -> void:
	refreshRedDot()
	if _icon != null and is_instance_valid(_icon) and _icon.has_method(&"refreshSpine"):
		_icon.refreshSpine()


func onChangeMembershipLevel() -> void:
	sendInfoRequest()


static func _addItemsToInventory(rewards: Array) -> void:
	for r in rewards:
		ItemsManager.getInstance().addItemInventoryAmount(r.getID(), r.getAmount())


## ItemUtils.mergeItems: same items summed
static func _mergeItems(items: Array) -> Array:
	var order := []
	var sums := {}
	for it in items:
		if not sums.has(it.getID()):
			order.append(it.getID())
			sums[it.getID()] = 0.0
		sums[it.getID()] += it.getAmount()
	return order.map(func(id): return RewardItemData.createWithData(id, sums[id]))


## StreakNetworkHandler (protobuf streak.*)
class Network extends RootNetworkHandler:
	var _manager: StreakManager = null

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return Proto.decode("streak." + type, InPacket.new(data).getFlatBuffer())

	func onDisconnect() -> void:
		_manager.clearOnLogin()

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.STREAK_INFO:
				_manager.onStreakInfoResponse(_decode("ResponseStreakInfo", data))
			ProtoCmd.STREAK_CLAIM_QUEST:
				_manager.onStreakClaimQuestResponse(_decode("ResponseStreakClaimQuest", data))
			ProtoCmd.STREAK_CLAIM_MILESTONE:
				_manager.onStreakClaimMilestoneResponse(_decode("ResponseStreakClaimMilestone", data))
			ProtoCmd.STREAK_QUEST_UPDATE:
				_manager.onStreakQuestUpdateResponse(_decode("ResponseStreakQuestUpdate", data))
			ProtoCmd.STREAK_RESTORE:
				_manager.onRestoreStreakResponse(_decode("ResponseRestoreStreak", data))
			ProtoCmd.STREAK_RESTORE_INFO:
				_manager.onRestoreInfoResponse(_decode("ResponseRestoreInfo", data))
			_:
				return false
		return true

	func sendRestoreStreakRequest(isRestore: bool) -> void:
		sendProtobuf(ProtoCmd.STREAK_RESTORE, Proto.encode("streak.RequestRestoreStreak", {"isRestore": isRestore}))

	func sendRestoreInfoRequest() -> void:
		sendProtobuf(ProtoCmd.STREAK_RESTORE_INFO)

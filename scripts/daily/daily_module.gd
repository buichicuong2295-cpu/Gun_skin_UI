## DailyModule — ported from src/game/daily/DailyModule.js (+ cmd/DailyReceivePacket.js, DailySendPacket.js as inner
## classes; field order = wire format): free online gold, clams, 28-day milestones, daily gold support (bankrupt
## shield) and the out-of-gold flow.
## Lobby / shop red dots: EVENT_REFRESH_RED_DOT. Claimed clam: CustomEvent.CLAIM_CLAM (payload = response).
## Room hooks (current scene, optional): setMyShieldActive(false) and onBankrupt() after a shield support.
## TODO(GĐ3): EventManager.refreshEvent(STREAK),
##            invite-friend / offer flows of showPopupBuyGold, StepTracking.
class_name DailyModule
extends RootNetworkHandler

const EVENT_REFRESH_RED_DOT := "DAILY_REFRESH_RED_DOT"
const EVENT_ONLINE_REWARD_CLAIMED := "DAILY_ONLINE_REWARD_CLAIMED"
const LAST_DAY_SHOW_FREE_GOLD := "LAST_DAY_SHOW_FREE_GOLD"

static var _instance: DailyModule = null

var remainTimeSupport := DailyModuleData.MAX_SUPPORT_TIME
var _waitingDayIndex := -1
var _lastTimeClaimMilestone := 0.0
var _idClamClaim = null


static func getInstance() -> DailyModule:
	if _instance == null:
		_instance = DailyModule.new()
	return _instance


func reset() -> void:
	remainTimeSupport = DailyModuleData.MAX_SUPPORT_TIME
	_waitingDayIndex = -1


func onDisconnect() -> void:
	reset()
	DailyModuleData.getInstance().clearOnLogin()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.DAILY_REWARD_GET:
			cmdReceiveOnlineRewardInfo(CmdOnlineRewardInfo.new(data))
			return true
		PacketId.DAILY_MILESTONE_INFO:
			cmdReceiveMilestoneInfo(CmdDailyMilestoneInfo.new(data))
			return true
		PacketId.DAILY_ONLINE_CLAIM:
			cmdReceiveClaimOnlineReward(CmdReceiveOnlineRewardClam.new(data))
			return true
		PacketId.DAILY_MILESTONE_CLAIM:
			cmdReceiveClaimDaily(CmdDailyReceiveClaim.new(data))
			return true
		PacketId.DAILY_SUPPORT_GOLD:
			cmdReceiveDailySupportGold(CmdReceiveDailySupportGold.new(data))
			return true
		PacketId.DAILY_CLAIM_CLAM:
			cmdReceiveClaimClam(CmdReceiveClaimClam.new(data))
			return false  # JS breaks out of the switch here
	return false


# ──────────────────────── Requests ────────────────────────

func sendDailyRewardInfoRequest() -> void:
	sendPacketId(PacketId.DAILY_REWARD_GET)
	sendPacketId(PacketId.DAILY_MILESTONE_INFO)


func sendDailySupportGold() -> void:
	sendPacketId(PacketId.DAILY_SUPPORT_GOLD)


## one milestone claim at a time (2 s guard)
func sendDailyClaimRequest(dayIndex: int) -> void:
	var now := TimeUtil.now()
	if _waitingDayIndex > 0 and now - _lastTimeClaimMilestone < 2:
		return
	_lastTimeClaimMilestone = now
	_waitingDayIndex = dayIndex
	var cmd := CmdDailyReqClaimReward.new()
	cmd.dayRequired = dayIndex + 1
	SystemManager.showProcessing()
	sendPacket(cmd)


func sendClaimClamReq(id: int, index: int) -> void:
	_idClamClaim = id
	var cmd := CmdSendClaimClam.new()
	cmd.clamId = id
	cmd.clamIndex = index
	SystemManager.showProcessing()
	sendPacket(cmd)


func sendOpenClamReq(id: int, index: int) -> void:
	sendClaimClamReq(id, index)


func sendClaimOnlineRewardReq() -> void:
	SystemManager.showProcessing()
	sendPacketId(PacketId.DAILY_ONLINE_CLAIM)


# ──────────────────────── Responses ────────────────────────

func cmdReceiveOnlineRewardInfo(cmd: CmdOnlineRewardInfo) -> void:
	var d := DailyModuleData.getInstance()
	d.setDailyOnlineReward(cmd.dailyOnlineReward)
	d.setClamInfoList(cmd.clamInfoList)
	d.setClamBonus(cmd.bonus)
	d.setClamGiftId(cmd.giftClaimId)
	refreshRedDot()


func cmdReceiveMilestoneInfo(cmd: CmdDailyMilestoneInfo) -> void:
	var d := DailyModuleData.getInstance()
	d.setDailyGifts(cmd.dailyList)
	d.setResetDailyTime(cmd.resetDailyTime)
	d.setIsMissLastRewards(cmd.isMissLastRewards)


func cmdReceiveClaimOnlineReward(cmd: CmdReceiveOnlineRewardClam) -> void:
	SystemManager.hideProcessing()
	if cmd.result == DailyModuleData.CLAIM_ONLINE_REWARD_SUCCESS:
		var d := DailyModuleData.getInstance()
		d.setDailyOnlineReward(DailyModuleData.DailyOnlineReward.new(cmd.onlineReward, cmd.nextClaimTime))
		LobbyModule.getInstance().getMyUserInfo()["gold"] = cmd.userGold
		EventBus.dispatchCustomEvent(EVENT_ONLINE_REWARD_CLAIMED, d.getDailyOnlineReward().getGold())
		refreshRedDot()
	else:
		PopupManager.showPopupSomethingWentWrong(cmd.result)


func cmdReceiveClaimClam(cmd: CmdReceiveClaimClam) -> void:
	SystemManager.hideProcessing()
	if cmd.result == DailyModuleData.CLAIM_CLAM_SUCCESS:
		var d := DailyModuleData.getInstance()
		d.setClamInfoList(cmd.clamInfoList)
		d.setClamBonus(cmd.bonus)
		cmd.clamId = _idClamClaim
		EventBus.dispatchCustomEvent(CustomEvent.CLAIM_CLAM, cmd)
		_idClamClaim = null
		refreshRedDot()
	else:
		PopupManager.showPopupSomethingWentWrong(cmd.result)


func cmdReceiveClaimDaily(cmd: CmdDailyReceiveClaim) -> void:
	SystemManager.hideProcessing()
	var dayIndex := _waitingDayIndex
	if dayIndex < 0:
		return
	_waitingDayIndex = -1
	if cmd.result == DailyModuleData.DAILY_REWARD_SUCCESS:
		var d := DailyModuleData.getInstance()
		d.setStatusAtIndex(dayIndex, DailyModuleData.DAILY_RECEIVED)
		for gift in d.getDailyGiftAtIndex(dayIndex):
			ItemsManager.getInstance().addItemInventoryAmount(gift["itemId"], gift["amount"])
		refreshRedDot()
	else:
		PopupManager.showPopupSomethingWentWrong(cmd.result)


## DAILY_SUPPORT_GOLD: support popup (after login it waits for the lobby), shield support used in a room
func cmdReceiveDailySupportGold(cmd: CmdReceiveDailySupportGold) -> void:
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	if not cmd.isSupport:
		return
	if cmd.remainTimeSupport == DailyModuleData.MAX_SUPPORT_TIME or cmd.remainTimeSupport == remainTimeSupport:
		cacheReceivedShieldSupport()
		var room := (Engine.get_main_loop() as SceneTree).current_scene
		if ScreenMgr.isInFreemodeScreen() and room:
			if room.has_method(&"setMyShieldActive"):
				room.setMyShieldActive(false)
			if room.has_method(&"onBankrupt"):
				room.onBankrupt()
	remainTimeSupport = cmd.remainTimeSupport
	var show := func():
		PopupManager.showPopupInform(cmd.msg, "emo_2.png", false, "popup_receive_gold_support")
	if ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOGIN:
		(Engine.get_main_loop() as SceneTree).create_timer(2.0).timeout.connect(show)  # LobbyModule.addLazyFunc
	else:
		show.call()


func setDailySupportRemain(t: int) -> void:
	remainTimeSupport = t


func canReceiveGoldSupport() -> bool:
	return remainTimeSupport > 0


## showGuiDaily: the daily gifts live in the medal shop now (its clam slot); GuiDaily is no longer opened
func showGuiDaily() -> void:
	MedalShopModule.getInstance().showMedalShop()


## haveDailyReward: from the pearl unlock level (15 by default) when there are clams or VIP
func haveDailyReward() -> bool:
	var req := UnlockFeatureData.getInstance().getLevelRequired(UnlockFeatureData.FEATURE_ID.PEARL)
	if req <= 0:
		req = 15
	var lvl := int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))
	if lvl > 0 and lvl < req:
		return false
	return DailyModuleData.getInstance().haveDailyReward()


## the shop / lobby show the free gift and clam state
func refreshRedDot() -> void:
	EventBus.dispatchCustomEvent(EVENT_REFRESH_RED_DOT, checkReddot())


## the daily / clam red dot || the VIP daily gifts can be claimed
func checkReddot() -> bool:
	var dataVip := VipData.getInstance()
	var vipReddot := dataVip.isAvailable() and dataVip.canClaimDailyGifts()
	return vipReddot or DailyModuleData.getInstance().checkReddot()


static func getCurrentNumOfDays() -> int:
	return floori(Time.get_unix_time_from_system() / 86400.0)


func cacheReceivedShieldSupport() -> void:
	UserData.setNumberFromKey(str(UserData.currentUserId) + "LAST_DAY_RECEIVE_SHIELD_SUPPORT", getCurrentNumOfDays())


func checkAlreadyReceivedShieldSupport() -> bool:
	return int(UserData.getNumberFromKey(str(UserData.currentUserId) + "LAST_DAY_RECEIVE_SHIELD_SUPPORT", 0)) == getCurrentNumOfDays()


func canReceivedShieldSupport() -> bool:
	if float(LobbyModule.getInstance().getMyUserInfo().get("gold", 0)) > 0:
		return false
	return not checkAlreadyReceivedShieldSupport()


## FLOW OUT OF GOLD: once a day the "free gold or buy gold" choice, else the bankrupt popups
func showGuiNotEnoughGoldInGame() -> void:
	var last := int(UserData.getNumberFromKey(LAST_DAY_SHOW_FREE_GOLD, 0))
	if getCurrentNumOfDays() - last >= 1 or GC.isLocal():
		showPopupFreeGoldAndBuyGold()
	else:
		PopupRuleManager.popupBankrupt()


func showPopupFreeGoldAndBuyGold() -> void:
	var popup := PopupManager.showPopupConfirm("PopupFreeGoldAndBuyGold", Localization.text("txt_gold_null"), "emo_10.png",
		func(): PopupRuleManager.popupBankruptFromUserAction(true),
		func():
			UserData.setNumberFromKey(LAST_DAY_SHOW_FREE_GOLD, getCurrentNumOfDays())
			showGuiGetFreeGold())
	if popup:
		popup.setBtnCloseVisible(true)
		popup.setStringYes(Localization.text("shop_buy_gold_text"))
		popup.setStringNo(Localization.text("get_gold_free"))


func showGuiGetFreeGold() -> void:
	GuiGetFreeGold.showGui()


func hideGuiGetFreeGold() -> void:
	var parent := PopupManager.getParentForPopup()
	var gui := parent.get_node_or_null("GuiGetFreeGold") if parent else null
	if gui:
		gui.hide_popup()


# ──────────────────────── Packets ────────────────────────

class CmdDailyReqClaimReward extends OutPacket:
	var dayRequired := 0

	func getId() -> int:
		return PacketId.DAILY_MILESTONE_CLAIM

	func writeData() -> void:
		putByte(dayRequired)


class CmdSendClaimClam extends OutPacket:
	var clamId := 0
	var clamIndex := 0

	func getId() -> int:
		return PacketId.DAILY_CLAIM_CLAM

	func writeData() -> void:
		putInt(clamId)
		putInt(clamIndex)


## DailyResponsePacketUtil.readClamInfoList: state 2 = the opening one, the others are then disabled
static func readClamInfoList(p: InPacket) -> Array:
	var n := p.getByte()
	var list := []
	var indexActive := -1
	for i in n:
		var id := p.getInt()
		var stateFromServer := p.getByte()  # 1: OPEN, 2: COOLDOWN
		if stateFromServer == 2:
			indexActive = i
		var claimTime := p.getInt()
		var openDuration := p.getInt()
		list.append(DailyModuleData.ClamInfo.new(id, claimTime, openDuration, i))
	if indexActive >= 0:
		var active: DailyModuleData.ClamInfo = list[indexActive]
		active.setState(DailyModuleData.CLAM_READY_TO_CLAIM if active.getRemainTime() <= 0 else DailyModuleData.CLAM_OPENING)
		for i in list.size():
			if i != indexActive:
				list[i].setState(DailyModuleData.CLAM_DISABLE)
	return list


static func readClamRewards(p: InPacket, list: Array) -> void:
	var size := p.getByte()
	for i in size:
		var clamId := p.getInt()
		var mn := p.getInt()
		var mx := p.getInt()
		for c in list:
			if c.getId() == clamId:
				c.setRangeReward(mn, mx)


class CmdOnlineRewardInfo extends InPacket:
	var dailyOnlineReward: DailyModuleData.DailyOnlineReward = null
	var clamInfoList: Array = []
	var clamUserLevel := 0
	var bonus := 0.0
	var giftClaimId := 0

	func readData() -> void:
		# daily gifts (unused)
		var size := getByte()
		for i in size:
			getByte()
			var nGift := getByte()
			for j in nGift:
				getInt()
				getByte()
				getInt()
		# reset dates (unused)
		size = getByte()
		for i in size:
			getByte()
		var gold := getInt()
		dailyOnlineReward = DailyModuleData.DailyOnlineReward.new(gold, getInt())
		clamInfoList = DailyModule.readClamInfoList(self)
		clamUserLevel = getInt()
		DailyModule.readClamRewards(self, clamInfoList)
		bonus = getDouble()
		giftClaimId = getInt()


class CmdDailyReceiveClaim extends InPacket:
	var result := 0

	func readData() -> void:
		result = getByte()


class CmdDailyMilestoneInfo extends InPacket:
	var dailyList: Array = []
	var resetDailyTime := 0
	var isMissLastRewards := false

	func readData() -> void:
		var size := getByte()
		for i in size:
			getByte()  # required = the index
			var status := getByte()
			var gifts := []
			var nGift := getByte()
			for j in nGift:
				var itemId := getInt()
				gifts.append({"itemId": itemId, "amount": getInt()})
			dailyList.append(DailyModuleData.DailyObject.new(i, status, gifts))
		isMissLastRewards = getBool()
		resetDailyTime = getInt()


class CmdReceiveDailySupportGold extends InPacket:
	var isSupport := false
	var remainTimeSupport := 0
	var msg := ""

	func readData() -> void:
		isSupport = getBool()
		remainTimeSupport = getShort()
		msg = getString() if isSupport else ""


class CmdReceiveClaimClam extends InPacket:
	var result := 0
	var clamInfoList: Array = []
	var gifts: Array = []  # {"itemId", "amount"}
	var bonus := 0.0
	var clamId = null

	func readData() -> void:
		result = getByte()
		if result < 0:
			return
		clamInfoList = DailyModule.readClamInfoList(self)
		var nGift := getByte()
		for i in nGift:
			var itemId := getInt()
			gifts.append({"itemId": itemId, "amount": getInt()})
		DailyModule.readClamRewards(self, clamInfoList)
		bonus = getDouble()


class CmdReceiveOnlineRewardClam extends InPacket:
	var result := 0
	var userGold := 0.0
	var onlineReward := 0
	var nextClaimTime := 0

	func readData() -> void:
		result = getByte()
		userGold = getDouble()
		onlineReward = getInt()
		nextClaimTime = getInt()

## MemberShipModule — ported from src/game/member-ship/MemberShipModule.js + network/MemberShipNetworkHandler.js
## The membership: state helpers (isActive, card icon / name), the popups (main, not available, coming soon,
## congrat / rating (MemberShipCongratPopup), reset / take vouchers, leveling, extend), goToPay (the piggy
## bank pack of the price still missing), canShowExtendPopup (lobby, end of month), and the network handler
## (registered in main.gd): MEMBER_SHIP_RANK_INFO / RANK_CHANGE / RANK_RESET / VOUCHERS_LIST (protobuf). Ranks are
## compared by rank, never by member id (Con Bang 7 is below Than Long 6).
## LobbyModule.addLazyFunc is kept here: _runOnLobby runs now in the lobby, else when the lobby screen comes.
## TODO: LogUtils (payment / BI tool logs) and SystemModule.sendClientLogRequest are not ported (no-ops).
class_name MemberShipModule
extends RootNetworkHandler

const LOG_TAG := "[MemberShipNetworkHandler]"
const LAZY_DELAY := 1.0  # the lobby's first-enter popups start 0.5 s after it shows

static var _instance: MemberShipModule = null

var data: MemberShipData = MemberShipData.getInstance()
var _popup: Node = null  # MemberShipPopup
var _lazyFuncs: Array = []  # Callable


static func getInstance() -> MemberShipModule:
	if _instance == null:
		_instance = MemberShipModule.new()
	return _instance


func onDisconnect() -> void:
	MemberShipData.getInstance().clearOnLogin()  # LoginManager.clearDataBeforeLogin
	_lazyFuncs = []


func getRemainTime() -> float:
	return data.getExpireTime() - TimeUtil.now() if data else 0.0


func getExpireTime() -> float:
	return data.getExpireTime() if data else 0.0


func getCurrentCardIcon() -> Dictionary:
	var currentMemberId := data.getCurrentMemberId() if data else 1
	return {"normalIcon": MemberShipUtils.getCardIconFile(currentMemberId),
		"smallIcon": MemberShipUtils.getCardIconSmallFile(currentMemberId)}


func getCurrentCardName() -> String:
	if not isActive():
		return Localization.text("not_yet_available")
	var currentMemberId := data.getCurrentMemberId() if data else 1
	return Localization.text("txt_member_ship_card_%d" % currentMemberId)


func isActive() -> bool:
	return getRemainTime() > 0


func getPopup() -> Node:
	return _popup if is_instance_valid(_popup) else null


func setPopup(popup: Node) -> void:
	_popup = popup


# ──────────────────────── Popups ────────────────────────

## add a named popup to the running scene (none when one with that name is there)
static func _addPopup(popup: Node, popupName: String, parent: Node = null) -> bool:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null or parent.has_node(popupName):
		popup.free()
		return false
	popup.name = popupName
	if popup is CanvasItem:
		(popup as CanvasItem).z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	return true


func showPopup() -> MemberShipPopup:
	if not data.isAvailable():
		showComingSoonPopup()
		return null
	var popup := MemberShipPopup.new()
	if not _addPopup(popup, "MemberShipPopup"):
		return null
	popup.show_popup()
	# TODO: SystemModule.sendClientLogRequest("MembershipPopup"), LogUtils.logPaymentAction(MEMBER_SHIP, VIEW)
	return popup


func showNotAvailablePopup() -> MemberShipNotAvailablePopup:
	var popup := MemberShipNotAvailablePopup.new()
	if not _addPopup(popup, "MemberShipNotAvailablePopup"):
		return null
	popup.show_popup()
	return popup


func showComingSoonPopup() -> MemberShipComingSoonPopup:
	var popup := MemberShipComingSoonPopup.new()
	if not _addPopup(popup, "MemberShipComingSoonPopup"):
		return null
	popup.show_popup()
	return popup


func showCongratPopup(cardId: int) -> MemberShipCongratPopup:
	var popup := MemberShipCongratPopup.new()
	if not _addPopup(popup, "MemberShipCongratPopup"):
		return null
	popup.setCongrat(cardId)
	popup.show_popup()
	return popup


## the rating result (down / down insured / keep) as a congrat popup; previousCardId: the rank before (DOWN_INSURED)
func showRatingPopup(cardId: int, type: int, previousCardId: int = 0) -> MemberShipCongratPopup:
	var popup := MemberShipCongratPopup.new()
	if not _addPopup(popup, "MemberShipRatingPopup"):
		return null
	popup.setRatingType(cardId, type, previousCardId)
	popup.show_popup()
	return popup


## vouchers: GiftVoucherManager.Info[]; previousCardId: the rank before (DOWN_INSURED)
func showResetPopup(cardId: int, type: int, vouchers: Array, previousCardId: int = 0) -> MemberShipResetPopup:
	var popup := MemberShipResetPopup.new()
	if not _addPopup(popup, "MemberShipResetPopup"):
		return null
	popup.setRatingType(cardId, type, previousCardId)
	popup.setVouchers(vouchers)
	popup.show_popup()
	return popup


func showTakeVouchersPopup(vouchers: Array) -> MemberShipTakeVoucherPopup:
	var popup := MemberShipTakeVoucherPopup.new()
	if not _addPopup(popup, "MemberShipTakeVoucherPopup"):
		return null
	popup.setCardID(MemberShipData.getInstance().getRealCurrentMemberId())
	popup.setVouchers(vouchers)
	popup.show_popup()
	return popup


func showLevelingPopup() -> MemberShipLevelingPopup:
	var popup := MemberShipLevelingPopup.new()
	if not _addPopup(popup, "MemberShipLevelingPopup"):
		return null
	popup.show_popup()
	return popup


## hideInfoPopups: close the popups showing membership data a new packet made stale (rank, points, milestones);
## called first by every membership packet handler. The notice popups (congrat / rating / reset / take voucher)
## are NOT closed here on purpose: they are what opens right after to tell the change (and the congrat popup
## reopens the main popup when it closes).
func hideInfoPopups() -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return
	for n in ["MemberShipPopup", "MemberShipNotAvailablePopup"]:
		var p := parent.get_node_or_null(n)
		if p and p.has_method(&"hide_popup"):
			p.hide_popup()


## the extend popup in the lobby: an active card below the top rank, at most 10 days before the month ends,
## twice a day
func canShowExtendPopup() -> bool:
	var now := Time.get_datetime_dict_from_system()
	var lastDayOfMonth := _daysInMonth(int(now["year"]), int(now["month"]))
	var currentDay := int(now["day"])
	var remainDay := lastDayOfMonth - currentDay
	if not isActive():
		return false
	if MemberShipData.getInstance().isMaxRank(MemberShipData.getInstance().getCurrentMemberId()):
		return false
	if remainDay > MemberShipConstants.REMAIN_DAY_TO_NOTIFY_EXTEND:
		return false
	var key := Time.get_date_string_from_system() + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))
	var count := int(UserData.getNumberFromKey(key, 0))
	if count < MemberShipConstants.EXTEND_POPUP_SHOW_SESSION_TIME:
		UserData.setNumberFromKey(key, count + 1)
		return true
	return false


static func _daysInMonth(year: int, month: int) -> int:
	if month == 2:
		return 29 if (year % 4 == 0 and year % 100 != 0) or year % 400 == 0 else 28
	return 30 if month in [4, 6, 9, 11] else 31


## the current member id, or -1 without a membership and points (0 with points)
func getUserMembershipLevelTrigger() -> int:
	var currentMemberId := MemberShipData.getInstance().getCurrentMemberId()
	var point3M := MemberShipData.getInstance().getPoint3M()
	if not isActive() or currentMemberId == MemberShipConstants.MEMBER_ID.NOT_AVAILABLE:
		return -1 if point3M == 0 else 0
	return currentMemberId


## the piggy bank pack of exactly the price still missing (else the piggy bank's choice); the shop without packs
func goToPay() -> void:
	var priceNeedToPay := MemberShipData.getInstance().getPriceNeedToPay()
	var minPrice := priceNeedToPay
	var packId := -1
	var evt15Packs := Event15Data.getInstance().getPacks()
	for pack in evt15Packs:
		if pack.price >= priceNeedToPay and pack.price <= minPrice:
			packId = pack.id
			minPrice = pack.price
	if evt15Packs.size() <= 0:
		ShopModule.getInstance().openShop()
		return
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, func():
		Event15Manager.getInstance().showPopup(Callable(), 0, packId))


## TODO: LogUtils.sendBIToolLog(action, getExtraDataMemberShipExtendPopup(action, revenue)) (LogUtils not ported)
func writeLogExtendPopup(_action: String, _revenue: float = 0) -> void:
	pass


# ──────────────────────── LobbyModule.addLazyFunc ────────────────────────

## run f in the lobby (now when it is the screen and I am logged in, else when it comes)
func _runOnLobby(f: Callable) -> void:
	var screen := ScreenMgr.getCurrScreen()
	if screen is LobbyLayer and int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)) > 0:
		f.call()
		return
	_lazyFuncs.append(f)
	if not ScreenMgr.screen_changed.is_connected(_onScreenChanged):
		ScreenMgr.screen_changed.connect(_onScreenChanged)


func _onScreenChanged(screenId: int) -> void:
	if screenId != ScreenMgr.SCREEN_ID.LOBBY or _lazyFuncs.is_empty():
		return
	var tree := Engine.get_main_loop() as SceneTree
	tree.create_timer(LAZY_DELAY).timeout.connect(func():
		if not (ScreenMgr.getCurrScreen() is LobbyLayer):
			return
		var fs := _lazyFuncs
		_lazyFuncs = []
		for f in fs:
			if f.is_valid():
				f.call())


func getLazyFuncs() -> Array:
	return _lazyFuncs


# ──────────────────────── MemberShipNetworkHandler ────────────────────────

func onGameMessage(id: int, packet: PackedByteArray) -> bool:
	match id:
		ProtoCmd.MEMBER_SHIP_RANK_INFO:
			onMemberShipInfoResponse(Proto.decode("membership.ResponseMembershipRankInfo", InPacket.new(packet).getFlatBuffer()))
			return true
		ProtoCmd.MEMBER_SHIP_RANK_CHANGE:
			onMemberShipRankChangeResponse(Proto.decode("membership.ResponseMembershipRankChange", InPacket.new(packet).getFlatBuffer()))
			return true
		ProtoCmd.MEMBER_SHIP_RANK_RESET:
			onMemberShipResetResponse(Proto.decode("membership.ResponseMembershipRankReset", InPacket.new(packet).getFlatBuffer()))
			return true
		ProtoCmd.MEMBER_SHIP_VOUCHERS_LIST:
			onMemberShipTakeVouchersResponse(Proto.decode("membership.ResponseMembershipVoucherList", InPacket.new(packet).getFlatBuffer()))
			return true
	return false


func sendMemberShipInfoRequest() -> void:
	sendProtobuf(ProtoCmd.MEMBER_SHIP_RANK_INFO)


func onMemberShipInfoResponse(response: Dictionary) -> void:
	var isntHavingCard := not data.isHavingCard() and data.isAvailable()
	data.setIsAvailable(true)
	data.setExpireTime(float(response.get("expireTime", 0)))
	data.setCost(float(response.get("cost", 0)))
	data.setCurrentMemberId(int(response.get("currentMemberId", 0)))
	data.setCurrentRank(int(response.get("currentRank", 0)))
	data.setRatingTime(float(response.get("ratingTime", 0)))
	data.setPoint3M(float(response.get("currentPoint", 0)))
	data.setRelegationPoint(float(response.get("relegationPoint", 0)))
	data.setPromotionPoint(float(response.get("promotionPointInt", 0)))
	data.setExpirePoint(float(response.get("expirePoint", 0)))
	var cardInfos := []
	for c in response.get("memberships", []):
		cardInfos.append(MemberShipCardInfo.createFromProtobuf(c))
	data.setInfos(cardInfos)
	hideInfoPopups()
	if isntHavingCard and data.isHavingCard():
		MapSagaModule.getInstance().onActiveMemberShipCard()
	EventBus.dispatchCustomEvent(CustomEvent.LOBBY_EXTEND_INFO_UPDATE)
	# TODO: LogUtils.logPaymentAction(MEMBER_SHIP, SHOW)


## ResponseMembershipRankChange: the rank changed (a payment): congrat when it went up (by rank, not by member id:
## Con Bang 7 -> Than Long 6 is up)
func onMemberShipRankChangeResponse(response: Dictionary) -> void:
	QuestModule.getInstance().sendQuestListRequest()  # benefits might have changed
	hideInfoPopups()
	ShopModule.getInstance().refreshShopInfoForOffer1st()
	var curId := int(response.get("currentMemberId", 0))
	var curRank := int(response.get("currentRank", 0))
	var prevRank := int(response.get("previousRank", 0))
	var f := func():
		if curRank > prevRank:
			MemberShipModule.getInstance().showCongratPopup(curId)
			LobbyModule.getInstance().sendGetPopupInfo()
	if ScreenMgr.getCurrScreen() is LobbyLayer:  # LobbyScene.instance
		f.call()
	else:
		_lazyFuncs.append(f)
		if not ScreenMgr.screen_changed.is_connected(_onScreenChanged):
			ScreenMgr.screen_changed.connect(_onScreenChanged)
	StreakManager.getInstance().onChangeMembershipLevel()


static func _vouchersFrom(list: Array) -> Array:
	var vouchers := []
	for v in list:
		vouchers.append(GiftVoucherManager.Info.createFromProtobuf(v))
	return vouchers


func onMemberShipResetResponse(response: Dictionary) -> void:
	QuestModule.getInstance().sendQuestListRequest()  # benefits might have changed
	hideInfoPopups()
	ShopModule.getInstance().refreshShopInfoForOffer1st()
	var vouchers := _vouchersFrom(response.get("vouchers", []))
	var cur := int(response.get("currentMemberId", 0))
	var prev := int(response.get("previousMemberId", 0))
	var curRank := int(response.get("currentRank", 0))
	var prevRank := int(response.get("previousRank", 0))
	var insured := bool(response.get("insuranceApplied", false))
	var R := MemberShipConstants.RATING
	_runOnLobby(func():
		var m := MemberShipModule.getInstance()
		# by rank, not by member id (the ids are not the order)
		if curRank > prevRank:
			m.showCongratPopup(cur)
			LobbyModule.getInstance().sendGetPopupInfo()
		elif curRank < prevRank:
			# the old rank's insurance limited the fall: the copy telling which rank insured, which gets the benefits
			var downType: int = R.DOWN_INSURED if insured else R.DOWN
			if vouchers.size() > 0:
				m.showResetPopup(cur, downType, vouchers, prev)
			else:
				m.showRatingPopup(cur, downType, prev)
		else:
			if vouchers.size() > 0:
				m.showResetPopup(cur, R.KEEP, vouchers)
			else:
				m.showRatingPopup(cur, R.KEEP))
	GiftVoucherManager.getInstance().getNetwork().sendInfoRequest()
	StreakManager.getInstance().onChangeMembershipLevel()


func onMemberShipTakeVouchersResponse(response: Dictionary) -> void:
	hideInfoPopups()
	var vouchers := _vouchersFrom(response.get("vouchers", []))
	_runOnLobby(func(): MemberShipModule.getInstance().showTakeVouchersPopup(vouchers))
	GiftVoucherManager.getInstance().getNetwork().sendInfoRequest()

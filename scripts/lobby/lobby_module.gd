## LobbyModule — ported subset of src/game/lobby/LobbyModule.js: user info (USER_INFO_REQ) and gun list (CONSTANTS)
## On every user info after a login (a reconnect too) the lobby screen opens (cmdReceiveUserInfo -> _checkNewAccount -> LOBBY).
class_name LobbyModule
extends RootNetworkHandler

static var _inst: LobbyModule = null

## LobbyModule._data (constants from CONSTANTS: evtFreemodeFishID, PEGASUS_MAP_ID, ...)
var _data := {}

## myUserInfo (UserInfo.js subset)
var myUserInfo := {"userId": 0, "userName": "", "level": 0, "exp": 0, "gold": 0.0, "ticket": 0, "avatar": "",
	"medal": 0.0, "snsName": "", "levelReborn": 0, "countryCode": ""}


static func getInstance() -> LobbyModule:
	if _inst == null:
		_inst = LobbyModule.new()
	return _inst


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.USER_INFO_REQ:
			cmdReceiveUserInfo(CmdLobbyGetUserInfo.new(data))
			return true
		PacketId.PROFILE_USERINFO:
			cmdReceiveUpdateUserInfo(CmdLobbyGetUserInfo.new(data))
			return true
		PacketId.CONSTANTS:
			onConstantsResponse(ConstantsResponse.new(data))
			return true
		ProtoCmd.INVENTORY_LIST:
			cmdReceiveInventory(Proto.decode("inventory.ResponseInventoryList", InPacket.new(data).getFlatBuffer()))
			return true
		ProtoCmd.ITEM_CONSTANT_INFO:
			onItemInfoResponseNew(Proto.decode("item.ResponseItemsConsts", InPacket.new(data).getFlatBuffer()))
			return true
		ProtoCmd.CONSTANTS:
			onConstantsResponse2(Proto.decode("profile.ResponseConstants", InPacket.new(data).getFlatBuffer()))
			return true
		PacketId.EXPIRED_ITEMS_INFO:
			onExpiredItemsInfo(InPacket.new(data))
			return true
		PacketId.REFUND_WARNING:
			onRefundWarning(InPacket.new(data))
			return true
		PacketId.PROFILE_DAILY_ONLINE:
			var p := InPacket.new(data)
			updateDailyTime(p.getInt(), p.getInt())
			return true
		ProtoCmd.POPUP_BANKRUPT_IDS:
			onBankruptPopup(Proto.decode("popup.ResponsePopupBankruptIDs", InPacket.new(data).getFlatBuffer()))
			return true
		ProtoCmd.AUTO_POPUP_INFO:
			onAutoPopupInfo(Proto.decode("popup.ResponseAutoPopupInfo", InPacket.new(data).getFlatBuffer()))
			return true
	return false


## sendGetBankruptPopupInfo (login): the bankrupt popup ids / count -> PopupRuleManager
func sendGetBankruptPopupInfo() -> void:
	sendProtobuf(ProtoCmd.POPUP_BANKRUPT_IDS)


## onBankruptPopup (popup.ResponsePopupBankruptIDs): ids (PopupID), unitShowCnt, popupBankruptTestType
func onBankruptPopup(r: Dictionary) -> void:
	PopupRuleManager.setMaxCnt(int(r.get("unitShowCnt", 0)))
	PopupRuleManager.setPopupBankruptIds(r.get("ids", []) if r.get("ids") else [])
	PopupRuleManager.setPopupBankruptTestType(str(r.get("popupBankruptTestType", "")))


## sendGetAutoPopupInfo: split from POPUP_BANKRUPT_IDS (bankrupt only) — the lobby popup ids + first pay offer channels
func sendGetAutoPopupInfo() -> void:
	sendProtobuf(ProtoCmd.AUTO_POPUP_INFO)


## onAutoPopupInfo (popup.ResponseAutoPopupInfo): lobbyIds, lobbyShowCnt, popupLobbyTestType, offer1stShownChannels
## -> PopupRuleManager
func onAutoPopupInfo(r: Dictionary) -> void:
	PopupRuleManager.setLobbyPopupIds(r.get("lobbyIds", []) if r.get("lobbyIds") else [])
	PopupRuleManager.setLobbyShowCnt(int(r.get("lobbyShowCnt", 0)))
	PopupRuleManager.setPopupLobbyTestType(str(r.get("popupLobbyTestType", "")))
	PopupRuleManager.setOffer1stShownChannels(r.get("offer1stShownChannels", []) if r.get("offer1stShownChannels") else [])


## sendGetPopupInfo: every trigger that refreshes the popup rules (login, membership change, after a payment) —
## two round trips on the wire, grouped so neither is forgotten
func sendGetPopupInfo() -> void:
	sendGetBankruptPopupInfo()
	sendGetAutoPopupInfo()


## onConstantsResponse2 (protobuf CONSTANTS): the pinball's gems per shot / min gold / min gems, web pay, build
func onConstantsResponse2(r: Dictionary) -> void:
	var pinball: Dictionary = r.get("pinball", {}) if r.get("pinball") else {}
	_data["evtWheelTicket"] = int(pinball.get("ticketPerRound", 0))
	_data["WheelGold"] = float(pinball.get("minGold", 0))
	_data["WheelTicket"] = float(pinball.get("minTicket", 0))
	_data["directWebPay"] = bool(r.get("directWebPay", false))
	if r.has("serverBuildVersion"):
		_data["serverCommitHash"] = str(r["serverBuildVersion"])


## onExpiredItemsInfo: the items that ran out (LobbyLayer's queue: PopupNotiExpiredItems.checkAndShow reads them)
func onExpiredItemsInfo(p: InPacket) -> void:
	var ids := []
	var n := p.getByte()
	for i in n:
		ids.append(p.getInt())
	_data["expiredItemIds"] = ids


## DataLobbyModule.updateDailyTime(limitTime, onlineTime) (minutes; PROFILE_DAILY_ONLINE): the lobby's playing-time limit
func updateDailyTime(limitTime: int, onlineTime: int) -> void:
	_data["limitTime"] = limitTime
	_data["onlineTime"] = onlineTime
	_data["timeServerResponse"] = Time.get_ticks_msec()


## onRefundWarning (RefundWarningResponse: a string): the warning the lobby shows on the next first enter
func onRefundWarning(p: InPacket) -> void:
	_data["warningMessage"] = p.getString()


## DataLobbyModule: the lobby constants (evtWheelTicket / WheelGold / WheelTicket, directWebPay, ...)
func getData() -> Dictionary:
	return _data


func getExpiredItemIds() -> Array:
	return _data.get("expiredItemIds", [])


func sendUpdateInventory() -> void:
	sendPacketId(ProtoCmd.INVENTORY_LIST)


func sendItemInfoRequest() -> void:
	sendProtobuf(ProtoCmd.ITEM_CONSTANT_INFO)


## cmdReceiveInventory(ResponseInventoryList): consumables (quantity) and timed items (remain seconds); after the
## first list, new items (ItemsManager.hasNewItem) show the inventory red dot; skin state (InventoryManager)
## TODO(GĐ3): bullet reset / room refresh while in a room, ItemsManager.syncSecretSkinAttributes
func cmdReceiveInventory(r: Dictionary) -> void:
	_data["levelUnlockInventory"] = r.get("levelUnlockFt", 0)
	var im := ItemsManager.getInstance()
	if _receivedInventory and im.hasNewItem(r.get("simpleItems", []), r.get("expiredItems", [])):
		showReddotInventory()
	im.clear()
	for item in r.get("simpleItems", []):
		im.addItemInventory(item["itemId"], ItemData.create(item["itemId"], item.get("quantity", 0), -1), true)
	var now := SystemModule.getInstance().getTimeServer() / 1000.0
	for item in r.get("expiredItems", []):
		im.addItemInventory(item["itemId"], ItemData.create(item["itemId"], 0, item.get("expiredSec", 0) - now), true)
	# vip coupons
	if r.get("vipCouponsNew") is Array:
		ItemVipCoupon.getInstance().setCouponNew(ItemVipCoupon.Coupon.createFromArrayObject(r["vipCouponsNew"]))
	# inventory skin state
	var skinState = r.get("skinState")
	if skinState is Dictionary:
		InventoryManager.getInstance().setNewSkinIds(Array(skinState.get("newSkinIds", [])))
		InventoryManager.getInstance().setShowSkinIds(Array(skinState.get("showSkinIds", [])))
	# set (_updateItemSet)
	if r.get("equipIds") is Array:
		ItemSet.getMine().updateFromIds(r["equipIds"])
	OfferManager.getInstance().setOfferCouponsFromProto(r.get("offerCoupons", []))  # OfferCouponData
	_receivedInventory = true
	EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UPDATED, -1)
	BlindBoxManager.getInstance().checkAndQuickOpenBlindBox()
	EndlessBossManager.getInstance().onNormalInventoryResponse()


## setReddotInventoryVisible: kept in UserData ("reddot_inventory"), LobbyScene.setReddotInventoryVisible
func setReddotInventoryVisible(v: bool) -> void:
	UserData.setBoolFromKey("reddot_inventory", v)
	var lobby := ScreenMgr.getCurrScreen()
	if lobby is LobbyLayer:
		(lobby as LobbyLayer).refreshReddotInventory()


func showReddotInventory() -> void:
	setReddotInventoryVisible(true)


func hideReddotInventory() -> void:
	setReddotInventoryVisible(false)


var _receivedInventory := false
## DataLobbyModule._inventoryItemsMap (InventoryItem: action / time / val1..3 / cooldown / expiredTime), game items, buffs
var _inventoryItemsMap := {}
var _listGameItems := []
var _buffItemMap := {}


## onItemInfoResponseNew(ResponseItemsConsts)
## TODO(GĐ3): interact menu refresh, ItemsManager.updateConfig, buff id -> fish id map
func onItemInfoResponseNew(r: Dictionary) -> void:
	_inventoryItemsMap.clear()
	for inv in r.get("inventories", []):
		var skill: Dictionary = inv.get("skill", {})
		var vals: Array = skill.get("doubleVal", [])
		_inventoryItemsMap[inv["itemId"]] = {"itemId": inv["itemId"], "action": skill.get("action", 0),
			"time": skill.get("time", 0), "extraValues": vals, "val1": vals[0] if vals.size() > 0 else 0.0,
			"val2": vals[1] if vals.size() > 1 else 0.0, "val3": vals[2] if vals.size() > 2 else 0.0,
			"cooldown": skill.get("cooldown", 0), "expiredTime": inv.get("expiredTime", 0.0)}
	_listGameItems = r.get("items", [])
	for b in r.get("buffs", []):
		_buffItemMap[b.get("id", 0)] = b
	ItemVipCoupon.getInstance().updateData()


## getData().getInventoryItem(id): the InventoryItem fields, or {} when the server sent none
func getInventoryItem(id: int) -> Dictionary:
	return _inventoryItemsMap.get(id, {})


func getBuffItemMap() -> Dictionary:
	return _buffItemMap


## getData().getGameItem(id): the item's constants from ResponseItemsConsts (GameItem.goldBuy = prizeByChannel)
func getGameItem(id: int) -> Dictionary:
	for it in _listGameItems:
		if it.get("itemId", 0) == id:
			return it
	return {}


func reqGetUserInfo() -> void:
	sendPacketId(PacketId.USER_INFO_REQ)


func cmdReceiveUserInfo(cmd: CmdLobbyGetUserInfo) -> void:
	myUserInfo.merge(cmd.userInfo, true)
	UserData.currentUserId = cmd.userInfo["userId"]
	SystemManager.hideProcessing()
	callDelegates(&"onUserInfo", myUserInfo)
	EventBus.dispatchCustomEvent(CustomEvent.PROFILE_UPDATED, myUserInfo)
	# _checkNewAccount after every login, a reconnect too: the lobby (a room / mini-game the disconnect left is gone on
	# the server: no fish, nobody shooting); a new account -> the tutorial room
	if not TutorialManager.getInstance().checkNewAccount():
		ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)


func sendUpdateProfileUserInfo() -> void:
	sendPacketId(PacketId.PROFILE_USERINFO)


## cmdReceiveUpdateUserInfo (PROFILE_USERINFO, same layout as USER_INFO_REQ): refresh the lobby (gold counts up by
## the delta, name / avatar red dots) or my gold in the free-mode room; the mini-game menu
func cmdReceiveUpdateUserInfo(cmd: CmdLobbyGetUserInfo) -> void:
	var goldDelta := float(cmd.userInfo["gold"]) - float(myUserInfo.get("gold", 0))
	for k in ["userId", "userName", "level", "exp", "gold", "ticket", "medal", "accountdate", "snsName",
			"levelReborn", "expBuff", "convertGross"]:
		myUserInfo[k] = cmd.userInfo[k]
	if goldDelta != 0:
		EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UPDATED, ItemConstants.ITEM_ID.GOLD)  # UserInfo.setGold
	callDelegates(&"onUserInfo", myUserInfo)  # LobbyScene.updateUserInfo
	var screen := ScreenMgr.getCurrScreen()
	if screen is LobbyLayer:
		var lobby := screen as LobbyLayer
		lobby.effectUpdateGold(myUserInfo["gold"], goldDelta)
		lobby.checkName()
		lobby.refreshRedDotAvatar()
	elif ScreenMgr.isInFreemodeScreen() and screen is RoomScene:
		var room := screen as RoomScene
		if room.getUserById(int(myUserInfo["userId"])):
			room.updateGoldFromServer(myUserInfo["gold"])
	MiniGameManager.getInstance().refreshMenu()
	EventBus.dispatchCustomEvent(CustomEvent.PROFILE_UPDATED, myUserInfo)


func getMyUserInfo() -> Dictionary:
	return myUserInfo


## UserInfo.isShownNewbieGift / cacheShowNewbieGift: UserData "NewbieGiftShown_<userId>"
func isShownNewbieGift() -> bool:
	return UserData.getBoolFromKey("NewbieGiftShown_" + str(myUserInfo.get("userId", 0)), false)


func cacheShowNewbieGift() -> void:
	UserData.setBoolFromKey("NewbieGiftShown_" + str(myUserInfo.get("userId", 0)), true)


## game.userData.addItemsToInventory(items) (UserInfo.js): RewardItemData / ItemGiftData (getID, getAmount)
func addItemsToInventory(items: Array) -> void:
	for itemData in items:
		if itemData:
			addItemToInventory(itemData.getID(), itemData.getAmount())


## game.userData.addItemToInventory(id, amount): gold / gem (ticket) / medal on my user info, the rest in ItemsManager
func addItemToInventory(id: int, amount: float, _exp: float = -1) -> void:
	var key := ""
	match id:
		ItemConstants.ITEM_ID.GOLD:
			key = "gold"
		ItemConstants.ITEM_ID.GEM:
			key = "ticket"
		ItemConstants.ITEM_ID.MEDAL:
			key = "medal"
	if key != "":
		myUserInfo[key] = myUserInfo.get(key, 0) + amount
		EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UPDATED, id)
		return
	ItemsManager.getInstance().addItemInventoryAmount(id, amount)


## game.userData.removeItemFromInventory(id, amount)
func removeItemFromInventory(id: int, amount: float) -> void:
	ItemsManager.getInstance().addItemInventoryAmount(id, -amount)


## game.userData.checkResource(itemId, value): gem is `ticket`
func checkResource(item_id: int, value: float) -> bool:
	match item_id:
		ItemUtils.ITEM_ID_GOLD:
			return myUserInfo["gold"] >= value
		ItemUtils.ITEM_ID_GEM:
			return myUserInfo["ticket"] >= value
		ItemUtils.ITEM_ID_MEDAL:
			return myUserInfo["medal"] >= value
	return false


## onConstantsResponse: the ConstantsResponse fields are kept in _data (DataLobbyModule subset; tutorialLimitedLevel
## is read from there), the gun list / gun by level, daily support, slot three, event16 theme, trial map, Pegasus
## broadcast, mini-game menu
func onConstantsResponse(response: ConstantsResponse) -> void:
	_data.merge(response.values, true)
	_data["namingCnt"] = response.namingCnt
	_data["renamePrice"] = response.namingPrice
	_data["dailySupportRemain"] = response.dailySupportRemain
	RoomModule.getInstance().updateGunList(response.gunList)
	RoomModule.getInstance().updateGunByLevel(response.gunByLevel)
	DailyModule.getInstance().setDailySupportRemain(response.dailySupportRemain)
	SlotThreeData.getInstance().setIsEnable(bool(response.values.get("SLOT_THREE_AVAILABLE", false)))
	var nb: int = response.values.get("NUM_BOUNCING_PIRANHA", -1)
	if nb >= 0 and nb <= 3:
		Bullet.BULLET_PIRANHA_MAX_BOUNCING = nb  # PhysicConstant.BULLET_PIRANHA_MAX_BOUNCING
	Event16Manager.getInstance().setTheme(int(response.values.get("EVENT16_THEME", 0)))
	MapSagaModule.getInstance().setTrialMapId(response.values["TRIAL_MAP_ID"])
	MapSagaModule.getInstance().setTrialMapCount(response.values["TRIAL_MAP_COUNT"])
	PegasusBroadcast.broadcast()
	MiniGameManager.getInstance().refreshMenu()


## LobbyReceivePacket.js CmdLobbyGetUserInfo
class CmdLobbyGetUserInfo extends InPacket:
	var userInfo := {}
	var currTime := 0

	func readData() -> void:
		var u := {}
		u["userId"] = getInt()
		u["userName"] = getString()
		u["level"] = getInt()
		u["exp"] = getInt()
		u["gold"] = getDouble()
		currTime = getInt()
		u["ticket"] = getInt()
		u["avatar"] = getString()
		u["isRegister"] = getBool()
		u["medal"] = getDouble()
		u["accountdate"] = getInt()
		u["snsName"] = getString()
		u["levelReborn"] = getInt()
		u["expBuff"] = getInt() / 100.0
		u["accountPaymentId"] = getString()
		u["countryCode"] = getString()
		u["convertGross"] = getDouble()
		u["orgAvatar"] = getString()
		u["portalId"] = getDouble()
		u["fullSocialId"] = getString()
		u["segmentPU"] = getString()
		userInfo = u


## LobbyReceivePacket.js ConstantsResponse; every named field goes to `values` (field order = wire format)
class ConstantsResponse extends InPacket:
	var namingCnt := 0
	var namingPrice := 0
	var dailySupportRemain := 0
	var gunList: Array = []
	var gunByLevel := {}
	var values := {}

	func readData() -> void:
		namingCnt = getByte()
		namingPrice = getInt()
		dailySupportRemain = getShort()
		var gunCnt := getByte()
		for i in gunCnt:
			var gun_id := getInt()
			gunList.append({"gunID": gun_id, "gunPower": getInt()})
		for k in ["MINIGAME2_DAILY_GIFT_SEND", "MINIGAME2_DAILY_GIFT_RECEIVED", "MINIGAME2_DAILY_GOLD_SEND",
				"MINIGAME2_DAILY_GOLD_RECEIVED", "MINIGAME3_DAILY_GIFT_RECEIVED", "MINIGAME3_DAILY_GIFT_SEND",
				"MINIGAME3_LIMIT_LEVEL", "MINIGAME1_LIMIT_LEVEL", "MINIGAME2_LIMIT_LEVEL"]:
			values[k] = getInt()
		values["MINIGAME_PENALTY_LIMIT_LEVEL"] = 0
		for k in ["tutorialLimitedLevel", "mg4LimitLevel", "evtFreemodeFishID", "evtWheelTicket", "WheelGold",
				"WheelTicket", "MINIGAME5_LIMIT_LEVEL", "MINIGAME5_DAILY_GIFT_SEND", "MINIGAME5_DAILY_GIFT_RECEIVED"]:
			values[k] = getInt()
		values["SLOT_THREE_AVAILABLE"] = getBool()
		values["BINGO_TIME_EACH_NUMBER"] = getInt() / 1000.0  # BingoScene.TIME_EACH_NUMBER
		values["PEARL_FROM_GOLD"] = getInt()
		values["EVENT16_THEME"] = getByte()
		values["NUM_BOUNCING_PIRANHA"] = getByte()
		values["MIN_PRICE_ZLP_CONFIRM"] = getInt()
		values["PEGASUS_MAP_ID"] = getInt()
		values["PEGASUS_ID"] = getInt()
		values["PEGASUS_NEXT_SEC"] = getDouble()
		values["TRIAL_MAP_ID"] = getInt()
		values["TRIAL_MAP_COUNT"] = getInt()
		readGunByLevel()
		values["MIN_GOLD_MINIGAME"] = getInt()
		values["MIN_GEM_MINIGAME"] = getInt()
		values["MAX_DECREASE_ITEM_PERCENT"] = getInt()
		var antiBombFishSize := getByte()
		var ids := []
		for i in antiBombFishSize:
			ids.append(getInt())
		values["ANTI_BOMB_FISH_IDS"] = ids

	func readGunByLevel() -> void:
		gunByLevel = {}
		var n := getByte()
		for i in n:
			var gunPower := getInt()
			gunByLevel[gunPower] = getInt()

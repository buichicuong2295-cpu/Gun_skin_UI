## AccumulatePayModule — ported from src/game/event/event01/AccumulatePayModule.js (+ cmd/AccumulatePayReceivePacket.js,
## cmd/AccumulatePaySendPacket.js, logic/AccumulateObject.js): event 01 "accumulated top-up" — pay milestones
## (chests) to claim, VIP HUD / bullet items shown in the room.
class_name AccumulatePayModule
extends RootNetworkHandler

const RESULT_CODE_SUCCESS := 1

static var _instance: AccumulatePayModule = null

var _accumulatePopup: Node = null
var dataInfoResponse: CmdInfoResponse = null
var _popupFlag := false
var _theme := 0
var _cacheMilestoneStatusList: Array = []  # status before the claim request: the claim response shows those gifts
var _icon: Node = null


static func getInstance() -> AccumulatePayModule:
	if _instance == null:
		_instance = AccumulatePayModule.new()
	return _instance


func reset() -> void:
	dataInfoResponse = null
	_cacheMilestoneStatusList = []


func onDisconnect() -> void:
	reset()


## expired days of an item given by the milestones (itemsInfo expiredTime is in hours)
func getTimeConst(itemId: int) -> int:
	if dataInfoResponse:
		for info in dataInfoResponse.itemsInfo:
			if info["itemId"] == itemId:
				return int(floor(info["expiredTime"] / 24.0))
	return 0


func _serverNow() -> float:
	return SystemModule.getInstance().getTimeServer() / 1000.0


func getRemainTime() -> float:
	if dataInfoResponse == null:
		return 0
	return max(0.0, dataInfoResponse.eventTimeEnd - _serverNow())


func getRemainTimeItemVip(itemId: int) -> float:
	if dataInfoResponse == null:
		return 0
	for e in dataInfoResponse.equipInfo:
		if e["itemId"] == itemId:
			return e["expiredTime"] - _serverNow()
	return 0


## checkAndShowEvt01Popup(parent, zOrder, callback): resources ship with the build
func checkAndShowEvt01Popup(parent: Node = null, zOrder: int = 0, callback: Callable = Callable()) -> void:
	showEvt01Popup(parent if parent else PopupManager.getParentForPopup(), zOrder, callback)


func showEvt01Popup(parent: Node, zOrder: int, callback: Callable) -> void:
	var popupName := "PopupEvt01"  # CONSTANTS.NODE_NAME.POPUP_EVT01
	if not is_instance_valid(parent) or parent.has_node(popupName):
		return
	var layer := GuiAccumulatePay.new()
	layer.name = popupName
	layer.z_index = zOrder
	layer.setHideCallback(callback)
	parent.add_child(layer)


func onGameMessage(cmdId: int, packet: PackedByteArray) -> bool:
	match cmdId:
		PacketId.ACCUMULATE_INFO_RESPONSE:
			cmdInfoResponse(CmdInfoResponse.new(packet))
			return true
		PacketId.ACCUMULATE_MILESTONE_INFO:
			cmdMileStoneInfoResponse(CmdMileStoneInfoResponse.new(packet))
			return true
		PacketId.ACCUMULATE_CLAIM:
			cmdAccumulateClaimResponse(CmdAccumulateClaimResponse.new(packet))
			return true
		PacketId.ACCUMULATE_INGAME_INFO_RESPONSE:
			cmdReceiveIngameInfoResponse(IngameInfoVIPResponse.new(packet))
			return true
		PacketId.ACCUMULATE_RESET_RESPONSE:
			cmdReceiveAccumulatePayReset(AccumulatePayResetResponse.new(packet))
			return true
	return false


func cmdInfoResponse(cmd: CmdInfoResponse) -> void:
	dataInfoResponse = cmd
	_theme = cmd.themeId
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_01)
	var icon = getEvt01Icon()
	if icon and icon.has_method("refreshIcon"):
		icon.refreshIcon()


func cmdMileStoneInfoResponse(cmd: CmdMileStoneInfoResponse) -> void:
	if dataInfoResponse == null:
		return  # JS would throw here (the guard is commented out); the info response always comes first
	dataInfoResponse.payValue = cmd.payValue
	for i in cmd.length:
		dataInfoResponse.updateStatus(i, cmd.statusList[i])
	setReddotVisible(haveReddot())


func sendInfoRequest() -> void:
	sendPacketId(PacketId.ACCUMULATE_INFO_RESPONSE)


func sendAccumulateClaimRequest(id: int) -> void:
	_cacheMilestoneStatusList = dataInfoResponse.milestoneList.map(func(m): return m.status)
	var req := CmdAccumulateClaimReward.new()
	req.index = id
	sendPacket(req)


func cmdAccumulateClaimResponse(cmd: CmdAccumulateClaimResponse) -> void:
	if cmd.result != RESULT_CODE_SUCCESS:
		return
	var listGift := []
	var milestoneList: Array = dataInfoResponse.milestoneList
	for i in cmd.length:
		var milestone: MilestonePay = milestoneList[i]
		# _cacheMilestoneStatusList, not milestone.status: an info response can arrive before the claim response
		var prevStatus = _cacheMilestoneStatusList[i] if i < _cacheMilestoneStatusList.size() else null
		var newStatus: int = cmd.statusList[i]
		dataInfoResponse.updateStatus(i, newStatus)
		if newStatus == 2 and prevStatus == 1:
			listGift.append_array(milestone.giftList)
	var giftDataArr := listGift.map(func(g): return RewardItemData.createWithData(g.itemID, g.amount))
	# timed items (getTimeConst days) go into the inventory now
	for g in listGift:
		var exp := getTimeConst(g.itemID) * 3600 * 24
		if exp > 0:
			ItemsManager.getInstance().addItemInventoryAmount(g.itemID, g.amount, exp)
	var accPopup = getAccumulatePopup()
	if accPopup:
		accPopup.updateListDisplay(true)
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_01)
	var popup := InboxRewardLayer.showLayer(_mergeItems(giftDataArr))
	if popup:
		popup.setCallback(func():
			if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
				LobbyModule.getInstance().call("sendUpdateProfileUserInfo"))


## ItemUtils.mergeItems(RewardItemData[]): one entry per item id (RewardItemData.mergeItem)
static func _mergeItems(items: Array) -> Array:
	var out := []
	var byId := {}
	for item in items:
		if byId.has(item.getID()):
			byId[item.getID()].mergeItem(item)
		else:
			var copy := RewardItemData.createWithData(item.getID(), item.getAmount())
			copy.setEXP(item.getEXP())
			copy.setDays(item.getDays())
			byId[item.getID()] = copy
			out.append(copy)
	return out


## VIP HUD / sun / rainbow bullet of the users in the room (RoomModule.equipments)
func cmdReceiveIngameInfoResponse(cmd: IngameInfoVIPResponse) -> void:
	var serverTime := _serverNow()
	for info in cmd.VipInfoList:
		if info["expiredHUD"] > serverTime:
			_equip(info["userId"], [ItemConstants.ITEM_ID.EVENT_HUD])
		if info["expiredBulletSun"] > serverTime:
			_equip(info["userId"], [ItemConstants.ITEM_ID.EVENT_SUN])
		elif info["expiredRainBow"] > serverTime:
			_equip(info["userId"], [ItemConstants.ITEM_ID.EVENT_RAINBOW])


func _equip(userId: int, listItem: Array) -> void:
	if RoomScene.instance and RoomScene.instance.has_method("equipments"):
		RoomScene.instance.equipments(userId, listItem)


func cmdReceiveAccumulatePayReset(cmd: AccumulatePayResetResponse) -> void:
	if cmd.text != "":
		PopupManager.inform(cmd.text, Emoticon.random(Emoticon.GROUP_POSITIVE))
		var p = getAccumulatePopup()
		if p:
			p._hide()


func haveAccumulate() -> bool:
	return getRemainTime() > 0


func haveReddot() -> bool:
	if dataInfoResponse == null:
		return false
	for m in dataInfoResponse.milestoneList:
		if m.status == 1:
			return true
	return false


func showHintVip(worldPos: Vector2, itemID: int, res: String) -> void:
	var accPopup = getAccumulatePopup()
	if accPopup:
		accPopup.showHintItemVip(worldPos, itemID, res)


func removeHintItemVip() -> void:
	var accPopup = getAccumulatePopup()
	if accPopup:
		accPopup.removeHintItemVip()


func getData() -> CmdInfoResponse:
	return dataInfoResponse


func setEvt01Icon(icon: Node) -> void: _icon = icon
func getEvt01Icon() -> Node: return _icon if is_instance_valid(_icon) else null


func setReddotVisible(v: bool) -> void:
	var icon = getEvt01Icon()
	if icon and icon.has_method("setRedDotVisible"):
		icon.setRedDotVisible(v)


func resetFlags() -> void:
	_popupFlag = false


func setAccumulatePopup(node: Node) -> void: _accumulatePopup = node
func getAccumulatePopup() -> Node: return _accumulatePopup if is_instance_valid(_accumulatePopup) else null


func isClaimedAll() -> bool:
	if dataInfoResponse == null:
		return false
	for m in dataInfoResponse.milestoneList:
		if m.status != 2:
			return false
	return true


func hasItem(itemId: int) -> bool:
	if dataInfoResponse == null:
		return false
	for m in dataInfoResponse.milestoneList:
		for g in m.giftList:
			if g.itemID == itemId:
				return true
	return false


func getIconFile() -> String:
	var file := "event01_icon_%d.png" % _theme
	return file if ResMgr.getTexture(file) else "event01_icon_0.png"


# ──────────────────────── Packets ────────────────────────

class MilestonePay extends RefCounted:
	var milestone: float = 0
	var status: int = 0
	var giftSize: int = 0
	var giftList: Array = []  # GiftList[]


class GiftList extends RefCounted:
	var itemID: int = 0
	var type: int = 0
	var amount: float = 0


class CmdInfoResponse extends InPacket:
	var nMilestoneSize := 0
	var milestoneList: Array = []  # MilestonePay[]
	var payValue: float = 0
	var nMilestone := 0
	var equipSize := 0
	var equipInfo: Array = []  # {itemId, expiredTime}
	var eventTimeStart: float = 0
	var eventTimeEnd: float = 0
	var itemSize := 0
	var itemsInfo: Array = []  # {itemId, expiredTime}
	var themeId := 0

	func readData() -> void:
		milestoneList = []
		nMilestoneSize = getByte()
		for i in nMilestoneSize:
			var m := MilestonePay.new()
			m.milestone = getDouble()
			m.status = getByte()
			m.giftSize = getByte()
			for j in m.giftSize:
				var g := GiftList.new()
				g.itemID = getInt()
				g.type = getByte()
				g.amount = getInt()
				m.giftList.append(g)
			milestoneList.append(m)
		payValue = getDouble()
		nMilestone = getByte()
		equipSize = getByte()
		equipInfo = []
		for i in equipSize:
			equipInfo.append({"itemId": getInt(), "expiredTime": getInt()})
		eventTimeStart = getInt()
		eventTimeEnd = getInt()
		itemSize = getByte()
		itemsInfo = []
		for i in itemSize:
			itemsInfo.append({"itemId": getInt(), "expiredTime": getInt()})
		themeId = posmod(getByte(), 4)

	func updateStatus(id: int, s: int) -> void:
		milestoneList[id].status = s


class CmdMileStoneInfoResponse extends InPacket:
	var length := 0
	var statusList: Array = []
	var payValue: float = 0
	var milestone := 0

	func readData() -> void:
		statusList = []
		length = getByte()
		for i in length:
			statusList.append(getByte())
		payValue = getDouble()
		milestone = getByte()


class CmdAccumulateClaimResponse extends InPacket:
	var result := 0
	var index := 0
	var length := 0
	var statusList: Array = []
	var expiredHUD := 0
	var expiredRainbow := 0
	var expiredBulletSun := 0

	func readData() -> void:
		statusList = []
		result = getByte()
		index = getByte()
		length = getByte()
		for i in length:
			statusList.append(getByte())
		expiredHUD = getInt()
		expiredRainbow = getInt()
		expiredBulletSun = getInt()


class IngameInfoVIPResponse extends InPacket:
	var nSize := 0
	var VipInfoList: Array = []

	func readData() -> void:
		VipInfoList = []
		nSize = getByte()
		for i in nSize:
			VipInfoList.append({"userId": getInt(), "expiredHUD": getInt(), "expiredRainBow": getInt(),
				"expiredBulletSun": getInt()})


class AccumulatePayResetResponse extends InPacket:
	var text := ""

	func readData() -> void:
		text = getString()


class CmdAccumulateClaimReward extends OutPacket:
	var index := 0

	func getId() -> int:
		return PacketId.ACCUMULATE_CLAIM

	func writeData() -> void:
		putByte(index)

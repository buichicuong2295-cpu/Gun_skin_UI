## ProphecyManager — ported from src/game/prophecy/ProphecyManager.js (+ network/ProphecyNetworkHandler.js as the
## inner Network). The daily fortune sticks: info / pay gem / roll / change buff (protobuf prophecy.*), the layer,
## the lobby feature icon. The theme resources ship with the build (no ResourceDownloader / LoaderJS groups).
## The shop: its own SHOP_PROPHECY shop data (checkShopResponse), asked with the info and before the layer;
## ShopModule calls onPaySuccess(gross) after a purchase.
## TODO: EventCycleHintRefreshManager (wait for the next cycle: the icon only hides when the event ends).
class_name ProphecyManager
extends RootEventManager

const LOG_TAG := "[ProphecyManager]"
const VIEW_NAME := "ProphecyLayer"

static var _instance: ProphecyManager = null

var _loadedTheme := 0
var _shopData := ShopModuleData.new()  # SHOP_PROPHECY channels / packs


static func getInstance() -> ProphecyManager:
	if _instance == null:
		_instance = ProphecyManager.new()
	return _instance


func _init() -> void:
	_data = ProphecyData.new()
	_network = Network.new()
	_network._manager = self
	_loadedTheme = getData().getTheme()


func getData() -> ProphecyData: return _data as ProphecyData
func getNetwork() -> Network: return _network
func getNetworkHandler() -> Network: return _network
func getView() -> Node: return getPopup()


func clearLogin() -> void:
	getData().clearLogin()
	_loadedTheme = getData().getTheme()


func createIcon() -> Node:
	var icon := ProphecyWidgets.Icon.new()
	_icon = icon
	return icon


## a theme change rebuilds the icon / layer (their layouts belong to the theme)
func onInfoResponse(response: Dictionary) -> void:
	var themeBefore := getData().getTheme()
	getData().updateFromResponse(response)
	var themeChanged := themeBefore != getData().getTheme()
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_PROPHECY)
	var icon = getIcon()
	if not themeChanged and icon:
		icon.refreshReddot()
	_refreshFeatureMenuForCurrentTheme()


func _refreshFeatureMenuForCurrentTheme() -> void:
	if _loadedTheme != getData().getTheme():
		_loadedTheme = getData().getTheme()
		_removeLiveThemeObjects()
	EventManager.getInstance().refreshFeatureMenu()


func _removeLiveThemeObjects() -> void:
	var view = getView()
	if view:
		view.setCloseCallback(Callable())
		view.setHideCallback(Callable())
		view.queue_free()
	_popup = null
	var icon = getIcon()
	if icon:
		icon.queue_free()
	_icon = null


func onPayGemResponse(response: Dictionary) -> void:
	getData().setGemRollCount(int(response.get("gemRollCount", 0)))
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	for paid in response.get("paid", {}):
		getData().addPaid(int(paid))
	var view = getView()
	if view:
		view.onPaySuccess()
	var icon = getIcon()
	if icon:
		icon.refreshReddot()


## number: a random stick of the roll type (1 -> 100)
func onRollResponse(response: Dictionary) -> void:
	var result := int(response.get("result", 0))
	if result < 0:
		PopupManager.showPopupSomethingWentWrong(result)
		return
	var currentAccumulate := int(response.get("currentAccumulate", 0))
	getData().updateCurrentAccumulate(currentAccumulate)
	getData().updatePaid(response.get("paid", {}))
	getData().increaseTodayCnt()
	var itemRewards := RewardItemData.createFromProtoObjectArr(response.get("itemRewards", []))
	_addItemsToInventory(itemRewards)
	var milestoneRewards := RewardItemData.createFromProtoObjectArr(response.get("milestoneRewards", []))
	_addItemsToInventory(milestoneRewards)
	var view = getView()
	if view:
		var resultData := ProphecyData.RollResultData.new()
		resultData.currentAccumulate = currentAccumulate
		resultData.milestoneRewards = milestoneRewards
		resultData.itemRewards = itemRewards
		resultData.rollType = int(response.get("rollType", 0))
		resultData.number = randi_range(0, 33) * 3 + resultData.rollType  # 1 -> 102
		if resultData.number > 100:
			resultData.number -= 99
		view.onRollResult(resultData)
	var icon = getIcon()
	if icon:
		icon.refreshIcon()


## game.userData.addItemsToInventory (gold / gem / shell come back with the profile update)
static func _addItemsToInventory(rewards: Array) -> void:
	var IID := ItemConstants.ITEM_ID
	for r in rewards:
		if not [IID.GOLD, IID.GEM, IID.MEDAL].has(r.getID()):
			ItemsManager.getInstance().addItemInventoryAmount(r.getID(), r.getAmount())


func onChangeBuffResponse(response: Dictionary) -> void:
	var curBuffId := int(response.get("curBuffId", 0))
	getData().setCurrentBuffSelected(curBuffId)
	var view = getView()
	if view:
		view.onChangeBuff(curBuffId)


## the roll response carries the milestone rewards; kept for the layer API (ResponseProphecyMilestoneClaim)
func onMilestoneClaimResponse(response: Dictionary) -> void:
	var milestoneRewards := RewardItemData.createFromProtoObjectArr(response.get("milestoneRewards", []))
	_addItemsToInventory(milestoneRewards)
	var view = getView()
	if view:
		view.onMilestoneClaimResponse(milestoneRewards, int(response.get("currentAccumulate", 0)))


func requestPayGem() -> void:
	_network.sendProtobuf(ProtoCmd.PROPHECY_PAY_GEM)


func requestInfo() -> void:
	_network.sendInfoRequest()


func requestRoll(rollId: int) -> void:
	_network.sendProtobuf(ProtoCmd.PROPHECY_ROLL, Proto.encode("prophecy.RequestProphecyRoll", {"rollId": rollId}))


func requestChangeCurrency(currencyId: int) -> void:
	_network.sendProtobuf(ProtoCmd.PROPHECY_CHANGE_CURRENCY,
		Proto.encode("prophecy.RequestChangeCurrency", {"currencyId": currencyId}))


func requestChangeBuff(buffId: int) -> void:
	_network.sendProtobuf(ProtoCmd.PROPHECY_CHANGE_BUFF, Proto.encode("prophecy.RequestChangeBuff", {"buffId": buffId}))


func hasReddot() -> bool:
	return _data.hasReddot()


func hasRemainRollTimeToday() -> bool:
	return _data.hasRemainRollTimeToday()


## ShopModule: the SHOP_PROPHECY shop info is mine
func checkShopResponse(cmd) -> bool:
	if cmd.paymentType == ShopConstant.SHOP_TYPE.SHOP_PROPHECY:
		_shopData.parseResponse(cmd)
		return true
	return false


func getShopData() -> ShopModuleData:
	return _shopData


## the layer after the SHOP_PROPHECY shop info (the pay channels / packs)
func showView(closeCallback: Callable = Callable(), parent: Node = null) -> void:
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_PROPHECY, func(): _showLayer(closeCallback, parent))


## one layer on the running scene (shown again with the fresh data when it is kept)
func _showLayer(closeCallback: Callable = Callable(), parent: Node = null) -> void:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		if closeCallback.is_valid():
			closeCallback.call()
		return
	var view = getView()
	if view == null:
		view = ProphecyLayer.create()
		view.name = VIEW_NAME
		_popup = view
		view.setManager(self)
		parent.add_child(view)
		view.setData(_data)
		view.setCloseCallback(closeCallback)
	else:
		view.resetUI()
		view.setData(_data)
	view.show_popup()
	ProphecyManager.clientLog("ProphecyShow")


## paymentGross: the amount paid (the shop's pay success)
func onPaySuccess(paymentGross: float) -> void:
	getData().addPaidAmount(paymentGross)
	var view = getView()
	if view:
		view.onPaySuccess()
	var icon = getIcon()
	if icon:
		icon.refreshIcon()


## SystemModule.sendClientLogRequest (not ported yet)
static func clientLog(action: String) -> void:
	var sm = SystemModule.getInstance()
	if sm.has_method("sendClientLogRequest"):
		sm.call("sendClientLogRequest", action)


# ──────────────────────── ProphecyNetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[ProphecyNetworkHandler]"
	var _manager: ProphecyManager = null

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return Proto.decode("prophecy." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.PROPHECY_INFO:
				_manager.onInfoResponse(_decode("ResponseProphecyInfo", data))
			ProtoCmd.PROPHECY_PAY_GEM:
				_manager.onPayGemResponse(_decode("ResponseProphecyPayGem", data))
			ProtoCmd.PROPHECY_ROLL:
				_manager.onRollResponse(_decode("ResponseProphecyRoll", data))
			ProtoCmd.PROPHECY_CHANGE_BUFF:
				_manager.onChangeBuffResponse(_decode("ResponseChangeBuff", data))
			_:
				return false
		return true

	## an empty PROPHECY_INFO: the server answers with ResponseProphecyInfo
	func sendInfoRequest() -> void:
		sendProtobuf(ProtoCmd.PROPHECY_INFO)

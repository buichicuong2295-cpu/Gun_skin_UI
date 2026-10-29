## MedalShopModule — ported from src/game/medal-shop/MedalShopModule.js (+ data/MedalShopProtocol.js as inner classes;
## field order = wire format). Shop info (MEDAL_SHOP_INFO_NEW) and buying (MEDAL_SHOP_BUY_ITEM); the shop UI is
## MedalShopUI (showMedalShop). Room hooks: RoomScene.onQuickBuyItemSuccessful / onQuickBuyItemFailed (when present).
## The info response clears the SHOP unlock-feature red dot (the lobby refreshes on EVENT_INFO_UPDATED).
## TODO(GĐ3): online reward (DailyModule) and shield support after buying a shield.
class_name MedalShopModule
extends RootNetworkHandler

## CUSTOM_EVENT.MEDAL_SHOP_UPDATE_ITEM_UI / MEDAL_SHOP_HIDE_POPUP_BUY
const EVENT_UPDATE_ITEM_UI := "MEDAL_SHOP_UPDATE_ITEM_UI"
const EVENT_HIDE_POPUP_BUY := "MEDAL_SHOP_HIDE_POPUP_BUY"
const EVENT_INFO_UPDATED := "MEDAL_SHOP_INFO_UPDATED"

static var _instance: MedalShopModule = null


static func getInstance() -> MedalShopModule:
	if _instance == null:
		_instance = MedalShopModule.new()
	return _instance


func onDisconnect() -> void:
	MedalShopData.getInstance().clear()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.MEDAL_SHOP_INFO_NEW:
			onMedalShopInfoResponse(MedalShopInfoResponse.new(data))
			return true
		PacketId.MEDAL_SHOP_BUY_ITEM:
			onBuyMedalShopItemResponse(BuyMedalShopItemResponse.new(data))
			return true
	return false


func sendMedalShopInfoRequest(from: int = MedalShopData.FROM_LOGIN) -> void:
	var request := MedalShopInfoRequest.new()
	request.from = from
	sendPacket(request)


func onMedalShopInfoResponse(response: MedalShopInfoResponse) -> void:
	var data := MedalShopData.getInstance()
	data.setListItems(response.listItems)
	data.setListHotDeal(response.listHotDeal)
	data.sortItemsByPrice()
	var map := {}
	for item in response.listItems:
		map[item.getId()] = item.getItemId()
	data.setShopIdItemIdMap(map)
	var ui := MedalShopUI.getCurrent()
	if ui:
		ui.firstLoadItems(response.listItems)
	# set data unlock feature
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.SHOP, false)
	EventBus.dispatchCustomEvent(EVENT_INFO_UPDATED)


func sendBuyMedalShopItemRequest(id: int, amount: int = 1) -> void:
	if amount <= 0:
		return
	var request := BuyMedalShopItemRequest.new()
	request.id = id
	request.amount = amount
	sendPacket(request)


func onBuyMedalShopItemResponse(response: BuyMedalShopItemResponse) -> void:
	var data := MedalShopData.getInstance()
	var ui := MedalShopUI.getCurrent()
	var room := _getRoomScene()
	if response.returnCode == MedalShopData.BUY_SUCCESS:
		var itemId := data.shopId2ItemId(response.itemId)
		var config := ItemsManager.getInstance().getItemConfig(itemId)
		if config:
			data.onBuyItemSuccess(itemId, response.amount)
			data.setLastestBoughtItemGroup(config.getGroup())
			InventoryManager.getInstance().addNewItem(itemId)
			EventBus.dispatchCustomEvent(EVENT_UPDATE_ITEM_UI)
		var info := LobbyModule.getInstance().getMyUserInfo()
		info["medal"] = response.userMedal
		if ui:
			ui.setGold(response.userGold)
			ui.setMedal(response.userMedal)
			ui.setDiamond(response.userDiamond)
			ui.onBuyItemSuccess(response.itemId, response.amount)
		addItemBuySuccess(response.itemId, response.amount)
		LobbyModule.getInstance().sendUpdateProfileUserInfo()
		# LobbyModule.equip(itemId): the bought item goes into my set (sent when the inventory closes)
		InventoryNetworkHandler.getInstance().equipFromFittingRoom(itemId)
		if response.itemId == MedalShopData.SHOP_ID_ONLINE_REWARD:
			var item := data.getItem(response.itemId)
			if item:
				item.setAvailableTime(response.availableTime)
				if ui:
					ui.reloadItem(item)
		var quick := MedalShopQuickBuyPopup.getCurrent()
		if quick:  # RoomScene.onQuickBuyItemSuccessful
			quick.setMedal(response.userMedal)
			quick.onBuyItemSuccess(response.itemId, response.amount)
		if room and room.has_method(&"onQuickBuyItemSuccessful"):
			room.onQuickBuyItemSuccessful(response.itemId, response.amount, response.userMedal)
	else:
		if ui:
			ui.onBuyItemFailed(response.returnCode, response.itemId)
		var quick := MedalShopQuickBuyPopup.getCurrent()
		if quick:  # RoomScene.onQuickBuyItemFailed
			quick.onBuyItemFailed(response.returnCode, response.itemId)
		if room and room.has_method(&"onQuickBuyItemFailed"):
			room.onQuickBuyItemFailed(response.returnCode, response.itemId)
	EventBus.dispatchCustomEvent(EVENT_HIDE_POPUP_BUY)


## the bought amount goes to the inventory (time items: lifeTime days per unit)
func addItemBuySuccess(id: int, amount: int) -> void:
	var item := MedalShopData.getInstance().getItem(id)
	if item == null:
		return
	var exp := item.getLifeTime() * amount * 24 * 3600
	var itemId := MedalShopData.getInstance().shopId2ItemId(id)
	ItemsManager.getInstance().addItemInventoryAmount(itemId, amount, exp if exp > 0 else -1)


## showMedalShop(zOrder, itemId, tab): one shop on the running scene
func showMedalShop(itemId: int = -1, tab: int = -1) -> MedalShopUI:
	if tab < 0:
		tab = MedalShopData.findTabByItemId(itemId) if itemId >= 0 else MedalShopData.getInstance().getPromotionTab()
	var scene := PopupManager.getParentForPopup()
	if scene == null:
		return null
	var shop := scene.get_node_or_null("medal_shop") as MedalShopUI
	if shop == null:
		shop = MedalShopUI.new()
		shop.name = "medal_shop"
		shop.z_index = PopupManager.POPUP_ZORDER
		scene.add_child(shop)
	var info := LobbyModule.getInstance().getMyUserInfo()
	shop.show_layer()
	shop.setDiamond(info.get("ticket", 0))
	shop.setLevel(info.get("level", 0))
	shop.setMedal(info.get("medal", 0))
	shop.setGold(info.get("gold", 0))
	shop.firstLoadItems(MedalShopData.getInstance().getListItems())
	shop.activeTab(tab)
	if itemId >= 0:
		shop.scrollToItem(itemId)
	return shop


func getMedalShopUI() -> MedalShopUI:
	return MedalShopUI.getCurrent()


static func _getRoomScene() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	var cur := tree.current_scene if tree else null
	return cur if cur and cur.has_method(&"onQuickBuyItemSuccessful") else null


# ──────────────────────── Packets (MedalShopProtocol.js) ────────────────────────

class MedalShopInfoRequest extends OutPacket:
	var from := 0

	func getId() -> int:
		return PacketId.MEDAL_SHOP_INFO_NEW

	func writeData() -> void:
		putByte(from)


class MedalShopInfoResponse extends InPacket:
	var listItems: Array = []
	var listHotDeal: Dictionary = {}

	func readData() -> void:
		var now := ceilf(TimeUtil.now())
		listItems = []
		listHotDeal = {}
		var size := getShort()
		for i in size:
			var item := MedalShopData.Item.new()
			item.setId(getInt())
			var itemId := getInt()
			item.setItemId(itemId)
			item.setPrice(getInt())
			item.setPriceUnit(getInt())
			item.setLevelRequired(getInt())
			item.setAmount(getInt())
			var dt := getInt()
			item.setAvailableTime(dt + now if dt > 0 else 0.0)  # cooldown + now
			item.setPromotionTime(getInt() - SystemModule.getInstance().getTimeServer() / 1000.0)
			if InventoryUtils.checkItemUseTime(itemId):
				item.setLifeTime(item.getAmount() / 2.0)
				item.setAmount(1)
			listItems.append(item)
		var nHotDeal := getByte()
		for i in nHotDeal:
			var d := MedalShopData.HotDeal.new()
			var id := getInt()
			d.setItemID(id)
			d.setLimitAmount(getInt())
			d.setAvailableAmount(getInt())
			d.setDiscountPercent(getByte())
			d.setEndTime(getInt())
			d.setDiscountPrice(getInt())
			listHotDeal[id] = d


class BuyMedalShopItemRequest extends OutPacket:
	var id := 0
	var amount := 1

	func getId() -> int:
		return PacketId.MEDAL_SHOP_BUY_ITEM

	func writeData() -> void:
		putInt(id)
		putInt(amount)


class BuyMedalShopItemResponse extends InPacket:
	var returnCode := 0
	var userMedal := 0.0
	var itemId := 0
	var availableTime := 0.0
	var userDiamond := 0.0
	var userGold := 0.0
	var amount := 0

	func readData() -> void:
		returnCode = getByte()
		userMedal = getDouble()
		itemId = getInt()
		var now := ceilf(TimeUtil.now())
		if itemId == MedalShopData.SHOP_ID_ONLINE_REWARD:
			var dt := getInt() - SystemModule.getInstance().getTimeServer() / 1000.0
			availableTime = dt + now if dt > 0 else 0.0
		userDiamond = getDouble()
		userGold = getDouble()
		amount = getInt()

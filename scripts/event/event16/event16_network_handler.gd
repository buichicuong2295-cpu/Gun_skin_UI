## Event16NetworkHandler — src/game/event/event16/network/Event16NetworkHandler.js (protobuf event16.*): info (asked by
## the active event list) -> enter (my fruits); fruit drops in the room; exchanges; the fruit basket gacha; drop rates.
class_name Event16NetworkHandler
extends RootNetworkHandler

const EVENT16_FRUIT_DROP := "EVENT16_FRUIT_DROP"  # CUSTOM_EVENT (data: RewardItemData)
const EVENT16_CHANGE_FRUIT := "EVENT16_CHANGE_FRUIT"

static var _inst: Event16NetworkHandler = null


static func getInstance() -> Event16NetworkHandler:
	if _inst == null:
		_inst = Event16NetworkHandler.new()
	return _inst


func onDisconnect() -> void:
	Event16Data.getInstance().clearLogin()


static func _decode(msg: String, data: PackedByteArray) -> Dictionary:
	return Proto.decode("event16." + msg, InPacket.new(data).getFlatBuffer())


static func _fruits(list) -> Dictionary:
	var d := {}
	for f in (list if list is Array else []):
		d[int(f.get("fruitId", 0))] = int(f.get("amount", 0))
	return d


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		ProtoCmd.EVENT_16_INFO:
			onEvent16Info(_decode("ResponseInfo", data))
			return true
		ProtoCmd.EVENT_16_ENTER:
			onEvent16Enter(_decode("ResponseEnter", data))
			return true
		ProtoCmd.EVENT_16_FRUIT_DROP:
			onEvent16FruitDrop(_decode("ResponseFruitDrop", data))
			return true
		ProtoCmd.EVENT_16_EXCHANGE:
			onEvent16Exchange(_decode("ResponseExchange", data))
			return true
		ProtoCmd.EVENT_16_FRUIT_BASKET_GACHA:
			onEvent16Gacha(_decode("ResponseFruitBasketGacha", data))
			return true
		ProtoCmd.EVENT_16_DROP_RATE:
			onEvent16DropRate(_decode("ResponseDropRate", data))
			return true
	return false


func sendInfoRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_16_INFO)


func sendEnterRequest() -> void:
	sendProtobuf(ProtoCmd.EVENT_16_ENTER)


## the exchange of a milestone, multiple times
func sendExchangeRequest(milestoneId: int, multiple: int) -> void:
	if multiple <= 0:
		return
	sendProtobuf(ProtoCmd.EVENT_16_EXCHANGE, Proto.encode("event16.RequestExchange", {"exchangeId": milestoneId, "amount": multiple}))


func onEvent16Info(r: Dictionary) -> void:
	var data := Event16Data.getInstance()
	data.setEnabled(true)
	data.setEXP(float(r.get("endTime", 0)))
	var milestones := []
	for ex in r.get("exchanges", []):
		var m := Event16Data.Milestone.new(int(ex.get("id", 0)))
		var req := {}
		for q in ex.get("requires", []):
			req[int(q.get("fruitId", 0))] = int(q.get("amount", 0))
		m.setRequiredFruits(req)
		m.setRewards(RewardItemData.createFromProtoObjectArr(ex.get("rewards", [])))
		milestones.append(m)
	data.setMilestones(milestones)
	var gunMap := {}
	for d in r.get("ingameDrops", []):
		gunMap[int(d.get("gunValue", 0))] = (d.get("fruitIds", []) as Array).map(func(x): return int(x))
	data.setFruitGunMap(gunMap)
	data.setBasketProgress(r.get("basketToday", 0), r.get("basketLimit", 0))
	data.setUnitPrice(float(r.get("tokenPrice", 0)))
	data.setUnitToken(float(r.get("tokenUnit", 0)))
	data.setRemainToReceiveBestToken(int(r.get("rarePityRemain", 0)))
	data.setFestivalMermaidPrize(r.get("festivalMermaidPrize", 0))
	Event16Manager.getInstance().onInfoUpdated()
	sendEnterRequest()
	EventBus.dispatchCustomEvent(CustomEvent.EVENT16_BASKET_CHANGED)


func onEvent16Enter(r: Dictionary) -> void:
	Event16Data.getInstance().setCurrentFruit(_fruits(r.get("fruits", [])))
	EventBus.dispatchCustomEvent(EVENT16_CHANGE_FRUIT)


## the drop rates per gun: the super mode guns (over 10000) with the same rates are merged into a range
func onEvent16DropRate(r: Dictionary) -> void:
	var info := []
	for d in r.get("dropRates", []):
		var rates := []
		for x in d.get("rates", []):
			rates.append({"tokenId": int(x.get("fruitId", 0)), "rate": int(x.get("rate", 0)), "multiple": int(x.get("amount", 0))})
		info.append(Event16Data.GunRateInfo.new(float(d.get("gunValue", 0)), rates))
	info.sort_custom(func(a, b): return a.gunPower > b.gunPower)
	_combineDropRates(info)
	Event16Data.getInstance().setTokenRate(info)


func _combineDropRates(info: Array) -> void:
	var i := 0
	while i < info.size() - 1:
		var a: Event16Data.GunRateInfo = info[i]
		var b: Event16Data.GunRateInfo = info[i + 1]
		if a.gunPower > 10000 and b.gunPower > 10000 and Event16Data.GunRateInfo.compareRate(a.tokenRates, b.tokenRates):
			a.addGunPower(b.gunPower)
			info.remove_at(i + 1)
			i = 0
			continue
		i += 1


## a fruit dropped for me in the room: kept for the boss board, flies to the event icon (EVENT16_FRUIT_DROP)
func onEvent16FruitDrop(r: Dictionary) -> void:
	var fruitId := int(r.get("fruitId", 0))
	var amount := int(r.get("amount", 0))
	var data := Event16Data.getInstance()
	data.addFruit(fruitId, amount)
	var dropInfo := RewardItemData.createWithData(fruitId, amount)
	data.setDropFruitInfo(dropInfo)
	EventBus.dispatchCustomEvent(EVENT16_FRUIT_DROP, dropInfo)
	if r.get("fromBasket", false):
		data.setBasketProgress(r.get("basketToday", 0), r.get("basketLimit", 0))
		EventBus.dispatchCustomEvent(CustomEvent.EVENT16_BASKET_CHANGED)


func onEvent16Exchange(r: Dictionary) -> void:
	var code := int(r.get("resultCode", 0))
	var C := Event16Constants.EXCHANGE
	if code == C.SUCCESS:
		Event16Data.getInstance().setCurrentFruit(_fruits(r.get("fruits", [])))
		EventBus.dispatchCustomEvent(EVENT16_CHANGE_FRUIT)
		var rewards := RewardItemData.createFromProtoObjectArr(r.get("rewards", []))
		RewardManager.showClaimItemLayer(rewards)
		onEarnItemFreemode(rewards)
	elif code == C.NOT_ENOUGH_FRUIT:
		showPopupOutOfFreemodeEventToken(Event16Manager.getInstance().getConfig().getEventTokenKey())
	else:
		PopupManager.showPopupSomethingWentWrong(code)


func onEvent16Gacha(r: Dictionary) -> void:
	var data := Event16Data.getInstance()
	var fruits := _fruits(r.get("fruits", []))
	data.addFruits(fruits)
	data.setRemainToReceiveBestToken(int(r.get("rarePityRemain", 0)))
	EventBus.dispatchCustomEvent(EVENT16_CHANGE_FRUIT)
	var rewards := []
	for fid in fruits:
		rewards.append(RewardItemData.createWithData(int(fid), fruits[fid]))
	RewardManager.showClaimItemLayer(rewards)


## freemode items won by an exchange go straight onto the room's item bar
func onEarnItemFreemode(rewards: Array) -> void:
	var room := RoomScene.instance
	if room == null or room.guiSkillItemList == null:
		return
	for r in rewards:
		if r and ItemsManager.getInstance().checkItemCategory(r.getID(), ItemConstants.CATEGORY.FREEMODE):
			room.guiSkillItemList.addItemQuantity(r.getID(), int(r.getAmount()))


## PopupManager.showPopupOutOfFreemodeEventToken: "not enough <token>" — buy more (the gold shop, not ported yet) or go
## shoot fish
static func showPopupOutOfFreemodeEventToken(tokenNameKey: String) -> void:
	var msg := Localization.text("txt_notify_not_enough_token").replace("@token@", Localization.text(tokenNameKey))
	var popup := PopupManager.showPopupConfirm("PopupOutOfFreemodeEventToken", msg, "emo_2.png",
		func(): PopupManager.showPopupUnavailable(),  # ShopModule.openShop(SHOP_GOLD)
		func(): RoomModule.getInstance().checkGoToFreemode() if RoomModule.getInstance().has_method(&"checkGoToFreemode") else null)
	if popup:
		popup.setBtnCloseVisible(true)
		if popup.has_method(&"setStringYes"):
			popup.setStringYes(Localization.text("TXT_BUY_MORE"))
		if popup.has_method(&"setStringNo"):
			popup.setStringNo(Localization.text("TXT_SHOOT_FISH"))

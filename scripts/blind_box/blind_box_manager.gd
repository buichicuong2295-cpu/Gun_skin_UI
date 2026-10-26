## BlindBoxManager — the blind box parts of src/game/item/ItemsManager.js + item/network/ItemsNetworkHandler.js
## (BLIND_BOX_* / BLINK_BOX_EXCHANGE*) + src/game/blind-box/data/BlindBoxData.js (as Data / Box)
## Blind boxes (gun / wings): a box received opens at once (BLIND_BOX_OPEN -> the gacha popup); enough gun pieces
## exchange for a box (BLINK_BOX_EXCHANGE -> the combine popup); quick open of several boxes -> one reward popup.
## The flows run one at a time (RewardOpeningQueueManager). Box contents (BLIND_BOX_INFO) feed the open / info popups.
## Items: ItemsManager.addItemInventory / addItemInventoryAmount should ask interceptAddItem(id, amountAfter) first.
class_name BlindBoxManager
extends RefCounted

static var _instance: BlindBoxManager = null

var _data := Data.new()
var _exchangeItems := {}  # fragment id -> {fragmentId, quantity, boxId}; server config, kept across logins (JS)
var _pendingOpen := false
var _network: Network = null


static func getInstance() -> BlindBoxManager:
	if _instance == null:
		_instance = BlindBoxManager.new()
	return _instance


func _init() -> void:
	_network = Network.new()


## the exchange list is not cleared: the same for every account, only BLINK_BOX_EXCHANGE_INFO replaces it (the JS
## ItemsManager keeps it). Cleared here, a login whose list did not come (Session.respondLogin stops at an exception
## before it, the disconnect of a resume) left the pieces' info "{number}" and no progress / box icon (PIS-2594)
func clearOnLogin() -> void:
	_data.reset()
	_pendingOpen = false


func getNetwork() -> Network: return _network
func getBlindBoxData() -> Data: return _data
func setPendingOpenBlindBox(v: bool) -> void: _pendingOpen = v
func isPendingOpenBlindBox() -> bool: return _pendingOpen


func clearBlindBoxExchange() -> void:
	_exchangeItems = {}


func addBlindBoxExchangeItems(e: Dictionary) -> void:
	_exchangeItems[int(e.get("fragmentId", 0))] = {"fragmentId": int(e.get("fragmentId", 0)),
		"quantity": int(e.get("quantity", 0)), "boxId": int(e.get("boxId", 0))}


func getBlindBoxExchangeItem(fragmentId: int):
	return _exchangeItems.get(fragmentId)


## ItemsManager.addItemInventory(Amount): true = the item is consumed here (exchange sent / box opening), not stored.
## amountAfter: pieces: the total once added; boxes: the boxes received
func interceptAddItem(id: int, amountAfter: float) -> bool:
	if _pendingOpen:
		return false
	var im := ItemsManager.getInstance()
	if im.checkItemCategory(id, ItemConstants.CATEGORY.BB_GUN_PIECE):
		var ex = getBlindBoxExchangeItem(id)
		if ex and amountAfter >= ex["quantity"]:
			_network.sendBlindBoxExchange(id)
			return true
	if im.checkItemGroup(id, ItemConstants.GROUP.BLIND_BOX) and (im.checkItemCategory(id, ItemConstants.CATEGORY.BB_GUN)
			or im.checkItemCategory(id, ItemConstants.CATEGORY.BB_WINGS)):
		_network.sendOpenBlindBox(id, maxi(int(amountAfter), 1))
		return true
	return false


## ItemConfigData.hasAttribute
static func hasAttribute(config: ItemConfigData, type: int) -> bool:
	return config != null and config.getAttributes().any(func(a): return int(a.get("type", -1)) == type)


## ItemsManager.checkAndQuickOpenBlindBox: the BB_NORMAL boxes in the inventory hold unknown gifts; the server opens
## them all at once (BLIND_BOX_QUICK_OPEN -> BlindBoxRewardPopup)
func checkAndQuickOpenBlindBox() -> void:
	if _pendingOpen:
		return
	var im := ItemsManager.getInstance()
	var boxes := []
	for id in im._inventoryItems:
		var config := im.getItemConfig(id)
		if config and config.getGroup() == ItemConstants.GROUP.BLIND_BOX and config.getCategory() == ItemConstants.CATEGORY.BB_NORMAL:
			boxes.append({"boxId": id, "boxAmount": int(im._inventoryItems[id].getAmount())})
	if not boxes.is_empty():
		_sendQuickOpenWhenLobbyLoaded(boxes)


## ItemsNetworkHandler.sendQuickOpenBlindBox: before login and the lobby's first load (LobbyModule.addLazyFunc) the
## request waits, so the reward popup does not open on the login / loading screen. Only the first load: later the
## popup opens on the screen it comes in (a free-mode room: an Event16 exchange giving a box)
func _sendQuickOpenWhenLobbyLoaded(boxes: Array) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or isReadyForQuickOpen():
		_network.sendQuickOpenBlindBox(boxes)
		return
	tree.create_timer(0.5).timeout.connect(_sendQuickOpenWhenLobbyLoaded.bind(boxes))


## NetworkConnector.getIsLoggedIn and LobbyModule.isFinishedFirstLoadRes, with a game screen up: change_scene is
## deferred and the loading screen (LoaderScene) is not a ScreenMgr screen, so current_scene must be ScreenMgr's
## screen (else the popup goes on the scene being freed)
static func isReadyForQuickOpen() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if not Net.getIsLoggedIn() or not TutorialManager.getInstance().isFinishedFirstLoadRes() or tree == null:
		return false
	var screen := ScreenMgr.getCurrScreen()
	return screen != null and tree.current_scene == screen and not (screen is LoginScene)


func refreshBlindBoxInfoIfRewardQueueEmpty() -> void:
	if RewardOpeningQueueManager.getInstance().hasPendingTypePrefix(RewardOpeningQueueManager.TYPE_PREFIX_BLIND_BOX):
		return
	_network.sendGetBlindBoxInfo()


func cleanupBlindBoxOpeningFlow() -> void:
	setPendingOpenBlindBox(false)
	LobbyModule.getInstance().sendUpdateInventory()
	refreshBlindBoxInfoIfRewardQueueEmpty()


func finishBlindBoxOpeningFlow(done := Callable(), boxId: int = -1) -> void:
	cleanupBlindBoxOpeningFlow()
	if boxId >= 0:
		EventBus.dispatchCustomEvent(CustomEvent.BLIND_BOX_OPENED, {"boxId": boxId})
	if done.is_valid():
		done.call()


## the box contents (BlindBoxInfoPopup), JS ItemsManager.showBlindPopupInfoPopup: zOrder 1000 (SUB_POPUP), above the
## inventory (z 100, its tabs / tip +1..+10) and the popups it is opened from
func showBlindBoxInfoPopup(boxId: int, parent: Node = null, zOrder: int = RewardManager.SUB_POPUP_ZORDER) -> Node:
	parent = parent if parent else PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("BlindPopupInfoPopup"):
		return null
	var popup := BlindBoxInfoPopup.new()
	PopupManager.showLayer(popup, "BlindPopupInfoPopup", parent)
	popup.z_index = zOrder
	PopupManager.keepInputAbove(popup)
	popup.setBoxId(boxId)
	return popup


func _popupBusy(parent: Node) -> bool:
	return parent.get_node_or_null("BlindBoxOpenPopup") != null or parent.get_node_or_null("BlindBoxCombinePopup") != null \
		or parent.get_node_or_null("BlindBoxRewardPopup") != null


## gun pieces exchanged: the combine animation (queued)
func showBlindBoxCombinePopup(boxId: int) -> void:
	var cancel := {"cancelled": false}
	RewardOpeningQueueManager.getInstance().enqueue({"type": RewardOpeningQueueManager.TYPE_BLIND_BOX_COMBINE,
		"key": "blind_box_combine:%d" % boxId,
		"run": func(done: Callable): _showCombineNow(boxId, done, cancel),
		"cancel": func():
			cancel["cancelled"] = true
			finishBlindBoxOpeningFlow()})


func _showCombineNow(boxId: int, done: Callable, cancel: Dictionary) -> void:
	if cancel["cancelled"]:
		return
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		finishBlindBoxOpeningFlow(done)
		return
	if _popupBusy(parent):
		parent.get_tree().create_timer(0.3).timeout.connect(func(): _showCombineNow(boxId, done, cancel))
		return
	var popup := BlindBoxCombinePopup.new()
	popup.setOnCloseDoneCallback(done)
	PopupManager.showLayer(popup, "BlindBoxCombinePopup", parent)
	PopupManager.keepInputAbove(popup)


## a box opened: the gacha popup (queued)
func showOpenBlindBoxPopup(boxId: int, rewards: Array) -> void:
	var cancel := {"cancelled": false}
	RewardOpeningQueueManager.getInstance().enqueue({"type": RewardOpeningQueueManager.TYPE_BLIND_BOX_OPEN,
		"key": "blind_box_open:%d" % boxId,
		"run": func(done: Callable): _showOpenNow(boxId, rewards, done, cancel),
		"cancel": func():
			cancel["cancelled"] = true
			finishBlindBoxOpeningFlow(Callable(), boxId)})


func _showOpenNow(boxId: int, rewards: Array, done: Callable, cancel: Dictionary) -> void:
	if cancel["cancelled"]:
		return
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		finishBlindBoxOpeningFlow(done, boxId)
		return
	if _popupBusy(parent):
		parent.get_tree().create_timer(0.3).timeout.connect(func(): _showOpenNow(boxId, rewards, done, cancel))
		return
	var popup := BlindBoxOpenPopup.new()
	popup.setOnCloseDoneCallback(done)
	PopupManager.showLayer(popup, "BlindBoxOpenPopup", parent)
	# parent.addChild(popup, 1000): above the sub popup layer's claim layer (z 1000, an Event16 exchange giving the
	# box shows both); at z 100 the claim layer hid it while the popup still took the presses
	popup.z_index = RewardManager.SUB_POPUP_ZORDER
	PopupManager.keepInputAbove(popup)
	popup.setInfo(boxId, rewards)
	popup.play()


## BlindBoxData
class Data extends RefCounted:
	var _boxes: Array = []  # Box
	var _isInsured := false

	func reset() -> void:
		_boxes = []
		_isInsured = false

	func setBoxesInfo(v: Array) -> void: _boxes = v
	func getBoxesInfo() -> Array: return _boxes
	func setIsInsured(v: bool) -> void: _isInsured = v
	func getIsInsured(_boxId: int = 0) -> bool: return _isInsured
	func hasAnyInsuredBox() -> bool: return _isInsured

	func getBoxInfo(boxId: int) -> Box:
		for b in _boxes:
			if b and b.getBoxId() == boxId:
				return b
		return null


## ItemBlindBoxBoxData: a box and what it can give
class Box extends RefCounted:
	var _boxId := 0
	var _rewards: Array = []  # ItemGiftData

	func setBoxId(v: int) -> void: _boxId = v
	func getBoxId() -> int: return _boxId
	func setRewards(v: Array) -> void: _rewards = v
	func getRewards() -> Array: return _rewards


## the blind box packets of ItemsNetworkHandler (protobuf blind_box.*)
class Network extends RootNetworkHandler:
	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return Proto.decode("blind_box." + type, InPacket.new(data).getFlatBuffer())

	func onDisconnect() -> void:
		BlindBoxManager.getInstance().clearOnLogin()

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.BLIND_BOX_INFO:
				onBlindBoxInfoResponse(_decode("ResponseBlindBoxInfo", data))
			ProtoCmd.BLIND_BOX_OPEN:
				onOpenBlindBoxResponse(_decode("ResponseOpenBlindBox", data))
			ProtoCmd.BLIND_BOX_QUICK_OPEN:
				onQuickOpenBlindBoxResponse(_decode("ResponseQuickOpenBlindBox", data))
			ProtoCmd.BLINK_BOX_EXCHANGE:
				var boxId := int(_decode("ResponseBlindBoxExchange", data).get("boxIdReceived", 0))
				BlindBoxManager.getInstance().showBlindBoxCombinePopup(boxId)
			ProtoCmd.BLINK_BOX_EXCHANGE_INFO:
				var m := BlindBoxManager.getInstance()
				m.clearBlindBoxExchange()
				for e in _decode("ResponseBlindBoxExchangeInfo", data).get("blindBoxExchanges", []):
					m.addBlindBoxExchangeItems(e)
				# not in the JS: an inventory open across a reconnect shows the piece's number / progress again
				EventBus.dispatchCustomEvent(CustomEvent.BLIND_BOX_EXCHANGE_INFO_UPDATE)
			_:
				return false
		return true

	func sendGetBlindBoxInfo() -> void:
		sendProtobuf(ProtoCmd.BLIND_BOX_INFO)

	func sendBlindBoxExchange(fragmentId: int) -> void:
		BlindBoxManager.getInstance().setPendingOpenBlindBox(true)
		sendProtobuf(ProtoCmd.BLINK_BOX_EXCHANGE, Proto.encode("blind_box.RequestBlindBoxExchange", {"fragmentId": fragmentId}))
		EventBus.dispatchCustomEvent(CustomEvent.BLIND_BOX_OPENING, false)

	func sendOpenBlindBox(boxId: int, boxAmount: int) -> void:
		BlindBoxManager.getInstance().setPendingOpenBlindBox(true)
		sendProtobuf(ProtoCmd.BLIND_BOX_OPEN, Proto.encode("blind_box.RequestOpenBlindBox", {"boxId": boxId, "boxAmount": boxAmount}))
		EventBus.dispatchCustomEvent(CustomEvent.BLIND_BOX_OPENING, {"boxId": boxId})

	## boxes: [{boxId, boxAmount}]
	func sendQuickOpenBlindBox(boxes: Array) -> void:
		sendProtobuf(ProtoCmd.BLIND_BOX_QUICK_OPEN, Proto.encode("blind_box.RequestQuickOpenBlindBox", {"boxes": boxes}))

	func onBlindBoxInfoResponse(r: Dictionary) -> void:
		var data := BlindBoxManager.getInstance().getBlindBoxData()
		var boxes := []
		var insured := false
		for b in r.get("boxesInfo", []):
			var box := Box.new()
			box.setBoxId(int(b.get("boxId", 0)))
			box.setRewards(ItemGiftData.createFromDataGifts(b.get("rewards", [])))
			boxes.append(box)
			insured = insured or bool(b.get("isInsured", false))
		data.setBoxesInfo(boxes)
		data.setIsInsured(insured)
		EventBus.dispatchCustomEvent(CustomEvent.BLIND_BOX_INFO_UPDATE)

	func onOpenBlindBoxResponse(r: Dictionary) -> void:
		var boxId := int(r.get("boxId", 0))
		var rewards := ItemGiftData.createFromDataGifts(r.get("rewards", []))
		# an Endless Boss ascension milestone box (opened at the play result): its rewards are kept, the boss Home
		# plays them later. Only while in the boss screen (left: the normal popup, not to swallow a box of the same id)
		var eb := EndlessBossManager.getInstance()
		if eb.getLayer() and eb.getData().resolveAscensionBlindBox(boxId, rewards):
			BlindBoxManager.getInstance().setPendingOpenBlindBox(false)
			return
		BlindBoxManager.getInstance().showOpenBlindBoxPopup(boxId, rewards)

	func onQuickOpenBlindBoxResponse(r: Dictionary) -> void:
		var rewards := RewardItemData.createFromProtoObjectArr(r.get("rewards", []))
		var boxes: Array = r.get("boxes", [])
		RewardOpeningQueueManager.getInstance().enqueue({"type": RewardOpeningQueueManager.TYPE_BLIND_BOX_REWARD,
			"key": "blind_box_reward",
			"run": func(done: Callable):
				BlindBoxRewardPopup.claim(rewards, boxes,
					func(): EventBus.dispatchCustomEvent(CustomEvent.BLIND_BOX_OPENED, false), done),
			"cancel": func(): BlindBoxManager.getInstance().refreshBlindBoxInfoIfRewardQueueEmpty()})

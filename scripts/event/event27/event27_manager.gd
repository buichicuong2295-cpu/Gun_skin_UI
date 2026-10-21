## Event27Manager — ported from src/game/event/event27/Event27Manager.js (+ network/Event27NetworkHandler.js as the
## inner Network, Event27ThemeUtils.js as the static theme helpers). One event, three themes (Happy Shark, Galaxy,
## Samurai = Event32): the layouts come from scenes/ccs/game/event/event27/<theme>/, the theme views override the
## bubble / character / quick turn animation (the JS loads view/galaxy|samurai/*.js over the prototypes).
## TODO(GĐ3): ShopModule.openShop (gold / token bars, out of token), PopupRuleManager.popupPayForToken.
class_name Event27Manager
extends RootEventManager

const LOG_TAG := "[Event27Manager]"
const LAYOUT_DIRS := {0: "happy-shark", 1: "galaxy", 2: "samurai"}
const SHEET_DIRS := {0: "event27-shark", 1: "event27-galaxy", 2: "event27-samurai"}
const FRAMES_ROOT := "res://assets/markets/vn/texture/sheet/event/frames/"

static var _instance: Event27Manager = null


static func getInstance() -> Event27Manager:
	if _instance == null:
		_instance = Event27Manager.new()
	return _instance


func _init() -> void:
	_data = Event27Data.new()
	_network = Network.new()
	_network._manager = self
	InboxRewardLayer.addEventDelegateProvider(getScene)


func getData() -> Event27Data: return _data
func getNetwork() -> Network: return _network


func getTutorialKey() -> String:
	return "event27_tutorial_{1}_{2}".replace("{1}", str(EventRankingData._myUserId())).replace("{2}", str(getData().getTheme()))


func hasTutorial() -> bool:
	return not UserData.getBoolFromKey(getTutorialKey(), false)


func markTutorial() -> void:
	UserData.setBoolFromKey(getTutorialKey(), true)


## PopupManager.showPopupOutOfFreemodeEventToken("") with the theme token as emoticon
func showPopupOutOfToken() -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node("PopupOutOfFreemodeEventToken"):
		return
	var popup := PopupConfirmWithEmo.new()
	popup.name = "PopupOutOfFreemodeEventToken"
	parent.add_child(popup)
	popup.runActionAppear()
	popup.setBtnCloseVisible(true)
	popup.setMessage(Localization.text("txt_notify_not_enough_token").replace("@token@", Localization.text("")))
	popup.setStringYes(Localization.text("TXT_BUY_MORE"))
	popup.setStringNo(Localization.text("TXT_SHOOT_FISH"))
	popup.setNoFunc(func(): RoomModule.getInstance().checkGoToFreemode())
	popup.setEmo(getToken())
	if popup.imageEmo:  # getEmoObject().setScale(1.4)
		popup.imageEmo.scale = Vector2(1.4, 1.4)
	popup.setYesFunc(func(): PopupManager.showPopupUnavailable())  # TODO(GĐ3): PopupRuleManager.popupPayForToken()


func checkNotEnoughToken(amount: float) -> bool:
	if getData().getToken() < amount:
		showPopupOutOfToken()
		return true
	return false


## ResponseTurn of a quick turn: the theme animation first (Galaxy / Samurai), then the rewards
func handleQuickTurn(r: Dictionary) -> void:
	var scene = getScene()
	var showRewardFunc := func():
		if scene:
			scene.onQuickTurn(r.get("rewards", []), float(r.get("spentToken", 0)))
	match getData().getTheme():
		Event27Data.THEME.Galaxy, Event27Data.THEME.Samurai:
			Event27Views.QuickAnimLayer.showPopup(showRewardFunc)
		_:
			showRewardFunc.call()


# ──────────────────────── Event27ThemeUtils ────────────────────────

func theme() -> int:
	return getData().getTheme()


## the theme's version of a layout (the _ccs class is loaded per theme)
func layout(name: String) -> String:
	return "res://scenes/ccs/game/event/event27/%s/%s.tscn" % [LAYOUT_DIRS.get(theme(), "galaxy"), name]


## Event27ThemeUtils.getIcon (RootEventManager.getIcon is the lobby icon node)
## a sprite frame of the theme sheet first (the sheets share frame names; the JS loads only the theme's sheet)
func frame(name: String) -> Texture2D:
	var p: String = FRAMES_ROOT + SHEET_DIRS.get(theme(), "event27-galaxy") + "/" + name + ".tres"
	if ResourceLoader.exists(p):
		return load(p)
	return ResMgr.getTexture(name)


func getIconFile() -> String:
	match theme():
		Event27Data.THEME.HappyShark: return "event27_icon_shark.png"
		Event27Data.THEME.Samurai: return "event27_icon_samurai.png"
	return "event27_icon_galaxy.png"


func getToken() -> String:
	match theme():
		Event27Data.THEME.HappyShark: return "event27_icon_shark.png"
		Event27Data.THEME.Samurai: return "event27_token_samurai.png"
	return "event27_token_galaxy.png"


func getEventNameKey() -> String:
	return "TXT_EVENT27_{theme}".replace("{theme}", str(theme()))


func getTokenNameKey() -> String:
	return "txt_event27_token_name_{theme}".replace("{theme}", str(theme()))


func getSubToken() -> String:
	return "event27_sub_token_icon.png"


func getBackground() -> String:
	match theme():
		Event27Data.THEME.HappyShark: return Res.background_event27_shark_bgr
		Event27Data.THEME.Samurai: return Res.background_event27_samurai_bgr
	return Res.background_event27_galaxy_bgr


func getSubTokenName() -> String:
	return Localization.text("txt_event27_sub_token_name_2" if theme() == Event27Data.THEME.Samurai else "txt_event27_sub_token_name_1")


func getChestName() -> String:
	return Localization.text("txt_event27_chest_2" if theme() == Event27Data.THEME.Samurai else "txt_event27_chest_1")


# ──────────────────────── Event27NetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[Event27NetworkHandler]"
	var _manager: Event27Manager = null

	static func _decode(type: String, data: PackedByteArray) -> Dictionary:
		return Proto.decode("event27." + type, InPacket.new(data).getFlatBuffer())

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			ProtoCmd.EVENT_27_INFO:
				onInfoResponse(_decode("ResponseInfo", data))
			ProtoCmd.EVENT_27_ENTER:
				onEnterResponse(_decode("ResponseEnter", data))
			ProtoCmd.EVENT_27_TURN:
				onTurnResponse(_decode("ResponseTurn", data))
			_:
				return false
		return true

	func sendInfoRequest() -> void:
		sendProtobuf(ProtoCmd.EVENT_27_INFO)

	## ResourceDownloader.downloadGroup(EVENT_27): assets ship with the build
	func sendEnterRequest() -> void:
		sendProtobuf(ProtoCmd.EVENT_27_ENTER)

	## amount < 0: quick turn (every token)
	func sendTurnRequest(amount: int) -> void:
		var check := 1 if amount < 0 else amount
		if check > 0 and _manager.checkNotEnoughToken(check):
			return
		sendProtobuf(ProtoCmd.EVENT_27_TURN, Proto.encode("event27.RequestTurn", {"token": amount}))

	func onInfoResponse(r: Dictionary) -> void:
		var data := _manager.getData()
		data.setEnabled(true)
		data.setEXP(float(r.get("endTime", 0)))
		data.setToken(float(r.get("token", 0)))
		data.setUnitPrice(float(r.get("unitPrice", 0)))
		data.setTheme(int(r.get("theme", 0)))
		var samurai := data.getTheme() == Event27Data.THEME.Samurai
		var tokenId: int = ItemConstants.ITEM_ID.EVENT_32_TOKEN if samurai else ItemConstants.ITEM_ID.EVENT_27_TOKEN
		var oldTokenId: int = ItemConstants.ITEM_ID.EVENT_27_TOKEN if samurai else ItemConstants.ITEM_ID.EVENT_32_TOKEN
		var accumulations: Array = r.get("accumulations", [])
		# freemode collect milestone (the room's item collector)
		FreemodeData.getInstance().removeMilestone(oldTokenId)
		FreemodeData.getInstance().addMilestone(tokenId, accumulations, float(r.get("endTime", 0)))
		if RoomScene.instance and RoomScene.instance.has_method("addItemCollectMilestones"):
			RoomScene.instance.addItemCollectMilestones(tokenId, accumulations)

	static func _content(data: Event27Data, content: Dictionary) -> void:
		data.setMap(Event27Data.MapData.createFromProtobuf(content.get("map", {})))
		data.setCharacter(Event27Data.CharacterData.createFromProtobuf(content.get("character", {})))
		data.setChests(Event27Data.ChestData.createListFromProtobuf(content.get("chests", [])))
		data.setGrandPrize(Event27Data.grandPrizeFromProtobuf(content.get("grandPrize", {})))

	func onEnterResponse(r: Dictionary) -> void:
		var data := _manager.getData()
		data.setToken(float(r.get("token", 0)))
		_content(data, r.get("content", {}))
		data.setButtons(r.get("buttons", []).map(func(b): return int(b)))
		ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.EVENT_27)

	## 20+ results (or none): quick turn, the content is replaced and the theme animation plays
	func onTurnResponse(r: Dictionary) -> void:
		var data := _manager.getData()
		data.setToken(float(r.get("token", 0)))
		var results: Array = r.get("listResults", [])
		var scene = _manager.getScene()
		if results.size() >= 20 or results.is_empty():
			_content(data, r.get("content", {}))
			_manager.handleQuickTurn(r)
		elif scene:
			scene.onTurn(results, float(r.get("spentToken", 0)))

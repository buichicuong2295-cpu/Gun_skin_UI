## CheatModule — ported from src/game/cheat/CheatModule.js (game.cheat)
## Developer cheats (non-live builds only, isEnabled()): builds cheat command strings ("gold;100", "ADD_ITEM;id;n",
## "newday;1"...) and sends them through CheatHandler; opens the cheat menu / test UI menu; keeps the assistive touch
## widget state; the IAP cheat flag (cheat buy instead of a real payment); the Telegram chat id of the log sender.
## Not ported (Cocos / native only): LoaderJS lazy loading (scripts are always loaded), debugMode (cc._initDebugSetting:
## Godot prints always go to the console), sendTelegramLog / sendStringToFile (Logger log buffer + Telegram uploader
## are not ported: a toast says so).
class_name CheatModule
extends RefCounted

const DEFAULT_CHAT_ID := "-1001956264999/7359"  # iCa Jenkins Notifier, topic Log
const IID := ItemConstants.ITEM_ID
const CAT := ItemConstants.CATEGORY
## the amount paid for 1 membership point (Xu hội viên)
const MEM_POINT_RATE := 2000

static var _instance: CheatModule = null

var _handler: CheatHandler = null
var _view = null  # CheatMenu
var _testUIView = null  # TestUIMenu
var _assistiveTouchPosition := Vector2.ZERO  # Godot coordinates (y down) of the widget centre
var _assistiveTouch = null  # CheatAssistiveTouchWidget
var _assistiveTouchLayer: CanvasLayer = null
var _assistiveTouchVisible := true
var _teleChatId = null
var _cheatPay := false
var _cachedItemIds = null
## SUPER_BOT_ENABLED toggle ("superbot" command); BotConstants.SUPER_BOT_ENABLED is a const in the port
var superBotEnabled := false


static func getInstance() -> CheatModule:
	if _instance == null:
		_instance = CheatModule.new()
	return _instance


func _init() -> void:
	_handler = CheatHandler.create()
	_cheatPay = not GC.isLive()
	# cc.p(winSize.width - 20, 140), y up -> y down
	_assistiveTouchPosition = Vector2(BaseNode.DESIGN_SIZE.x - 20, BaseNode.DESIGN_SIZE.y - 140)


# ──────────────────────── Commands ────────────────────────

## Request a cheat from server
func sendCmd(cmd: String) -> void:
	if cmd == "":
		NotificationLayer.getInstance().notifyBot("COMMAND IS NULL")
		return
	if cmd == "superbot":
		superBotEnabled = not superBotEnabled
		NotificationLayer.getInstance().notifyBot("SUPER_BOT_ENABLED: " + str(superBotEnabled))
		return
	print("[CheatModule] send cmd: ", cmd)
	_handler.sendCheat(cmd)


func _myInfo(key: String) -> float:
	return float(LobbyModule.getInstance().getMyUserInfo().get(key, 0))


static func _numStr(value: float) -> String:
	return str(int(value)) if absf(value) < 1e18 and value == floorf(value) else str(value)


func setCoin(value: float) -> void:
	var number := maxf(value, 0)
	sendCmd("gold;" + _numStr(number - _myInfo("gold")))


func addCoin(value: float) -> void:
	sendCmd("gold;" + _numStr(value))


func setGem(value: float) -> void:
	var number := maxf(value, 0)
	sendCmd("ticket;" + _numStr(number - _myInfo("ticket")))


func addGem(value: float) -> void:
	sendCmd("ticket;" + _numStr(value))


## Add member ship point (Xu hội viên)
func addMemPoint(value: float) -> void:
	sendCmd("addmempoint;" + _numStr(value))


func setMedal(value: float) -> void:
	var number := maxf(value, 0)
	sendCmd("ADD_MEDAL;" + _numStr(number - _myInfo("medal")))


func addMedal(value: float) -> void:
	sendCmd("ADD_MEDAL;" + _numStr(value))


func setLevel(value: float) -> void:
	sendCmd("level;" + _numStr(maxf(value, 1)))


func addLevel(value: float) -> void:
	setLevel(_myInfo("level") + value)


func setItem(itemId: int, value: float) -> void:
	var number := maxf(value, 0)
	var item := ItemsManager.getInstance().getItemInventory(itemId)
	if item == null:
		sendCmd("ADD_ITEM;%d;%s" % [itemId, _numStr(value)])
		return
	sendCmd("ADD_ITEM;%d;%s" % [itemId, _numStr(number - item.getAmount())])


func addItem(itemId: int, value: float) -> void:
	sendCmd("ADD_ITEM;%d;%s" % [itemId, _numStr(value)])


func addToken(tokenId: int, value: float) -> void:
	sendCmd(convertTokenIdToString(tokenId) + ";" + _numStr(value))


## Change server (dev / sandbox / live / happy): the server_config.json addresses of that server, then re-login
func changeServer(serverId: int) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(GC.marketPath("config/json/server_config.json")))
	var servers: Array = data.get("servers", []) if data is Dictionary else []
	if serverId < 0 or serverId >= servers.size():
		push_warning("[CheatModule] <changeServer> don't have server info with server id: %d" % serverId)
		return
	var serverData: Dictionary = servers[serverId]
	var web := OS.has_feature("web")
	Net.serverInfo.balancers = serverData.get("balancersH5" if web else "balancers", [])
	Net.serverInfo.addresses = serverData.get("addressesH5" if web else "addresses", []).duplicate(true)
	if GC.isLocal():
		Net.serverInfo.resetIndex()
		print("CONNECT TO: ", JSON.stringify(Net.serverInfo.getAddress()))
		return
	GC.SERVER_ID = serverId
	Net.serverInfo.resetIndex()
	_reconnect()


## Connect to another server
func connectServer(ip: String, port: int) -> void:
	if ip == "" or port <= 0:
		return
	Net.serverInfo.addresses.push_front({"ip": ip, "port": port})  # serverInfo.add_address
	Net.serverInfo.balancers = []
	_reconnect()


func _reconnect() -> void:
	Net.disconnectServer()
	LoginManager.getInstance().connectAndLogin()  # the same session (ID or social)


func changeCountry(languageType: int) -> void:
	var cmd := "ipreset"
	match languageType:
		LangsConfig.IN: cmd = "ipset;1.10.10.1"
		LangsConfig.ID: cmd = "ipset;101.255.1.1"
		LangsConfig.RU: cmd = "ipset;109.167.247.2"
		LangsConfig.MY: cmd = "ipset;103.100.46.1"
		LangsConfig.SA: cmd = "ipset;109.82.0.2"
		LangsConfig.KW: cmd = "ipset;104.28.106.119"
		LangsConfig.AE: cmd = "ipset;103.245.223.1"
		LangsConfig.EG: cmd = "ipset;102.128.176.1"
		LangsConfig.TR: cmd = "ipset;104.237.228.254"
		LangsConfig.PK: cmd = "ipset;101.53.224.1"
		LangsConfig.KH: cmd = "ipset;102.129.157.1"
		LangsConfig.LA: cmd = "ipset;103.1.232.1"
		LangsConfig.PH: cmd = "ipset;119.92.244.146"
		LangsConfig.TH: cmd = "ipset;223.24.184.8"
	sendCmd(cmd)


## Complete all quests/missions
func finishQuests() -> void:
	sendCmd("questComp")


## New day (also on the guild server)
func newDay() -> void:
	sendCmd("newday;1")
	GuildManager.getInstance().getNetwork().sendGuildCheatCmd("newday")


## finish countdown moso
func finishMoSo() -> void:
	sendCmd("pearl;24;0")


func removeDevice() -> void:
	sendCmd("removeDevice")


func unlockGuild() -> void:
	sendCmd("regisday;10")


## cheat cooldown show offer zlp repay
func cheatOfferZLP() -> void:
	sendCmd("offerCool;7;1")


func connectGlobalCountryIP(ip: String) -> void:
	sendCmd("ipset;" + ip)


func getHandler() -> CheatHandler:
	return _handler


# ──────────────────────── Views ────────────────────────

func showView() -> Node:
	if not isEnabled():
		return null
	var menu := CheatMenu.new()
	PopupManager.showLayer(menu, "CheatMenu")
	menu.setManager(self)
	menu.setData()
	_view = menu
	return menu


func getView():
	return _view if _view != null and is_instance_valid(_view) else null


func showTestUIView(parent: Node = null, zOrder: int = 0) -> Node:
	if _testUIView != null and is_instance_valid(_testUIView):
		_testUIView.visible = true
		_testUIView.show_popup()
		return _testUIView
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	_testUIView = TestUIMenu.new()
	_testUIView.name = "TestUIMenu"
	parent.add_child(_testUIView)
	if zOrder != 0:
		_testUIView.z_index = zOrder
	_testUIView.setKeepOnHide(true)
	_testUIView.show_popup()
	return _testUIView


func hideView() -> void:
	if _view == null or not is_instance_valid(_view):
		return
	_view.hide_popup()


## Add item
func convertTokenIdToString(tokenId: int) -> String:
	match tokenId:
		IID.EVT03_TOKEN: return "e03Token"
		IID.EVT04_TOKEN: return "e04Token"
		IID.EVENT14_TOKEN: return "evt14Token"
		IID.EVENT_27_TOKEN: return "e27Token"
		IID.EVENT_28_TOKEN: return "e28Token"
		IID.EVENT_30_TOKEN: return "e30Token"
	return ""


## pack: ex. 1A, 2A
func sendCheatBuy(pack: String, type: int) -> void:
	if not _cheatPay and not GC.isLocal():
		return
	sendCmd("iappay;%s;%d" % [pack, type])
	ShopModule.getInstance().closeShop()


func updateCheatPay() -> void:
	setCheatPay(not _cheatPay)


func getCheatPay() -> bool:
	return _cheatPay


func setCheatPay(value: bool) -> void:
	_cheatPay = value


func unlockMapSaga(cmd: String) -> void:
	sendCmd(cmd)


# ──────────────────────── Assistive touch ────────────────────────

## RootScene._initAssistiveTouch: the floating dev button above everything (a CanvasLayer on the window, kept
## across screen changes), non-live only
func initAssistiveTouch(tree: SceneTree = null) -> void:
	if GC.isLiveBuild():
		return
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if _assistiveTouchLayer != null and is_instance_valid(_assistiveTouchLayer):
		return
	_assistiveTouchLayer = CanvasLayer.new()
	_assistiveTouchLayer.name = "CheatAssistiveTouchLayer"
	_assistiveTouchLayer.layer = 100  # zOrder 10000: above popups
	tree.root.add_child.call_deferred(_assistiveTouchLayer)
	var widget := CheatAssistiveTouchWidget.create()
	_assistiveTouchLayer.add_child(widget)
	setAssistiveTouch(widget)
	widget.updatePosition.call_deferred(_assistiveTouchPosition)


func getAssistiveTouch():
	return _assistiveTouch if _assistiveTouch != null and is_instance_valid(_assistiveTouch) else null


func setAssistiveTouchPosition(position: Vector2) -> void:
	_assistiveTouchPosition = position


func getAssistiveTouchPosition() -> Vector2:
	return _assistiveTouchPosition


func setAssistiveTouch(widget) -> void:
	_assistiveTouch = widget
	_assistiveTouch.visible = _assistiveTouchVisible


func toggleAssistiveTouch() -> void:
	if getAssistiveTouch() != null:
		_assistiveTouchVisible = not _assistiveTouchVisible
		_assistiveTouch.visible = _assistiveTouchVisible


# ──────────────────────── Items ────────────────────────

## {category: [item ids]} of the categories the item picker offers
func getListItemSelect() -> Dictionary:
	if _cachedItemIds != null and not (_cachedItemIds as Dictionary).is_empty():
		return _cachedItemIds
	var manager := ItemsManager.getInstance()
	var categories := [CAT.FREEMODE, CAT.BUFF_ITEM, CAT.HUD, CAT.GEM, CAT.WING, CAT.TRAIL, CAT.SHIELD, CAT.GUN_SKIN,
		CAT.INTERACT, CAT.FISH_SKIN, CAT.BACKGROUND_FREEMODE_SKIN, CAT.VIP_COUPON, CAT.BB_GUN, CAT.BB_WINGS,
		CAT.BB_NORMAL, CAT.BB_GUN_PIECE, CAT.OFFER_COUPON, CAT.CARD_CHEST, CAT.CARD_COLLECTION]
	var res := {}
	for category in categories:
		res[category] = manager.getItemsConfigByCategories([category]).map(func(e): return e.getId())
	_cachedItemIds = res
	return res


# ──────────────────────── Telegram log ────────────────────────

## Logger log buffer + Telegram upload are not ported (Godot logs go to the console / user://logs)
func sendTelegramLog() -> void:
	GuiSystemToast.showSystemToast("No log to send")


func getTeleChatId() -> String:
	if _teleChatId == null:
		_teleChatId = UserData.getStringFromKey("teleChatIdThreadId", "")
	return _teleChatId


func setTeleChatId(value) -> void:
	var v := str(value)
	_teleChatId = v
	UserData.setStringFromKey("teleChatIdThreadId", v)
	GuiSystemToast.showSystemToast("Đã set chat id: " + v)


func getDefaultChatId() -> String:
	return DEFAULT_CHAT_ID


## fr.UserData.clear(): wipe the local storage
func clearLocalStorage() -> void:
	var cfg := UserData._store()
	cfg.clear()
	cfg.save(UserData.PATH)


func isEnabled() -> bool:
	return not GC.isLiveBuild()

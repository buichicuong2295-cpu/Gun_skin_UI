## NocIndexManager — ported from src/game/mini-game/menu/nocindex/NocIndexManager.js
## Entry of NocIndex: preload the info for the lobby red dot (login / when the server flag arrives), open the
## scene (an overlay on the running screen), clear state on login.
## TODO(GĐ3): ShopModule payment shop data (gold / diamond packs) for the funding tab
## TODO(GĐ6): ResourceDownloader group NOC_INDEX
class_name NocIndexManager
extends RefCounted

static var _instance: NocIndexManager = null

var _data: NocIndexData = null
var _network: NocIndexNetworkHandler = null
var _scene: Node = null
var _icon: Node = null
var _infoPreloaded := false


static func getInstance() -> NocIndexManager:
	if _instance == null:
		_instance = NocIndexManager.new()
	return _instance


func _init() -> void:
	_data = NocIndexData.getInstance()
	_network = NocIndexNetworkHandler.getInstance()
	# GameFunction.js: the NOCINDEX_FEATURE_ENABLED flag only arrives with SYSTEM_GAME_FUNCS
	SystemModule.getInstance().addDelegate(self)


func getData() -> NocIndexData: return _data
func getNetwork() -> NocIndexNetworkHandler: return _network


## TODO(GĐ3): ShopModule.getCacheShopData(SHOP_GOLD)
func getPaymentShopData():
	return null


func setScene(s: Node) -> void: _scene = s
func getScene() -> Node: return _scene if is_instance_valid(_scene) else null
func setIcon(i: Node) -> void: _icon = i
func getIcon() -> Node: return _icon if is_instance_valid(_icon) else null


## (re)login: data and handler live for the whole process
func clearLogin() -> void:
	_infoPreloaded = false
	_data.clearLogin()
	_network.clearPriceRequestPending()


## snapshot for the lobby red dot only (deduped: login + the server flag)
func preloadInfo() -> void:
	if not SystemModule.isOn("NOCINDEX_FEATURE_ENABLED"):
		return
	if _infoPreloaded:
		return
	_infoPreloaded = true
	_network.sendInfoRequest()


func clearInfoPreload() -> void:
	_infoPreloaded = false


## SystemModule delegate (GameFunction.refresh)
func onGameFunctionsResponse(_r) -> void:
	preloadInfo()


func goToMinigame() -> void:
	if not SystemModule.isOn("NOCINDEX_FEATURE_ENABLED"):
		return
	# no gold threshold for NocIndex (trading / funding check inside)
	_network.sendInfoRequest()
	_showScene()


func _showScene() -> void:
	var parent := ScreenMgr.getCurrScreen()
	if not is_instance_valid(parent) or parent.has_node("NocIndexScene"):
		return
	var menu = MiniGameManager.getInstance().getMenu()
	if menu and menu.has_method(&"quickHide"):
		menu.quickHide()
	NocIndexScene.new().showScene()

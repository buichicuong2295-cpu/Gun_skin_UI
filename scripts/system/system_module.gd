## SystemModule — ported subset of src/game/system/SystemModule.js (+ GameFunction.js)
## SYSTEM_GAME_FUNCS (GAME_FUNCTION flags come from the server after login), server time, gift code (showCode /
## GIFT_CODE_REQ -> GuiCode, GiftCodeData), language (showLanguage / SYSTEM_CHANGE_LANGUAGE -> PopupLanguage).
## Also the naming request / answer (PROFILE_NAMING: JS LobbyModule.sendNamingRequest / onNamingResponse and the
## DataLobbyModule name length rules), kept here with GuiNaming / GuiRename: nothing else handles that packet.
class_name SystemModule
extends RootNetworkHandler

static var _inst: SystemModule = null

## GAME_FUNCTION (GameFunction.js) — key -> bool, filled by onGameFunctionsResponse
static var GAME_FUNCTION: Dictionary = {}


static func getInstance() -> SystemModule:
	if _inst == null:
		_inst = SystemModule.new()
	return _inst


static func isOn(key: String) -> bool:
	return GAME_FUNCTION.get(key, false)


## server time (cmdReceiveTimeServer): server ms at the moment the packet arrived + local clock then
var timeServer: float = -1.0
var currTime: float = 0.0
var currIngameTime: float = 0.0


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.SYSTEM_GAME_FUNCS:
			onGameFunctionsResponse(GameFunctionResponse.new(data))
			return true
		PacketId.SYSTEM_SERVER_TIME:
			cmdReceiveTimeServer(CmdSystemReceiveTimeServer.new(data))
			return true
		PacketId.GIFT_CODE_REQ:
			cmdReceiveCodeResp(CmdSystemReceiveCodeResp.new(data))
			return true
		PacketId.SYSTEM_CHANGE_LANGUAGE:
			onChangeLanguageResponse(ChangeLanguageResponse.new(data))
			return true
		PacketId.PROFILE_NAMING:
			onNamingResponse(NamingResponse.new(data))
			return true
	return false


# ──────────────────────── Gift code ────────────────────────

## the open gift code popup (JS keeps one GuiCode instance)
var guiCode: GuiCode = null
var guiLanguage: PopupLanguage = null


func showCode() -> void:
	if _getGuiCode():
		return
	guiCode = GuiCode.new()
	PopupManager.showLayer(guiCode, GuiCode.LAYER_NAME)


func hideCode() -> void:
	if _getGuiCode():
		guiCode.hideGui()


## SystemReqCode
func sendReqGetGift(code: String) -> void:
	sendPacket(SystemReqCode.new(code))


func _getGuiCode() -> GuiCode:
	return guiCode if is_instance_valid(guiCode) and guiCode.is_inside_tree() else null


## success: close + "check the mail box"; failure: the error on the popup (message box when it is gone)
func cmdReceiveCodeResp(cmd: CmdSystemReceiveCodeResp) -> void:
	SystemManager.hideProcessing()  # SYSTEM_HIDE_DISABLE_SCREEN
	var str_key := ""
	match cmd.result:
		GiftCodeData.GIFT_CODE_SUCCESS, GiftCodeData.GIFT_CODE_SUCCESS_COMPLETE:
			hideCode()
			PopupManager.inform(Localization.text("gift_code_success_text"))  # SYSTEM_SHOW_MESSAGE_BOX
			return
		GiftCodeData.GIFT_CODE_FAIL:
			str_key = "gift_code_fail_text"
		GiftCodeData.GIFT_CODE_FAIL_ALREADY_USED:
			str_key = "gift_code_fail_already_use_text"
		GiftCodeData.GIFT_CODE_FAIL_MAINTENANCE:
			str_key = "noti_maintaining"
		GiftCodeData.GIFT_CODE_FAIL_NOT_AVAILABLE:
			str_key = "gift_code_not_available_text"
		GiftCodeData.GIFT_CODE_FAIL_OUT_LIMIT:
			str_key = "gift_code_out_limit_text"
		_:
			return
	var text := Localization.text(str_key)
	var gui := _getGuiCode()
	if gui:
		gui.setError(text)
	else:
		PopupManager.inform(text)


# ──────────────────────── Language ────────────────────────

func showLanguage() -> void:
	guiLanguage = PopupLanguage.showPopup()


func sendChangeLanguageRequest(country_code: int) -> void:
	sendPacket(ChangeLanguageRequest.new(country_code))


func onChangeLanguageResponse(cmd: ChangeLanguageResponse) -> void:
	match cmd.status:
		ChangeLanguageResponse.STATUS_CODE_SUCCESS:
			if is_instance_valid(guiLanguage):
				guiLanguage.onChangeLanguage()
		ChangeLanguageResponse.STATUS_CODE_FAILED:
			if ScreenMgr.getCurrScreen() is LobbyLayer:  # LobbyScene.instance
				PopupManager.showPopupInform("TXT_SOMETHING_WENT_WRONG", "emo_16.png", true, "popup_error_language")


# ──────────────────────── Naming (JS LobbyModule / DataLobbyModule) ────────────────────────

## DataLobbyModule._minNameLength / _maxNameLength (not sent by the server)
var _minNameLength := 4
var _maxNameLength := -1  # -1: 14 on live, 32 elsewhere (read when asked: the server is chosen after start)


func getMinLengthName() -> int:
	return _minNameLength


func getMaxLengthName() -> int:
	if _maxNameLength < 0:
		return 14 if GC.isLive() else 32
	return _maxNameLength


func isValidName(name_text: String) -> bool:
	return name_text.length() >= getMinLengthName() and name_text.length() <= getMaxLengthName()


## LobbyModule.sendNamingRequest (NamingRequest)
func sendNamingRequest(name_text: String) -> void:
	sendPacket(NamingRequest.new(name_text))


## PopupManager.showPopupInvalidName
static func showPopupInvalidName() -> void:
	PopupManager.showPopupInform("txt_name_wrong_format", "emo_9.png", true, "popup_invalid_name")


## PopupManager.showPopupThisIsYourName
static func showPopupThisIsYourName() -> void:
	PopupManager.showPopupInform("txt_this_is_your_name_use_another", "emo_9.png", true, "PopupThisIsYourName")


## LobbyModule.onNamingResponse: success -> naming count / gold / name, the lobby profile, close the naming popups,
## refresh the settings; failures -> a message
func onNamingResponse(response: NamingResponse) -> void:
	match response.result:
		NamingResponse.SUCCESS:
			var lm := LobbyModule.getInstance()
			lm.getData()["namingCnt"] = response.namingCnt
			lm.getMyUserInfo()["gold"] = response.gold
			lm.getMyUserInfo()["userName"] = response.userName
			var menuLayer := ScreenMgr.getCurrScreen() as LobbyLayer
			if menuLayer:
				menuLayer.refreshProfile()
				for n in [GuiRename.LAYER_NAME, GuiNaming.LAYER_NAME]:
					var layer := menuLayer.get_node_or_null(NodePath(n))
					if layer and layer.has_method(&"runActionDisappear"):
						layer.call(&"runActionDisappear")
				var settingLayer := GuiSettingNew.getSettingLayer(menuLayer)
				if settingLayer:
					settingLayer.refresh()
			PopupManager.inform(Localization.text("txt_rename_success"), "emo_2.png")  # SYSTEM_SHOW_ICON_MESSAGE_BOX
		NamingResponse.FAILED:
			PopupManager.inform(Localization.text("txt_failed_please_check_again"))
		NamingResponse.EXISTED:
			PopupManager.inform(Localization.text("txt_name_existed"))
		NamingResponse.FILTER:
			showPopupInvalidName()
		NamingResponse.OUTGOLD:
			PopupManager.showPopupOutOfGold()
		NamingResponse.SAMENAME:
			PopupManager.inform(Localization.text("txt_this_is_your_name_use_another"))
		NamingResponse.BLOCK:
			PopupManager.inform(Localization.text("txt_feature_is_in_maintaining"))


# ──────────────────────── Server time ────────────────────────

static func _nowMs() -> float:
	return Time.get_unix_time_from_system() * 1000.0


func sendGetTimeServer() -> void:
	sendPacket(OutPacket.new(PacketId.SYSTEM_SERVER_TIME))


func cmdReceiveTimeServer(cmd: CmdSystemReceiveTimeServer) -> void:
	timeServer = cmd.timeServer
	currTime = _nowMs()
	currIngameTime = currTime


## getTimeServer: current server time in ms
func getTimeServer() -> float:
	return timeServer + (_nowMs() - currTime)


func getTimeServerToFireIngame() -> float:
	return timeServer + (_nowMs() - currIngameTime)


## toClientTime(serverTime ms) -> local ms
func toClientTime(server_time: float) -> float:
	return server_time + (currTime - timeServer)


## serverTime2ClientTime(serverTime s) -> local s
func serverTime2ClientTime(server_time: float) -> float:
	return _nowMs() * 0.001 + getDtByServerTime(server_time)


func getDtByServerTime(server_time: float) -> float:
	return server_time - getTimeServer() * 0.001


func sendGameFunctionsRequest() -> void:
	sendPacket(GameFunctionRequest.new(false, false))


func onGameFunctionsResponse(response: GameFunctionResponse) -> void:
	for f in response.gameFunctions:
		GAME_FUNCTION[f["key"]] = f["value"]
	RoomModule.getInstance().sendLionBossInfoRequest()  # GAME_FUNCTION.refresh: the lion boss record / AOE pace / gifts
	callDelegates(&"onGameFunctionsResponse", response)


## SystemSendPacket.js GameFunctionRequest
class GameFunctionRequest extends OutPacket:
	var haveSim := false
	var isSimulator := false

	func _init(have_sim: bool, is_simulator: bool) -> void:
		haveSim = have_sim
		isSimulator = is_simulator
		super()

	func getId() -> int:
		return PacketId.SYSTEM_GAME_FUNCS

	func writeData() -> void:
		putByte(1 if haveSim else 0)
		putByte(1 if isSimulator else 0)


## SystemReceivePacket.js CmdSystemReceiveTimeServer
class CmdSystemReceiveTimeServer extends InPacket:
	var timeServer := -1.0

	func readData() -> void:
		timeServer = getDouble()


## SystemReceivePacket.js GameFunctionResponse
class GameFunctionResponse extends InPacket:
	var type := 0
	var gameFunctions: Array = []

	func readData() -> void:
		type = getByte()
		var size := getByte()
		for i in size:
			var key := getString()
			gameFunctions.append({"key": key, "value": getBool()})


## SystemSendPacket.js SystemReqCode
class SystemReqCode extends OutPacket:
	var code := ""

	func _init(c: String) -> void:
		code = c
		super()

	func getId() -> int:
		return PacketId.GIFT_CODE_REQ

	func writeData() -> void:
		putString(code)


## SystemReceivePacket.js CmdSystemReceiveCodeResp
class CmdSystemReceiveCodeResp extends InPacket:
	var result := 0

	func readData() -> void:
		result = getByte()


## SystemSendPacket.js ChangeLanguageRequest
class ChangeLanguageRequest extends OutPacket:
	var countryCode := 0

	func _init(country_code: int) -> void:
		countryCode = country_code
		super()

	func getId() -> int:
		return PacketId.SYSTEM_CHANGE_LANGUAGE

	func writeData() -> void:
		putInt(countryCode)


## SystemReceivePacket.js ChangeLanguageResponse
class ChangeLanguageResponse extends InPacket:
	const STATUS_CODE_SUCCESS := 0
	const STATUS_CODE_FAILED := 1
	var status := 0

	func readData() -> void:
		status = getByte()


## LobbySendPacket.js NamingRequest
class NamingRequest extends OutPacket:
	var nameText := ""

	func _init(n: String) -> void:
		nameText = n
		super()

	func getId() -> int:
		return PacketId.PROFILE_NAMING

	func writeData() -> void:
		putString(nameText)


## LobbyReceivePacket.js NamingResponse
class NamingResponse extends InPacket:
	const SUCCESS := 1
	const FAILED := -1
	const EXISTED := -2
	const FILTER := -3
	const OUTGOLD := -4
	const SAMENAME := -5
	const BLOCK := -6
	var result := -111
	var gold := -111.0
	var userName := ""
	var namingCnt := -111
	var price := -111

	func readData() -> void:
		result = getByte()
		gold = getDouble()
		userName = getString()
		namingCnt = getByte()
		price = getInt()

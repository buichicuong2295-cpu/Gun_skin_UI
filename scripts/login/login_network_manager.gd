## LoginNetworkManager — ported from src/login/network/LoginNetworkManager.js (+ LoginManager connect flow)
## Flow: connectServer -> HANDSHAKE -> LOGIN -> delegates.onLoginResponse(response)
class_name LoginNetworkManager
extends RootNetworkHandler

const RETURN_CODE_SUCCESS := 0

static var _inst: LoginNetworkManager = null

var userID := 0
var sessionKey := ""


static func getInstance() -> LoginNetworkManager:
	if _inst == null:
		_inst = LoginNetworkManager.new()
	return _inst


## LoginManager.loginWithID
func loginWithID(id: int) -> void:
	userID = id
	sessionKey = ""
	connectAndLogin()


## LoginManager.connectAndLogin
func connectAndLogin() -> void:
	Net.serverInfo.reloadData(func(): Net.connectServer(_onServerConnected))


func _onServerConnected(is_success: bool) -> void:
	if is_success:
		sendHandshakeRequest(func(): callDelegates(&"onLoginFailed", "Handshake timeout"))
	else:
		callDelegates(&"onLoginFailed", "Connect server failed")


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.HANDSHAKE:
			onHandshakeResponse(InPacket.new(data))
			return true
		PacketId.LOGIN:
			onLoginResponse(InPacket.new(data))
			return true
		PacketId.RELOGIN:
			var r := LoginPackets.ReloginResponse.new(data)
			push_warning("[Login] RELOGIN %s:%d (not handled in POC)" % [r.ip, r.port])
			return true
		PacketId.DETECT_COUNTRY:
			callDelegates(&"onDetectingCountryResponse", LoginPackets.DetectingCountryResponse.new(data))
			return true
		PacketId.BAN_NOTIFY:
			removeTimeout(PacketId.LOGIN)
			callDelegates(&"onBanNotify", LoginPackets.BanNotifyResponse.new(data))
			return true
	return false


func sendHandshakeRequest(timeout_cb: Callable) -> void:
	sendPacket(LoginPackets.HandshakeRequest.new())
	addTimeout(PacketId.HANDSHAKE, timeout_cb)


func onHandshakeResponse(_response: InPacket) -> void:
	removeTimeout(PacketId.HANDSHAKE)
	callDelegates(&"onHandshakeResponse", _response)
	sendLoginRequest()


func sendLoginRequest() -> void:
	var request := LoginPackets.LoginRequest.new()
	request.sessionKey = sessionKey
	request.gameId = ""
	request.clientVersion = GC.CLIENT_VERSION
	request.clientSource = "icajs"
	request.deviceID = OS.get_unique_id()
	request.deviceName = OS.get_model_name()
	request.osVersion = OS.get_version()
	request.connectionType = "WIFI"
	request.languageCode = GC.DEFAULT_LANGUAGE
	request.osPlatform = "android" if GC.isLocal() else OS.get_name().to_lower()
	request.packageName = GC.MARKET["packageName"]
	request.xorDecodeSS = 382 if OS.has_feature("web") else 0
	request.gameVersion = GC.getClientVersion()
	request.userID = userID
	sendPacket(request)
	addTimeout(PacketId.LOGIN, func(): callDelegates(&"onLoginFailed", "Login request timeout"))


func onLoginResponse(response: InPacket) -> void:
	removeTimeout(PacketId.LOGIN)
	if response.getError() == RETURN_CODE_SUCCESS:
		Net.setIsLoggedIn(true)
		Net.serverInfo.resetIndex()
		callDelegates(&"onLoginResponse", response)
	else:
		callDelegates(&"onLoginFailed", "Login error %d" % response.getError())


func sendLogoutRequest() -> void:
	sendPacket(LoginPackets.LogoutRequest.new())

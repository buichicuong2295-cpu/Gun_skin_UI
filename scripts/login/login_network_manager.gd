## LoginNetworkManager — ported from src/login/network/LoginNetworkManager.js (+ LoginManager connect flow)
## Flow: connectServer -> HANDSHAKE -> LOGIN -> delegates.onLoginResponse(response)
class_name LoginNetworkManager
extends RootNetworkHandler

const RETURN_CODE_SUCCESS := 0

static var _inst: LoginNetworkManager = null

var userID := 0
var sessionKey := ""  # the session key of the last LOGIN request (LoginData), read by the guild web view


static func getInstance() -> LoginNetworkManager:
	if _inst == null:
		_inst = LoginNetworkManager.new()
	return _inst


## LoginManager.loginWithID (LoginData cleared, test user id)
func loginWithID(id: int) -> void:
	LoginData.getInstance().clear()
	LoginData.getInstance().setUserID(id)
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
	LoginManager.getInstance().clearDataBeforeLogin()
	sendPacket(buildLoginRequest())
	addTimeout(PacketId.LOGIN, func(): callDelegates(&"onLoginFailed", "Login request timeout"))


## the LOGIN request of sendLoginRequest, from LoginData (session key of the social / cached login, test user id)
func buildLoginRequest() -> LoginPackets.LoginRequest:
	var data := LoginData.getInstance()
	sessionKey = data.getSessionKey()
	userID = data.getUserID()
	var request := LoginPackets.LoginRequest.new()
	request.sessionKey = sessionKey
	request.gameId = ""
	request.clientVersion = GC.CLIENT_VERSION
	request.clientSource = "icajs"
	request.deviceID = "qa-web-guest" if PrototypeQA.enabled() and OS.has_feature("web") else OS.get_unique_id()
	request.deviceName = OS.get_model_name()
	request.osVersion = OS.get_version()
	request.connectionType = "WIFI"
	request.languageCode = GC.DEFAULT_LANGUAGE
	request.osPlatform = "android" if GC.isLocal() else OS.get_name().to_lower()
	# the build's app id (ios com.mpt.ica): the server charges an Apple purchase only when the receipt's bundle_id is
	# the session's package (IAPProcessing.charge); both ids are VN in its dataGamePackage
	request.packageName = GC.getPackageName()
	request.xorDecodeSS = 382 if OS.has_feature("web") else 0
	request.gameVersion = GC.getClientVersion()
	request.isGuest = data.isGuest()
	request.userID = userID
	return request


func onLoginResponse(response: InPacket) -> void:
	removeTimeout(PacketId.LOGIN)
	if response.getError() == RETURN_CODE_SUCCESS:
		Net.setIsLoggedIn(true)
		Net.serverInfo.resetIndex()
		LoginData.getInstance().cache()
		callDelegates(&"onLoginResponse", response)
	else:
		callDelegates(&"onLoginFailed", "Login error %d" % response.getError())


func sendLogoutRequest() -> void:
	sendPacket(LoginPackets.LogoutRequest.new())

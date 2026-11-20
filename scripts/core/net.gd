## Net (autoload) — ported from NetworkConnector.js + NetworkManager.js
## Owns the GsnClient, dispatches packets to registered RootNetworkHandler modules.
## Packets are drained within a per-frame time budget so a burst never stalls rendering.
extends Node

signal connected(is_success: bool)
signal disconnected()
## every request a module sends, before the login / connection checks (tests/tools/tap_probe.gd watches it offline)
signal packet_requested(id: int)

const DISPATCH_BUDGET_USEC := 6000
## Not logged even off-live (too frequent) — NetworkManager.onGameMessage
const QUIET_IDS := [PacketId.INGAME_GET_HORDES, PacketId.INGAME_FIRE, PacketId.INGAME_OPEN_FIRE]

var serverInfo := ServerInfo.new()
var _client := GsnClient.new()
var _handlers: Array[RootNetworkHandler] = []
var _isConnected := false
var _loginSuccess := false
var _connectCallback: Callable
## NetworkConnector._hasPopupDisconnected: the next lost connection shows the reconnect popup (false after a
## disconnectServer() the game asked for: logout, cheat / guild re-login); set back to true after each disconnect
var _hasPopupDisconnected := true
## NetworkConnector._timeShowGameFromBackground: a disconnect right after the app came back reconnects silently
var _timeShowGameFromBackground := -100000
const RESUME_RECONNECT_MS := 1000
var log_packets := true
var _packetLog: FileAccess = null  # GC.PACKET_LOG: "<ms> <in|out> <id> <name> <hex body>" per line


func _ready() -> void:
	GC.loadEnv()
	if GC.PACKET_LOG and not GC.isLive():
		_packetLog = FileAccess.open("user://packets.log", FileAccess.WRITE)
		print("[Net] packet log: ", ProjectSettings.globalize_path("user://packets.log"))
	serverInfo.loadConfig(self)
	_client.connected.connect(_on_connected)
	_client.disconnected.connect(_on_disconnected)
	print("[Net] server=", GC.SERVER_ID)


func addHandler(handler: RootNetworkHandler) -> void:
	if not _handlers.has(handler):
		_handlers.append(handler)


func removeHandler(handler: RootNetworkHandler) -> void:
	_handlers.erase(handler)


## NetworkConnector.connectServer
func connectServer(callback: Callable) -> void:
	if not GC.PROTOTYPE_SERVER.is_empty():
		_connectCallback = callback
		_loginSuccess = false
		_client.connectPrototype(PrototypeQA.socket_url(), PrototypeQA.native_cookie)
		return
	var address := serverInfo.getAddress()
	_connectCallback = callback
	# H5 non-local uses wss (NetworkConnector.connect)
	var ssl := OS.has_feature("web") and not GC.isLocal()
	print("[Net] <CONNECTOR> ", address["ip"], " ", address["port"])
	_loginSuccess = false
	_client.connectTo(str(address["ip"]), int(address["port"]), ssl)


## NetworkConnector.disconnect(popupDisconnect): popupDisconnect = show the reconnect popup for this disconnect
func disconnectServer(popupDisconnect: bool = false) -> void:
	_loginSuccess = false
	_hasPopupDisconnected = popupDisconnect
	_client.disconnectNow()


## NetworkConnector.setTimeEventShow: the app came back from the background (main: NOTIFICATION_APPLICATION_RESUMED)
func setTimeEventShow() -> void:
	_timeShowGameFromBackground = Time.get_ticks_msec()


## NetworkConnector.reconnect: login again with the same session (the server info reloaded first when expired)
func reconnect() -> void:
	GuildNetworkClient.getInstance().clearOnLogin()
	if not GC.isLocal() and serverInfo.expired():
		serverInfo.reloadData(func(): LoginManager.getInstance().connectAndLogin())
	else:
		LoginManager.getInstance().connectAndLogin()


func isConnected() -> bool:
	return _isConnected


func getIsLoggedIn() -> bool:
	return _loginSuccess


func setIsLoggedIn(value: bool) -> void:
	_loginSuccess = value


## NetworkConnector.sendPacket
func sendPacket(request: OutPacket) -> void:
	packet_requested.emit(request.getCmdId())
	if not _loginSuccess and request.getCmdId() > PacketId.LOGIN:
		return
	if not _isConnected:
		push_warning("[Net] send while disconnected: %s" % PacketId.getMessageName(request.getCmdId()))
		PopupManager.showPopupDisconnected()  # NetworkConnector.sendPacket
		return
	request.putData()
	_logPacket("out", request.getCmdId(), request.getData())
	_client.send(request)


func sendPacketId(id: int) -> void:
	sendPacket(OutPacket.new(id))


func _process(_delta: float) -> void:
	_client.poll()
	var q := _client.queue
	if q.is_empty():
		return
	var start := Time.get_ticks_usec()
	var n := 0
	while n < q.size():
		var item: Array = q[n]
		n += 1
		var t := Time.get_ticks_usec()
		_dispatch(item[0], item[1])
		DebugOverlay.addPacket(item[0], t)  # the [FrameLog] packet times
		if Time.get_ticks_usec() - start > DISPATCH_BUDGET_USEC:
			break
	q = q.slice(n)
	_client.queue = q


## NetworkManager.onGameMessage
func _dispatch(id: int, data: PackedByteArray) -> void:
	_logPacket("in", id, data)
	if log_packets and not GC.isLive() and not QUIET_IDS.has(id):
		print("[Net] <onGameMessage> ", id, " ", PacketId.getMessageName(id))
	for handler in _handlers:
		if handler.onGameMessage(id, data):
			return
	unhandled[id] = unhandled.get(id, 0) + 1


## packet id -> count of messages no handler took (porting aid: what the server sends that the client ignores)
var unhandled: Dictionary = {}


func _on_connected(is_success: bool) -> void:
	_isConnected = is_success
	connected.emit(is_success)
	if _connectCallback.is_valid():
		var cb := _connectCallback
		_connectCallback = Callable()
		cb.call(is_success)


## NetworkConnector.onDisconnected: the reconnect popup (PopupManager.showPopupDisconnected) unless the game asked for
## this disconnect; right after the app came back from the background: reconnect without asking
func _on_disconnected() -> void:
	_isConnected = false
	_loginSuccess = false
	for handler in _handlers:
		handler.onDisconnect()
	disconnected.emit()
	var showPopup := _hasPopupDisconnected
	_hasPopupDisconnected = true
	if Time.get_ticks_msec() - _timeShowGameFromBackground < RESUME_RECONNECT_MS:
		reconnect()
		return
	if showPopup:
		PopupManager.showPopupDisconnected()


func _logPacket(dir: String, id: int, data: PackedByteArray) -> void:
	if _packetLog:
		_packetLog.store_line("%d %s %d %s %s" % [Time.get_ticks_msec(), dir, id, PacketId.getMessageName(id), data.hex_encode()])
		_packetLog.flush()

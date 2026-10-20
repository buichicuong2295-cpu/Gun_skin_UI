## Net (autoload) — ported from NetworkConnector.js + NetworkManager.js
## Owns the GsnClient, dispatches packets to registered RootNetworkHandler modules.
## Packets are drained within a per-frame time budget so a burst never stalls rendering.
extends Node

signal connected(is_success: bool)
signal disconnected()

const DISPATCH_BUDGET_USEC := 6000
## Not logged even off-live (too frequent) — NetworkManager.onGameMessage
const QUIET_IDS := [PacketId.INGAME_GET_HORDES, PacketId.INGAME_FIRE, PacketId.INGAME_OPEN_FIRE]

var serverInfo := ServerInfo.new()
var _client := GsnClient.new()
var _handlers: Array[RootNetworkHandler] = []
var _isConnected := false
var _loginSuccess := false
var _connectCallback: Callable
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
	var address := serverInfo.getAddress()
	_connectCallback = callback
	# H5 non-local uses wss (NetworkConnector.connect)
	var ssl := OS.has_feature("web") and not GC.isLocal()
	print("[Net] <CONNECTOR> ", address["ip"], " ", address["port"])
	_loginSuccess = false
	_client.connectTo(str(address["ip"]), int(address["port"]), ssl)


func disconnectServer() -> void:
	_loginSuccess = false
	_client.disconnectNow()


func isConnected() -> bool:
	return _isConnected


func getIsLoggedIn() -> bool:
	return _loginSuccess


func setIsLoggedIn(value: bool) -> void:
	_loginSuccess = value


## NetworkConnector.sendPacket
func sendPacket(request: OutPacket) -> void:
	if not _loginSuccess and request.getCmdId() > PacketId.LOGIN:
		return
	if not _isConnected:
		push_warning("[Net] send while disconnected: %s" % PacketId.getMessageName(request.getCmdId()))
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
		_dispatch(item[0], item[1])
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


func _on_disconnected() -> void:
	_isConnected = false
	_loginSuccess = false
	for handler in _handlers:
		handler.onDisconnect()
	disconnected.emit()


func _logPacket(dir: String, id: int, data: PackedByteArray) -> void:
	if _packetLog:
		_packetLog.store_line("%d %s %d %s %s" % [Time.get_ticks_msec(), dir, id, PacketId.getMessageName(id), data.hex_encode()])
		_packetLog.flush()

## GuildNetworkClient — ported from src/game/guild/network/GuildNetworkClient.js (+ GuildNetworkRequest.js)
## The guild service has its own connection: the game server tells its ip / port (GUILD_REQUEST_SERVICE_INFO), we
## connect (at most MAX_CONNECT_TIME times a session, retrying every RECONNECT_TIME s), then log in with the session
## key (GuildNetworkHandler.sendGuildLoginServiceRequest). Packets received go to GuildNetworkHandler
## (flatbuffer commands first, then protobuf). Polled every frame from the SceneTree.
class_name GuildNetworkClient
extends RefCounted

const MAX_CONNECT_TIME := 5
const RECONNECT_TIME := 7.0

static var _inst: GuildNetworkClient = null

var _tcpClient := GsnClient.new()
var _connectTime := 0
var _isConnected := false
var _connectCallback := Callable()
var _timeShowGameFromBackground := 0.0


static func getInstance() -> GuildNetworkClient:
	if _inst == null:
		_inst = GuildNetworkClient.new()
	return _inst


func _init() -> void:
	_tcpClient.connected.connect(onConnected)
	_tcpClient.disconnected.connect(onDisconnected)
	(Engine.get_main_loop() as SceneTree).process_frame.connect(_poll)
	# NetworkConnector.disconnect also drops the guild connection
	Net.disconnected.connect(func(): disconnect_())


func clearOnLogin() -> void:
	_connectTime = 0
	_timeShowGameFromBackground = 0


func clearQueue() -> void:
	_tcpClient.queue.clear()


func connect_(ip: String, port: int) -> void:
	if _connectTime > MAX_CONNECT_TIME:
		return
	# web: wss except on the local server (the native client uses raw TCP)
	_tcpClient.connectTo(ip, port, OS.has_feature("web") and not GC.isLocal())
	_connectTime += 1


func disconnect_() -> void:
	_tcpClient.disconnectNow()
	_isConnected = false


func onConnected(isSuccess: bool) -> void:
	if isSuccess:
		_isConnected = true
		var btnGuild = GuildManager.getInstance().getGuildIcon()
		if btnGuild and is_instance_valid(btnGuild) and btnGuild.has_method(&"reSyncData"):
			btnGuild.reSyncData()
	if _connectCallback.is_valid():
		var cb := _connectCallback
		_connectCallback = Callable()
		cb.call(isSuccess)


func onDisconnected() -> void:
	_isConnected = false
	if Time.get_ticks_msec() - _timeShowGameFromBackground < 50:
		reconnect()


func setConnectedCallback(callback: Callable) -> void:
	_connectCallback = callback


func isConnected() -> bool:
	return _isConnected


func reconnect() -> void:
	GuildNetworkClient.connectServer()


## ScreenMgr: the game came back from the background
func setTimeEventShow(time: float) -> void:
	_timeShowGameFromBackground = time


func sendPacket(request: OutPacket) -> void:
	if not _isConnected:
		return
	request.putData()
	_tcpClient.send(request)


func sendPacketId(packetId: int) -> void:
	sendPacket(OutPacket.new(packetId))


func getConnectTime() -> int:
	return _connectTime


func _poll() -> void:
	_tcpClient.poll()
	while not _tcpClient.queue.is_empty():
		var item: Array = _tcpClient.queue.pop_front()
		onReceived(item[0], item[1])


func onReceived(id: int, data: PackedByteArray) -> void:
	if not GC.isLive():
		print("[GuildNetwork] <onGameMessage> ", id)
	var handler := GuildNetworkHandler.getInstance()
	if not handler.onServiceResponse(id, data):
		handler.onServiceResponse2(id, data)


## GuildNetworkClient.connectServer: connect to the service the game server gave
static func connectServer() -> void:
	var serviceInfo := GuildManager.getInstance().getServiceInfo()
	if serviceInfo.is_empty():
		return
	var connector := GuildNetworkClient.getInstance()
	connector.setConnectedCallback(GuildNetworkClient._onConnectedStatic)
	connector.connect_(str(serviceInfo["ip"]), int(serviceInfo["port"]))


static func _onConnectedStatic(isSuccess: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if isSuccess:
		GuildManager.getInstance().setIsAvailable(true)
		GuildNetworkHandler.getInstance().sendGuildLoginServiceRequest(GuildNetworkClient.onHandshakeTimeout)
		EventBus.dispatchCustomEvent(GuildConstants.EVENT_KEY.GUILD_CONNECTED)
	else:
		GuildManager.getInstance().setIsAvailable(false)
		tree.create_timer(RECONNECT_TIME).timeout.connect(GuildNetworkClient.connectServer)


## no login answer: give up after MAX_CONNECT_TIME tries, else reconnect after 7 s
static func onHandshakeTimeout() -> void:
	if GuildNetworkClient.getInstance().getConnectTime() > MAX_CONNECT_TIME:
		GuildManager.getInstance().setIsAvailable(false)
		return
	(Engine.get_main_loop() as SceneTree).create_timer(7.0).timeout.connect(GuildNetworkClient.onTimeoutConnect)


static func onTimeoutConnect() -> void:
	GuildNetworkClient.getInstance().disconnect_()
	(Engine.get_main_loop() as SceneTree).create_timer(0.005).timeout.connect(GuildNetworkClient.connectServer)

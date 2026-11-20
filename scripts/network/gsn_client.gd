## GsnClient — ported from fr.GsnClient (GsnClient.js for H5; native is C++ TCP).
## Native: raw TCP stream, framed by PacketHeader. Web: WebSocket ws(s)://host:port/websocket, 1 message = 1 packet.
## Call poll() every frame; received packets are queued and drained by the owner.
class_name GsnClient
extends RefCounted

signal connected(is_success: bool)
signal disconnected()

enum State { CLOSED, CONNECTING, OPEN }

const CONNECT_TIMEOUT_MS := 10000

var _state: State = State.CLOSED
var _use_ws: bool = OS.has_feature("web")
var _tcp: StreamPeerTCP = null
var _ws: WebSocketPeer = null
var _rx := PackedByteArray()
var _connect_start_ms: int = 0
var _host := ""
var _port := 0
var _is_ssl := false

## Received packet bodies (header stripped, inflated): Array of [cmd_id, body]
var queue: Array = []


func connectTo(host: String, port: int, is_ssl: bool = false) -> void:
	if _state == State.CONNECTING:
		push_warning("GsnClient: connect already in progress")
		return
	if _state == State.OPEN:
		disconnectNow()
	_host = host
	_port = port
	_is_ssl = is_ssl
	_rx.clear()
	queue.clear()
	_connect_start_ms = Time.get_ticks_msec()
	_state = State.CONNECTING
	var err := OK
	if _use_ws:
		_ws = WebSocketPeer.new()
		_ws.inbound_buffer_size = 1 << 22
		_ws.outbound_buffer_size = 1 << 20
		err = _ws.connect_to_url("%s://%s:%d/websocket" % ["wss" if is_ssl else "ws", host, port])
	else:
		_tcp = StreamPeerTCP.new()
		err = _tcp.connect_to_host(host, port)
	if err != OK:
		push_warning("GsnClient: connect error %d to %s:%d" % [err, host, port])
		_state = State.CLOSED
		connected.emit(false)


func disconnectNow() -> void:
	if _ws:
		_ws.close()
		_ws = null
	if _tcp:
		_tcp.disconnect_from_host()
		_tcp = null
	var was := _state
	_state = State.CLOSED
	if was == State.OPEN:
		disconnected.emit()


func isConnected() -> bool:
	return _state == State.OPEN


func send(packet: OutPacket) -> void:
	if _state != State.OPEN:
		push_error("GsnClient: need connect to server before send packet!")
		return
	var data := packet.getData()
	if _use_ws:
		_ws.send(data, WebSocketPeer.WRITE_MODE_BINARY)
	else:
		_tcp.put_data(data)


func poll() -> void:
	if _state == State.CLOSED:
		return
	if _use_ws:
		_poll_ws()
	else:
		_poll_tcp()


func _poll_tcp() -> void:
	_tcp.poll()
	var st := _tcp.get_status()
	match st:
		StreamPeerTCP.STATUS_CONNECTING:
			if Time.get_ticks_msec() - _connect_start_ms > CONNECT_TIMEOUT_MS:
				_fail_connect()
			return
		StreamPeerTCP.STATUS_CONNECTED:
			if _state == State.CONNECTING:
				_tcp.set_no_delay(true)
				_state = State.OPEN
				connected.emit(true)
			var avail := _tcp.get_available_bytes()
			if avail > 0:
				var res := _tcp.get_partial_data(avail)
				if res[0] == OK:
					_rx.append_array(res[1])
				_drain_stream()
		_:
			if _state == State.CONNECTING:
				_fail_connect()
			else:
				_on_closed()


## TCP framing: cut complete packets out of the stream buffer
func _drain_stream() -> void:
	while true:
		var total := PacketHeader.getValidSize(_rx)
		if total < 0 or _rx.size() < total:
			return
		var packet := _rx.slice(0, total)
		_rx = _rx.slice(total)
		_enqueue(packet)


func _poll_ws() -> void:
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			if Time.get_ticks_msec() - _connect_start_ms > CONNECT_TIMEOUT_MS:
				_fail_connect()
		WebSocketPeer.STATE_OPEN:
			if _state == State.CONNECTING:
				_state = State.OPEN
				connected.emit(true)
			while _ws.get_available_packet_count() > 0:
				_enqueue(_ws.get_packet())
		WebSocketPeer.STATE_CLOSED:
			if _state == State.CONNECTING:
				_fail_connect()
			else:
				_on_closed()


func _enqueue(packet: PackedByteArray) -> void:
	var body := PacketHeader.getData(packet)
	if body.size() < 4:
		push_warning("GsnClient: dropped short packet (%d bytes)" % body.size())
		return
	queue.append([PacketHeader.getCmdIdFromData(body), body])


func _fail_connect() -> void:
	_tcp = null
	_ws = null
	_state = State.CLOSED
	connected.emit(false)


func _on_closed() -> void:
	_tcp = null
	_ws = null
	_state = State.CLOSED
	disconnected.emit()


## ICA Skin QA: explicit local transport, never uses ICA endpoints.
func connectPrototype(url: String, cookie: String) -> void:
	if _state == State.OPEN:
		disconnectNow()
	_use_ws = true
	_rx.clear()
	queue.clear()
	_connect_start_ms = Time.get_ticks_msec()
	_state = State.CONNECTING
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 22
	_ws.outbound_buffer_size = 1 << 20
	if not cookie.is_empty() and not OS.has_feature("web"):
		var origin := url.replace("wss://", "https://").replace("ws://", "http://").trim_suffix("/prototype-socket")
		_ws.handshake_headers = PackedStringArray(["Cookie: " + cookie, "Origin: " + origin])
	var err := _ws.connect_to_url(url)
	if err != OK:
		_state = State.CLOSED
		connected.emit(false)

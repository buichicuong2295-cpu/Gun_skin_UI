## RootNetworkHandler — ported from src/network/RootNetworkHandler.js
## Module handlers extend this and override onGameMessage(id, data) -> bool (true = handled).
class_name RootNetworkHandler
extends RefCounted

const REQUEST_TIMEOUT_MS := 10000  # GAME_CONFIG.REQUEST_TIMEOUT

var _delegates: Array = []
var _timeouts: Dictionary = {}  # cmd id -> SceneTreeTimer
var _cmdFlag: Dictionary = {}


## @override
func onGameMessage(_id: int, _data: PackedByteArray) -> bool:
	return false


## @override
func onDisconnect() -> void:
	pass


func resetCmd(cmd_id: int) -> void:
	_cmdFlag[cmd_id] = false


func onSendCmd(cmd_id: int) -> void:
	_cmdFlag[cmd_id] = true


func canSendCmd(cmd_id: int) -> bool:
	return not _cmdFlag.get(cmd_id, false)


func addDelegate(delegate: Object) -> void:
	_delegates.append(delegate)


func removeDelegate(delegate: Object) -> void:
	_delegates.erase(delegate)


func getDelegates() -> Array:
	return _delegates


## Call `method` on every delegate that has it (replaces JS callDelegates switch)
func callDelegates(method: StringName, response: Variant) -> void:
	for d in _delegates.duplicate():
		if is_instance_valid(d) and d.has_method(method):
			d.call(method, response)


func addTimeout(id: int, callback: Callable, milliseconds: int = REQUEST_TIMEOUT_MS) -> void:
	if not callback.is_valid():
		return
	removeTimeout(id)
	var timer := (Engine.get_main_loop() as SceneTree).create_timer(milliseconds / 1000.0)
	_timeouts[id] = timer
	timer.timeout.connect(func():
		if _timeouts.get(id) == timer:
			_timeouts.erase(id)
			callback.call())


func removeTimeout(id: int) -> void:
	_timeouts.erase(id)


func sendPacket(request: OutPacket) -> void:
	Net.sendPacket(request)


func sendPacketId(id: int) -> void:
	Net.sendPacketId(id)


## RootNetworkHandler.sendProtobuf
func sendProtobuf(id: int, buffer: PackedByteArray = PackedByteArray()) -> void:
	if buffer.is_empty():
		Net.sendPacketId(id)
	else:
		Net.sendPacket(_RawRequest.new(id, buffer, true))


## RootNetworkHandler.sendFlat
func sendFlat(id: int, bytes: PackedByteArray = PackedByteArray()) -> void:
	if bytes.is_empty():
		Net.sendPacketId(id)
	else:
		Net.sendPacket(_RawRequest.new(id, bytes, false))


## FlatBufferRequest / ProtoBufRequest
class _RawRequest extends OutPacket:
	var _bytes: PackedByteArray
	var _with_len: bool

	func _init(id: int, bytes: PackedByteArray, with_len: bool) -> void:
		super(id)
		_bytes = bytes
		_with_len = with_len

	func writeData() -> void:
		if _with_len:
			putProtobuf(_bytes)
		else:
			putBytes(_bytes)

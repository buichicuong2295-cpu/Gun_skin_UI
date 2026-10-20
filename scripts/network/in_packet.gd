## InPacket — ported from fr.InPacket (GsnClient.js) + NetworkResponse (src/network/NetworkProtocol.js)
## Subclass and override readData(), same as JS NetworkResponse. Bytes are signed like JS Int8Array.
class_name InPacket
extends RefCounted

var _data := PackedByteArray()
var _pos: int = 0
var _length: int = 0
var _controllerId: int = 0
var _cmdId: int = 0
var _error: int = 0


func _init(data: PackedByteArray = PackedByteArray()) -> void:
	if not data.is_empty():
		setData(data)


func setData(data: PackedByteArray) -> void:
	_data = data
	_pos = 0
	_length = data.size()
	_controllerId = parseByte()
	_cmdId = getShort()
	_error = parseByte()
	readData()


## @override
func readData() -> void:
	pass


func getCmdId() -> int:
	return _cmdId


func getControllerId() -> int:
	return _controllerId


func getError() -> int:
	return _error


func hasRemaining(n_bytes: int) -> bool:
	return _pos + n_bytes <= _length


func _check(n: int) -> bool:
	if _pos + n > _length:
		push_error("InPacket cmd %d: IndexOutOfBounds pos=%d need=%d len=%d" % [_cmdId, _pos, n, _length])
		return false
	return true


func parseByte() -> int:
	if not _check(1):
		return 0
	var b: int = _data[_pos]
	_pos += 1
	return b - 256 if b >= 128 else b


func getByte() -> int:
	return parseByte()


func getUnsignedByte() -> int:
	return parseByte() & 0xFF


func getBool() -> bool:
	return parseByte() > 0


func getBytes(size: int) -> PackedByteArray:
	if not _check(size):
		return PackedByteArray()
	var out := _data.slice(_pos, _pos + size)
	_pos += size
	return out


func getShort() -> int:
	if not _check(2):
		return 0
	var v := (_data[_pos] << 8) | _data[_pos + 1]
	_pos += 2
	return v - 0x10000 if v >= 0x8000 else v


func getUnsignedShort() -> int:
	if not _check(2):
		return 0
	var v := (_data[_pos] << 8) | _data[_pos + 1]
	_pos += 2
	return v


func getInt() -> int:
	if not _check(4):
		return 0
	var v := (_data[_pos] << 24) | (_data[_pos + 1] << 16) | (_data[_pos + 2] << 8) | _data[_pos + 3]
	_pos += 4
	return v - 0x100000000 if v >= 0x80000000 else v


func getIntOptional(default_value: int = 0) -> int:
	return getInt() if hasRemaining(4) else default_value


## NetworkResponse.getLong reads a double (server sends long as double)
func getLong() -> float:
	return getDouble()


func getDouble() -> float:
	if not _check(8):
		return 0.0
	var tmp := StreamPeerBuffer.new()
	tmp.big_endian = true
	tmp.data_array = _data.slice(_pos, _pos + 8)
	_pos += 8
	return tmp.get_double()


func getCharArray() -> PackedByteArray:
	return getBytes(getUnsignedShort())


func getString() -> String:
	return getCharArray().get_string_from_utf8()


func readDoubleArray(size: int) -> Array[float]:
	var res: Array[float] = []
	for i in size:
		res.append(getDouble())
	return res


## FlatBufferResponse payload: [len:int32 LE][bytes]
func getFlatBuffer() -> PackedByteArray:
	var size := getUnsignedByte() | (getUnsignedByte() << 8) | (getUnsignedByte() << 16) | (getUnsignedByte() << 24)
	return getBytes(size)

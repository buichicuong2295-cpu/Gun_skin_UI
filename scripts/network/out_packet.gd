## OutPacket — ported from fr.OutPacket (GsnClient.js) + NetworkRequest (src/network/NetworkProtocol.js)
## Subclass and override getId()/writeData(), same as JS NetworkRequest.
class_name OutPacket
extends RefCounted

const INDEX_SIZE_PACKET := 1

var _controllerId: int = 1
var _cmdId: int = 0
var _buf := StreamPeerBuffer.new()
var _isPackedHeader := false


func _init(cmd_id: int = -1) -> void:
	_buf.big_endian = true
	setCmdId(getId() if cmd_id < 0 else cmd_id)


static func createWithId(id: int) -> OutPacket:
	return OutPacket.new(id)


## @override
func getId() -> int:
	return 0


## @override
func writeData() -> void:
	pass


func setCmdId(cmd_id: int) -> void:
	_cmdId = cmd_id


func getCmdId() -> int:
	return _cmdId


func setControllerId(controller_id: int) -> void:
	_controllerId = controller_id


func reset() -> void:
	_buf.clear()
	_isPackedHeader = false


## NetworkRequest.putData
func putData() -> void:
	packHeader()
	writeData()
	updateSize()


func packHeader() -> void:
	if _isPackedHeader:
		return
	_isPackedHeader = true
	putByte(PacketHeader.genHeader(false, false))
	putUnsignedShort(0)  # size placeholder, see updateSize
	putByte(_controllerId)
	putShort(_cmdId)


func updateSize() -> void:
	var length := _buf.data_array.size() - 3
	var pos := _buf.get_position()
	_buf.seek(INDEX_SIZE_PACKET)
	_buf.put_u16(length & 0xFFFF)
	_buf.seek(pos)


func getData() -> PackedByteArray:
	return _buf.data_array


func putByte(b: int) -> OutPacket:
	_buf.put_u8(b & 0xFF)
	return self


func putBool(v: bool) -> OutPacket:
	return putByte(1 if v else 0)


func putBytes(bytes: PackedByteArray) -> OutPacket:
	_buf.put_data(bytes)
	return self


func putByteArray(bytes: PackedByteArray) -> OutPacket:
	putShort(bytes.size())
	return putBytes(bytes)


func putShort(v: int) -> OutPacket:
	_buf.put_u16(v & 0xFFFF)
	return self


func putUnsignedShort(v: int) -> OutPacket:
	_buf.put_u16(v & 0xFFFF)
	return self


func putInt(v: int) -> OutPacket:
	_buf.put_u32(v & 0xFFFFFFFF)
	return self


## NetworkRequest.putLong writes a double (server reads long as double)
func putLong(v: float) -> OutPacket:
	return putDouble(v)


func putDouble(v: float) -> OutPacket:
	_buf.put_double(v)
	return self


func putString(s: String) -> OutPacket:
	return putByteArray(s.to_utf8_buffer())


## ProtoBufRequest payload: [len:int32 BE][bytes]
func putProtobuf(bytes: PackedByteArray) -> OutPacket:
	putInt(bytes.size())
	return putBytes(bytes)

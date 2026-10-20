## PacketHeader — ported from PacketHeaderAnalyze (frameworks/cocos2d-html5/extensions/baseframework/GsnClient.js)
## Packet = [header:1][size:2 | 4 if big][body]; body = [controllerId:1][cmdId:2][error:1][payload] (big-endian)
class_name PacketHeader
extends RefCounted

const BIT_IS_BINARY_INDEX := 7
const BIT_IS_ENCRYPT_INDEX := 6
const BIT_IS_COMPRESS_INDEX := 5
const BIT_IS_BLUE_BOXED_INDEX := 4
const BIT_IS_BIG_SIZE_INDEX := 3
const BIT_HAS_ORIGIN_SIZE := 2
const BYTE_PACKET_SIZE_INDEX := 1
const BIG_HEADER_SIZE := 5
const NORMAL_HEADER_SIZE := 3


static func getBit(input: int, index: int) -> bool:
	return (input & (1 << index)) != 0


static func setBit(input: int, index: int, has_bit: bool) -> int:
	return input | (1 << index) if has_bit else input & ~(1 << index)


static func genHeader(big_size: bool, compress: bool) -> int:
	var header := 0
	header = setBit(header, BIT_IS_BINARY_INDEX, true)
	header = setBit(header, BIT_IS_ENCRYPT_INDEX, false)
	header = setBit(header, BIT_IS_COMPRESS_INDEX, compress)
	header = setBit(header, BIT_IS_BLUE_BOXED_INDEX, true)
	header = setBit(header, BIT_IS_BIG_SIZE_INDEX, big_size)
	return header


static func isBigSize(data: PackedByteArray) -> bool:
	return getBit(data[0], BIT_IS_BIG_SIZE_INDEX)


static func isCompress(data: PackedByteArray) -> bool:
	return getBit(data[0], BIT_IS_COMPRESS_INDEX)


static func hasOriginSize(data: PackedByteArray) -> bool:
	return getBit(data[0], BIT_HAS_ORIGIN_SIZE)


static func getDataSize(data: PackedByteArray) -> int:
	if isBigSize(data):
		return (data[1] << 24) | (data[2] << 16) | (data[3] << 8) | data[4]
	return (data[1] << 8) | data[2]


## Full packet length (header + body) if enough bytes are buffered, else -1. Used for TCP stream framing.
static func getValidSize(data: PackedByteArray) -> int:
	if data.size() < 1:
		return -1
	if isBigSize(data):
		if data.size() < BIG_HEADER_SIZE:
			return -1
		return getDataSize(data) + BIG_HEADER_SIZE
	if data.size() < NORMAL_HEADER_SIZE:
		return -1
	return getDataSize(data) + NORMAL_HEADER_SIZE


static func getCmdIdFromData(body: PackedByteArray) -> int:
	# signed short at index 1 (after controllerId)
	var v := (body[1] << 8) | body[2]
	return v - 0x10000 if v >= 0x8000 else v


## Strip header and inflate if compressed. Returns the body (starts with controllerId).
static func getData(packet: PackedByteArray) -> PackedByteArray:
	var body := packet.slice(BIG_HEADER_SIZE if isBigSize(packet) else NORMAL_HEADER_SIZE)
	if not isCompress(packet):
		return body
	var out := body.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	if out.is_empty() and hasOriginSize(packet) and body.size() > 4:
		# JS inflates without skipping; native may prefix a 4-byte origin size
		out = body.slice(4).decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	if out.is_empty():
		push_error("PacketHeader: inflate failed, size=%d" % body.size())
	return out

## Parity: OutPacket/InPacket vs original GsnClient.js + NetworkProtocol.js (golden from gen_packet_golden.js)
## Run: godot --headless --path . -s res://tests/parity/test_packet_codec.gd
extends SceneTree

class _Req extends OutPacket:
	func writeData() -> void:
		putByte(-5); putBool(true); putShort(-1234); putUnsignedShort(60000)
		putInt(-123456789); putInt(2147483647); putLong(1234567890123); putDouble(-3.5)
		putString("Cá vàng ✓"); putString("")

class _Res extends InPacket:
	var v: Array = []
	func readData() -> void:
		v = [getByte(), getBool(), getShort(), getUnsignedShort(), getInt(), getInt(), getLong(), getString()]

var _fail := 0

func _check(name: String, got: Variant, want: Variant) -> void:
	if str(got) == str(want):
		print("PASS ", name)
	else:
		_fail += 1
		print("FAIL ", name, "\n  got:  ", got, "\n  want: ", want)

func _initialize() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/parity/packet_golden.json"))
	var r := _Req.new(1007)
	r.putData()
	_check("request bytes", Array(r.getData()), g["request"].map(func(x): return int(x)))

	var body := PackedByteArray(g["response_body"].map(func(x): return int(x)))
	var p := _Res.new(body)
	var got := [p.getControllerId(), p.getCmdId(), p.getError()] + p.v
	# JSON numbers come back as float: turn whole numbers into int, except the getLong value (double by design)
	var want: Array = g["response_values"].map(func(x): return int(x) if x is float and x == roundf(x) else x)
	want[9] = float(want[9])
	_check("response values", got, want)

	# header framing + zlib
	var raw := r.getData()
	_check("framing size", PacketHeader.getValidSize(raw), raw.size())
	_check("cmd from body", PacketHeader.getCmdIdFromData(PacketHeader.getData(raw)), 1007)
	var comp := raw.slice(3).compress(FileAccess.COMPRESSION_DEFLATE)
	var zpkt := PackedByteArray([PacketHeader.genHeader(false, true), comp.size() >> 8, comp.size() & 255]) + comp
	_check("inflate", Array(PacketHeader.getData(zpkt)), Array(raw.slice(3)))

	print("RESULT ", "OK" if _fail == 0 else "%d FAILED" % _fail)
	quit(_fail)

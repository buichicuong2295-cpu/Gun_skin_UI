## In-room quick shop with two fingers: each cell takes its own touch like a ccui.Button, a press buys at once and a
## held finger keeps buying (MedalShopQuickBuyItemUI._scheduleBuyItem every 0.2 s) on both cells at the same time.
## Events go through Input.parse_input_event like the iOS / Android display servers (emulate_mouse_from_touch on: the
## first finger also makes the mouse events, the others only InputEventScreenTouch / Drag), fingers jitter and slide.
## The network is a stub client counting MEDAL_SHOP_BUY_ITEM requests per shop id; it answers BUY_SUCCESS a frame later. Godot 4.7's BaseButton takes the
## other fingers' InputEventScreenTouch itself: nothing in the popup / room / ScrollList may swallow them.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_quick_buy_multitouch.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


class StubClient extends GsnClient:
	var sent: Array = []  # OutPacket
	var answer := true  # the server answers each buy (BUY_SUCCESS) a frame later, like the device

	func send(packet: OutPacket) -> void:
		sent.append(packet)
		if answer and packet is MedalShopModule.BuyMedalShopItemRequest:
			_answer.call_deferred(packet.id, packet.amount)

	func _answer(id: int, amount: int) -> void:
		var p := OutPacket.new(PacketId.MEDAL_SHOP_BUY_ITEM)
		p.putByte(1)
		p.putShort(PacketId.MEDAL_SHOP_BUY_ITEM)
		p.putByte(0)
		p.putByte(MedalShopData.BUY_SUCCESS)
		p.putDouble(90000)
		p.putInt(id)
		p.putDouble(0)
		p.putDouble(50000)
		p.putInt(amount)
		var data := p.getData()
		MedalShopModule.getInstance().onGameMessage(InPacket.new(data).getCmdId(), data)


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


static func _packet(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


func _win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p


## a finger moving (a real finger never stays still: a few px on the phone, more when it slides)
func _drag(index: int, from: Vector2, to: Vector2, steps: int = 4) -> void:
	for i in steps:
		var e := InputEventScreenDrag.new()
		e.index = index
		var a := from.lerp(to, float(i) / steps)
		var b := from.lerp(to, float(i + 1) / steps)
		e.position = _win(b)
		e.relative = _win(b) - _win(a)
		e.velocity = e.relative * 60.0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame


func _touch(index: int, p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = _win(p)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## buy requests sent for a shop id
static func _buys(stub: StubClient, shopId: int) -> int:
	var n := 0
	for s in stub.sent:
		if s is MedalShopModule.BuyMedalShopItemRequest and s.id == shopId:
			n += 1
	return n


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var ID := ItemConstants.ITEM_ID
	var p := _packet(PacketId.MEDAL_SHOP_INFO_NEW)
	var rows := [[30002, ID.TRACKER, 20, ID.MEDAL, 1, 1, 0, 0], [30001, ID.FREEZE, 10, ID.MEDAL, 1, 1, 0, 0],
		[30003, ID.SPEED_UP, 10, ID.MEDAL, 1, 1, 0, 0]]
	p.putShort(rows.size())
	for r in rows:
		for v in r:
			p.putInt(v)
	p.putByte(0)
	var data := p.getData()
	MedalShopModule.getInstance().onGameMessage(InPacket.new(data).getCmdId(), data)
	var stub := StubClient.new()
	var keepClient: GsnClient = Net._client
	var keepLogin: bool = Net._loginSuccess
	var keepConn: bool = Net._isConnected
	Net._client = stub
	Net._loginSuccess = true
	Net._isConnected = true

	# in a room like the game (the room's touch handlers behind the popup), opened from the item bar "+"
	var lobby := LobbyModule.getInstance()
	lobby.myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 20, "medal": 100000.0}
	lobby.cmdReceiveInventory({"simpleItems": [{"itemId": ID.FREEZE, "quantity": 3}]})
	var scene := RoomScene.new()
	await get_tree().process_frame  # the root is busy while the runner sets up
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 1, "level": 20}]
	scene.onZoneInfo(z)
	await get_tree().process_frame
	scene.guiSkillItemList._onBtnQuickBuyClick()
	var quick := MedalShopQuickBuyPopup.getCurrent()
	await get_tree().create_timer(1.0).timeout
	_check("quick shop with 2+ cells", quick != null and quick._cells.size() >= 2)
	if quick == null or quick._cells.size() < 2:
		return _fail
	var a: MedalShopQuickBuyItemUI = quick._cells[0]
	var b: MedalShopQuickBuyItemUI = quick._cells[1]
	var pa := (a.ui("_btnItem") as Control).get_global_rect().get_center()
	var pb := (b.ui("_btnItem") as Control).get_global_rect().get_center()
	var idA: int = a._id
	var idB: int = b._id
	stub.sent.clear()
	# finger 0 on A, then finger 1 on B while A is held
	_touch(0, pa, true)
	await get_tree().process_frame
	_touch(1, pb, true)
	await get_tree().process_frame
	_check("finger 0 buys on A", _buys(stub, idA) == 1)
	_check("finger 1 buys on B too", _buys(stub, idB) == 1)
	await _shot("quick_buy_two_fingers")
	# both held: both keep buying
	await get_tree().create_timer(0.5).timeout
	var heldA := _buys(stub, idA)
	var heldB := _buys(stub, idB)
	print("  held 0.5 s: A %d B %d requests" % [heldA, heldB])
	_check("A keeps buying while held", heldA >= 3)
	_check("B keeps buying while held", heldB >= 3)
	_check("the answers came back (BUY_SUCCESS handled)", quick._medal == 90000)
	# lift finger 1: B stops, A goes on
	_touch(1, pb, false)
	await get_tree().process_frame
	var stopB := _buys(stub, idB)
	await get_tree().create_timer(0.45).timeout
	_check("B stops when its finger is lifted", _buys(stub, idB) == stopB)
	_check("A still held", _buys(stub, idA) > heldA and a._holding)
	_touch(0, pa, false)
	await get_tree().process_frame
	var stopA := _buys(stub, idA)
	await get_tree().create_timer(0.45).timeout
	_check("A stops when finger 0 is lifted", _buys(stub, idA) == stopA and not a._holding and not b._holding)
	# finger 0 slides while finger 1 holds B (the list scrolls under finger 0 like a ccui.ScrollView): only finger 0's
	# cell loses its press, B keeps buying (the ScrollView intercepts one touch, not the other fingers')
	stub.sent.clear()
	_touch(0, pa, true)
	await get_tree().process_frame
	_touch(1, pb, true)
	await get_tree().process_frame
	await _drag(0, pa, pa + Vector2(0, -60))
	var afterSlideB := _buys(stub, idB)
	await get_tree().create_timer(0.5).timeout
	print("  finger 0 slid: A %d (holding %s) B %d -> %d (holding %s)" % [_buys(stub, idA), a._holding, afterSlideB,
		_buys(stub, idB), b._holding])
	_check("finger 0 slides: B (finger 1) keeps buying", b._holding and _buys(stub, idB) > afterSlideB)
	_touch(0, pa + Vector2(0, -60), false)
	_touch(1, pb, false)
	await get_tree().create_timer(0.3).timeout
	# finger 1 jitters on B while finger 0 holds A: both keep buying
	stub.sent.clear()
	_touch(0, pa, true)
	await get_tree().process_frame
	_touch(1, pb, true)
	await _drag(1, pb, pb + Vector2(3, 4))
	await _drag(0, pa, pa + Vector2(-2, 3))
	await get_tree().create_timer(0.5).timeout
	print("  jitter: A %d B %d" % [_buys(stub, idA), _buys(stub, idB)])
	_check("jittering fingers: both keep buying", a._holding and b._holding and _buys(stub, idA) >= 3 and _buys(stub, idB) >= 3)
	_touch(0, pa, false)
	_touch(1, pb, false)
	await get_tree().create_timer(0.3).timeout
	# both fingers down in the same frame (one input flush)
	stub.sent.clear()
	for t in [[0, pa], [1, pb]]:
		var e := InputEventScreenTouch.new()
		e.index = t[0]
		e.pressed = true
		e.position = _win(t[1])
		Input.parse_input_event(e)
	Input.flush_buffered_events()
	await get_tree().process_frame
	print("  same frame: A %d B %d" % [_buys(stub, idA), _buys(stub, idB)])
	_check("same frame: both buy", _buys(stub, idA) == 1 and _buys(stub, idB) == 1)
	_touch(0, pa, false)
	_touch(1, pb, false)
	await get_tree().process_frame
	# the other order: finger 1 first, then finger 0
	stub.sent.clear()
	_touch(1, pb, true)
	await get_tree().process_frame
	_touch(0, pa, true)
	await get_tree().process_frame
	print("  reversed: A %d B %d" % [_buys(stub, idA), _buys(stub, idB)])
	_check("finger 1 first, then finger 0: both buy", _buys(stub, idA) >= 1 and _buys(stub, idB) >= 1)
	_touch(0, pa, false)
	_touch(1, pb, false)
	await get_tree().process_frame
	_check("both released", not a._holding and not b._holding)
	# in the room: finger 0 holds on the sea to fire, finger 1 taps an item icon
	quick.hide_popup()
	await get_tree().create_timer(0.6).timeout
	var icon: ButtonItemSkill = null
	for s in scene.guiSkillItemList.listSkills:
		if is_instance_valid(s) and s.itemId == ID.FREEZE:
			icon = s
	_check("freeze icon in the item bar", icon != null and icon.is_visible_in_tree())
	if icon:
		var taps := [0]
		icon.pressed.connect(func(): taps[0] += 1)
		var sea := Vector2(get_viewport().get_visible_rect().size.x * 0.5, get_viewport().get_visible_rect().size.y * 0.4)
		var pi := icon.get_global_rect().get_center()
		_touch(0, sea, true)
		await get_tree().process_frame
		await _drag(0, sea, sea + Vector2(20, 10))
		_check("finger 0 on the sea: firing", scene._touching)
		_touch(1, pi, true)
		await get_tree().process_frame
		_touch(1, pi, false)
		await get_tree().process_frame
		await _shot("room_fire_and_tap_icon")
		print("  fire + icon tap: taps %d touching %s" % [taps[0], scene._touching])
		_check("finger 1 taps the item icon while finger 0 fires", taps[0] == 1)
		_check("finger 0 still firing", scene._touching)
		_touch(0, sea + Vector2(20, 10), false)
		await get_tree().process_frame
	Net._client = keepClient
	Net._loginSuccess = keepLogin
	Net._isConnected = keepConn
	scene.queue_free()
	return _fail

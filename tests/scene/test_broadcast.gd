## Broadcast offline: BROADCAST (1021 ByteBuffer) and INGAME_BROADCAST (1053 proto, membershipLevel) parsed into the
## BroadcastManager queue; BroadcastLayer runs each on the widget of the member rank (BroadcastWidget1/2/3), cuts the
## running bar when the next one is forced (cheat Next Broadcast), scrolls at SPEED / SPEED_MEMBER px/s, and goes idle
## after the scroll + fade out.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_broadcast.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


## 1021: count, interval, size, [action, name, fishType, roomType, reward] (an action other than FISH is 1 byte)
static func _legacy(count: int, interval: int, playerName: String) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.big_endian = true
	out.put_8(0); out.put_16(PacketId.BROADCAST); out.put_8(0)
	out.put_32(count); out.put_32(interval); out.put_16(2)
	out.put_8(BroadcastData.TYPE.SLOT3)
	out.put_8(BroadcastData.TYPE.FISH)
	var nameBytes := playerName.to_utf8_buffer()
	out.put_16(nameBytes.size()); out.put_data(nameBytes)
	out.put_32(RoomConstants.FishType.JACKPOT); out.put_32(RoomConstants.ROOM_TYPE.VIP_GOLD); out.put_double(123456)
	return out.data_array


func _txt(w: BroadcastWidget) -> HtmlText:
	return w.ui("_txtBroadcast") as HtmlText


## let the text scroll into the bar for the screenshot (it starts one screen width right of the bar's left edge)
func _scrollIntoView(w: BroadcastWidget) -> void:
	var pnl: Control = w.ui("_pnlBroadcast")
	var t := _txt(w)
	w._moveTween.custom_step((t.position.x - pnl.size.x * 0.3) / w.SPEED)
	await _wait(0.3)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.25, 0.4)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.add_child(bg)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	var bm := BroadcastManager.getInstance()
	var net := BroadcastNetworkManager.getInstance()
	bm._broadcasts.clear()
	# keep the layer from pulling on its own: the test drives it with forceShowNextBroadcast
	bm.broadcast()

	# ---- 1021 legacy packet
	_check("1021 handled", net.onGameMessage(PacketId.BROADCAST, _legacy(2, 9000, "Tester")))
	_check("1021 fish x count, slot action skipped", bm.getQueueSize() == 2 and bm.getInterval() == 9000)
	var legacy: BroadcastData = bm._broadcasts[0]
	var lm := legacy.getMessage()
	print("  1021 msg: ", lm)
	_check("1021 fish message", legacy.getType() == BroadcastData.TYPE.FISH and legacy.getMembershipId() == 0
		and lm.contains("Tester") and lm.contains("123,456") and lm.contains("<font color=#FFFF00 outline=#FF0000,3>"))
	bm._broadcasts.clear()

	# ---- 1053 proto packet
	var FT := RoomConstants.FishType
	var MID := MemberShipConstants.MEMBER_ID
	var msg := {"broadcastCount": 1, "broadcastInterval": 9000, "broadcasts": [
		{"action": BroadcastData.TYPE.FISH, "user": "Normal", "fishId": FT.JACKPOT, "roomType": RoomConstants.ROOM_TYPE.DRAGON_PALACE,
			"reward": 5000000, "membershipLevel": 0},
		{"action": BroadcastData.TYPE.SLOT3, "user": "Skipped", "fishId": 1, "roomType": 1, "reward": 1, "membershipLevel": 0},
		{"action": BroadcastData.TYPE.FISH, "user": "ConBang", "fishId": FT.JACKPOT, "roomType": RoomConstants.ROOM_TYPE.VIP_GOLD,
			"reward": 70000000, "membershipLevel": MID.CON_BANG},
		{"action": BroadcastData.TYPE.FISH, "user": "ThanLong", "fishId": FT.JACKPOT, "roomType": RoomConstants.ROOM_TYPE.VIP_PLATINUM,
			"reward": 600000000, "membershipLevel": MID.THAN_LONG},
	]}
	_check("1053 handled", net.onGameMessage(ProtoCmd.INGAME_BROADCAST, _proto(ProtoCmd.INGAME_BROADCAST, "ingame.ResponseIngameBroadcast", msg)))
	_check("1053 fish only, interval", bm.getQueueSize() == 3 and bm.getInterval() == 9000)
	var ids: Array = bm._broadcasts.map(func(b): return b.getMembershipId())
	_check("1053 membership ids", ids == [0, MID.CON_BANG, MID.THAN_LONG])
	_check("widget types", BroadcastData.getWidgetType(0) == BroadcastData.WIDGET.NORMAL
		and BroadcastData.getWidgetType(MID.CON_BANG) == BroadcastData.WIDGET.CON_BANG
		and BroadcastData.getWidgetType(MID.THAN_LONG) == BroadcastData.WIDGET.THAN_LONG
		and BroadcastData.getWidgetType(MID.THAN_TAI) == BroadcastData.WIDGET.NORMAL)
	var dragon: String = bm._broadcasts[0].getMessage()
	_check("jackpot renamed per room", dragon.contains(Localization.text("fish_name_%d" % FT.JACKPOT_DRAGON).to_upper()))

	# ---- layer
	_check("no layer: force fails", not bm.forceShowNextBroadcast())
	var layer := BroadcastLayer.new()
	scene.add_child(layer)
	await get_tree().process_frame
	_check("layer registered, idle", bm.getBroadcastLayer() == layer and layer.getActiveWidget() == null)

	# normal widget
	_check("force next", bm.forceShowNextBroadcast() and bm.getQueueSize() == 2)
	var w1 := layer.getActiveWidget()
	_check("normal widget", w1 != null and w1.widgetType == BroadcastData.WIDGET.NORMAL and w1.visible
		and w1.SPEED == BroadcastData.SPEED and w1.get_parent() == layer.ui("_nodeBroadcast"))
	var winW := GameUtils.getWinSize(layer).x
	_check("starts one screen right", is_equal_approx(_txt(w1).position.x, winW))
	var x0 := _txt(w1).position.x
	await _wait(1.0)
	var moved := x0 - _txt(w1).position.x
	print("  normal moved %.1f px in 1s" % moved)
	_check("normal speed ~205 px/s", absf(moved - BroadcastData.SPEED) < 30)
	_check("faded in", is_equal_approx(w1.modulate.a, 1.0))
	await _scrollIntoView(w1)
	await _shot("broadcast_widget1")

	# Con Bang: cuts the normal bar
	_check("force next (con bang)", bm.forceShowNextBroadcast())
	var w2 := layer.getActiveWidget()
	_check("con bang widget, old bar cut", w2 != null and w2 != w1 and w2.widgetType == BroadcastData.WIDGET.CON_BANG
		and w2.visible and not w1.visible and not w1.isShowing())
	_check("con bang slower, name coloured", w2.SPEED == BroadcastData.SPEED_MEMBER
		and _txt(w2).getString().contains("<font color=#A0E9ED outline=#000000,2>ConBang</font>"))
	x0 = _txt(w2).position.x
	await _wait(1.0)
	moved = x0 - _txt(w2).position.x
	print("  member moved %.1f px in 1s" % moved)
	_check("member speed ~137 px/s", absf(moved - BroadcastData.SPEED_MEMBER) < 25)
	await _scrollIntoView(w2)
	await _shot("broadcast_widget2")

	# Than Long
	_check("force next (than long)", bm.forceShowNextBroadcast() and bm.getQueueSize() == 0)
	var w3 := layer.getActiveWidget()
	_check("than long widget", w3 != null and w3.widgetType == BroadcastData.WIDGET.THAN_LONG and not w2.visible
		and _txt(w3).getString().contains("<font color=#FFFFFF outline=#000000,2>ThanLong</font>"))
	await _scrollIntoView(w3)
	await _shot("broadcast_widget3")
	_check("empty queue: force fails", not bm.forceShowNextBroadcast())

	# scroll done -> fade out -> idle
	w3._moveTween.custom_step(1000.0)
	await _wait(0.4)
	_check("done: hidden, layer idle", not w3.visible and layer.getActiveWidget() == null)

	# widgets are reused, plain messages run on the normal bar
	bm.broadcast_msg("plain <font color=#FF00FF>message</font>")
	_check("broadcast_msg on normal widget (reused)", layer.getActiveWidget() == w1 and w1.visible
		and _txt(w1).getPlainString() == "plain message")
	var slot := BroadcastData.new()
	slot.initTypeSlot3("Bob", 5000000)
	print("  slot3 msg: ", slot.getMessage())
	_check("slot3 converted to html", slot.getMessage().contains("<font") and not slot.getMessage().contains("<stroke")
		and slot.getMessage().contains("Bob"))
	layer.broadcast(slot)
	_check("slot3 on normal widget", layer.getActiveWidget() == w1 and _txt(w1).getPlainString().contains("Bob"))
	await _scrollIntoView(w1)
	await _shot("broadcast_slot3")

	# turningPos: Cocos y up
	var node: Control = layer.ui("_nodeBroadcast")
	var p0 := node.position
	layer.turningPos(0, 25)
	_check("turningPos", node.position == p0 + Vector2(0, -25))

	layer.broadcast(BroadcastData.new(""))
	_check("empty data keeps the running bar", layer.getActiveWidget() == w1)

	scene.queue_free()
	await get_tree().process_frame
	_check("layer unregistered", bm.getBroadcastLayer() == null)
	return _fail

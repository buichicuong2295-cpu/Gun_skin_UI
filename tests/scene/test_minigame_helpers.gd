## Offline test of the shared helpers ported for the mini-games (StrUtils, GameUtils, ActionUtils, InteractAni,
## GuiSystemToast, BroadcastLayer / BroadcastNetworkManager).
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_minigame_helpers.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func run() -> int:
	# cc.formatStr
	_check("formatStr %s", StrUtils.formatStr("a %s b %s", ["x", 12]) == "a x b 12")
	_check("formatStr %d", StrUtils.formatStr("n=%d", [5.0]) == "n=5")
	_check("formatStr extra arg", StrUtils.formatStr("a", ["b"]) == "a    b")

	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child.call_deferred(screen)  # the runner is still inside root's _ready
	await get_tree().process_frame
	get_tree().current_scene = screen

	# coordinates
	var child := Control.new()
	screen.add_child(child)
	child.size = Vector2(100, 50)
	child.pivot_offset = Vector2(50, 25)
	child.position = Vector2(100, 200)
	var win := GameUtils.getWinSize(screen)
	var wp := GameUtils.getWorldPosition(child)
	_check("getWorldPosition", wp.is_equal_approx(Vector2(150, win.y - 225)))
	_check("toLocal(toWorld)", GameUtils.toLocal(screen, GameUtils.toWorld(screen, Vector2(10, 20))).is_equal_approx(Vector2(10, win.y - 20)))

	# collectItems: 3 coins fly from the centre to the top-left, onFinish once
	var done := [0, 0]
	ActionUtils.collectItems(screen, "", GameUtils.getAnimFrames(ItemConstants.ITEM_ID.GOLD), 3,
		Vector2(320, 568), Vector2(50, win.y - 50), func(): done[1] += 1, 0.5, null, Vector2(50, 50),
		func(): done[0] += 1)
	await get_tree().process_frame
	var items := screen.get_children().filter(func(c): return c is Sprite2D)
	_check("collectItems spawns 3", items.size() == 3)
	_check("collectItems texture", items.size() > 0 and (items[0] as Sprite2D).texture != null)
	await _wait(0.9)
	_check("collectItems onFinish once", done[0] == 1)
	_check("collectItems item callbacks", done[1] == 3)
	await _wait(0.3)
	_check("collectItems cleaned up", screen.get_children().filter(func(c): return c is Sprite2D).is_empty())

	# animEarnItem: "+1.5K" text with the gold icon, removed after ~1 s
	var txt := GameUtils.animEarnItem(ItemConstants.ITEM_ID.GOLD, 1500, screen, Vector2(320, 568), 0, 0, 4, false)
	_check("animEarnItem text", txt != null and txt.getString().begins_with("+"))
	await _wait(1.2)
	_check("animEarnItem removed", not is_instance_valid(txt))

	# InteractAni.createEffectReceivedGold
	var gold := InteractAni.createEffectReceivedGold(screen, 2000, Vector2(320, 600))
	_check("receivedGold text", gold != null and gold.getString() == "+2,000")
	await _wait(1.0)
	_check("receivedGold removed", not is_instance_valid(gold) or not gold.is_inside_tree())  # back in labelGoldPlusPool

	# system toast + queue
	GuiSystemToast.showSystemToast("hello")
	GuiSystemToast.showSystemToast("second")
	await get_tree().process_frame
	var toast := GuiSystemToast.getInstance()
	_check("toast shown", toast.get_parent() == screen and (toast.ui("labelInfo") as Label).text == "hello")
	await _wait(2.0)
	_check("toast queue -> second", toast.get_parent() == screen and (toast.ui("labelInfo") as Label).text == "second")
	GuiSystemToast.hideSystemAllToast()
	_check("toast hidden", toast.get_parent() == null)

	# broadcast: packet -> manager queue -> layer scrolls the message
	var layer := BroadcastLayer.new()
	screen.add_child(layer)
	var out := StreamPeerBuffer.new()
	out.big_endian = true
	out.put_8(0); out.put_16(PacketId.BROADCAST); out.put_8(0)  # header: controller, cmd, error
	out.put_32(1); out.put_32(0); out.put_16(1)                 # count, interval, size
	out.put_8(BroadcastData.TYPE.FISH)
	var nameBytes := "Tester".to_utf8_buffer()
	out.put_16(nameBytes.size()); out.put_data(nameBytes)
	out.put_32(RoomConstants.FishType.JACKPOT); out.put_32(RoomConstants.ROOM_TYPE.VIP_GOLD); out.put_double(123456)  # getLong reads a double
	BroadcastNetworkManager.getInstance().onGameMessage(PacketId.BROADCAST, out.data_array)
	await _wait(0.3)
	var widget := layer.getActiveWidget()
	var label: HtmlText = widget.ui("_txtBroadcast") if widget else null
	_check("broadcast visible", widget != null and widget.visible)
	print("  msg: ", label.getPlainString() if label else "")
	_check("broadcast message", label != null and label.getPlainString().contains("Tester") and label.getPlainString().contains("123,456"))
	var slot := BroadcastData.new()
	slot.initTypeSlot3("Bob", 5000000)
	layer.broadcast(slot)
	_check("broadcast slot3 rich", label != null and label.getPlainString().contains("Bob"))

	screen.queue_free()
	return _fail

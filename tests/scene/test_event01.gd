## Event01 (accumulated top-up) offline: binary ACCUMULATE_INFO -> AccumulatePayModule data, the GuiAccumulatePay
## popup (6 pay milestones: claimed, claimable, in progress, pending), the claim button sends the claim request.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event01.gd [shot_dir]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const IID := ItemConstants.ITEM_ID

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


static func _packet(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


func _send(p: OutPacket) -> bool:
	var data := p.getData()
	return AccumulatePayModule.getInstance().onGameMessage(InPacket.new(data).getCmdId(), data)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var module := AccumulatePayModule.getInstance()
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# milestone (pay), status (2 claimed, 1 claimable, 0 not yet), gifts [itemId, type, amount]
	var milestones := [
		[20000.0, 2, [[IID.GOLD, 0, 50000], [IID.GEM, 0, 20]]],
		[50000.0, 1, [[IID.GOLD, 0, 150000], [IID.BUFF_25, 0, 2], [IID.GEM, 0, 50]]],
		[100000.0, 0, [[IID.GOLD, 0, 400000], [IID.BOMB_5, 0, 3], [IID.EVENT_HUD, 0, 1]]],
		[200000.0, 0, [[IID.GOLD, 0, 1000000], [IID.GEM, 0, 200], [IID.EVENT_RAINBOW, 0, 1], [IID.MEDAL, 0, 500]]],
		[500000.0, 0, [[IID.GOLD, 0, 3000000], [IID.EVENT_SUN, 0, 1]]],
		[1000000.0, 0, [[IID.GOLD, 0, 8000000], [IID.GEM, 0, 1000]]]]
	var now := int(SystemModule.getInstance().getTimeServer() / 1000.0)
	var p := _packet(PacketId.ACCUMULATE_INFO_RESPONSE)
	p.putByte(milestones.size())
	for m in milestones:
		p.putDouble(m[0])
		p.putByte(m[1])
		p.putByte(m[2].size())
		for g in m[2]:
			p.putInt(g[0])
			p.putByte(g[1])
			p.putInt(g[2])
	p.putDouble(70000.0)  # payValue
	p.putByte(2)  # nMilestone
	p.putByte(0)  # equip
	p.putInt(now - 3600)
	p.putInt(now + 3 * 86400)
	p.putByte(2)  # items' expired time (hours)
	p.putInt(IID.EVENT_HUD)
	p.putInt(7 * 24)
	p.putInt(IID.EVENT_RAINBOW)
	p.putInt(3 * 24)
	p.putByte(0)  # theme
	_check("info handled", _send(p))
	var data := module.getData()
	_check("data: 6 milestones, paid 70000", data != null and data.nMilestoneSize == 6 and data.payValue == 70000.0
		and data.milestoneList[1].giftSize == 3)
	_check("red dot (milestone 2 claimable)", module.haveReddot())
	_check("HUD item expires in 7 days", module.getTimeConst(IID.EVENT_HUD) == 7)

	module.checkAndShowEvt01Popup()
	await get_tree().create_timer(1.0).timeout
	var popup := scene.get_node_or_null("PopupEvt01") as GuiAccumulatePay
	_check("popup shown", popup != null)
	if popup == null:
		return _fail
	var slots := popup._list.get_items().map(func(c): return c.get_child(0))
	_check("6 slots", slots.size() == 6)
	if slots.size() == 6:
		_check("slot 1 claimed", slots[0].spriteReceived.visible and not slots[0].btnReceive.visible)
		_check("slot 2 claimable", slots[1].btnReceive.visible and not slots[1].btnReceive.disabled)
		_check("slot 3 in progress (bar)", slots[2].btnReceive.disabled and slots[2].progressBarprogress.visible)
		_check("slot 4 pending", slots[3].btnReceive.disabled and not slots[3].progressBarprogress.visible)
		_check("4 gifts on slot 4", slots[3].listGift.size() == 4)
	_check("remaining time shown", popup.labelRemainTime.text != "")
	await _shot("event01_popup")
	if TapProbe.enabled():
		await TapProbe.run(self, popup, "event01")
		return _fail

	# the claim button (real tap) sends the claim request of slot 2
	var sent := []
	var onSent := func(id: int): sent.append(id)
	Net.packet_requested.connect(onSent)
	if slots.size() == 6:
		await _tap(slots[1].btnReceive.get_global_rect().get_center())
	Net.packet_requested.disconnect(onSent)
	_check("claim: request sent, button disabled", sent.has(PacketId.ACCUMULATE_CLAIM) and slots[1].btnReceive.disabled)

	# hold a gift: the VIP hint
	if slots.size() == 6:
		var gift: AccumulateGiftSlot = slots[2].listGift[2]
		var at: Vector2 = gift.imageBgr.get_global_rect().get_center()
		await _mouse(at, true)
		await get_tree().create_timer(0.4).timeout
		_check("hold a gift: VIP hint", popup._node_hint != null)
		await _shot("event01_hint")
		await _mouse(at, false)
		_check("release: hint gone", popup._node_hint == null)
	return _fail


func _mouse(p: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = get_tree().root.get_final_transform() * p
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _tap(p: Vector2) -> void:
	await _mouse(p, true)
	await _mouse(p, false)

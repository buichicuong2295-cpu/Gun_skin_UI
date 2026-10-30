## Event25 (consecutive top-up) offline: FlatBuffers INFO / CLAIM packets -> Event25Data (first locked paid day
## becomes Purchase), Event25Layer (day rows, free / paid frames, claim / buy buttons, bonus %, time left),
## claim (row turns Claimed, reward layer), gift hint, lobby icon.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event25.gd [shot_dir]
extends Node

const TapProbe = preload("res://tests/tools/tap_probe.gd")

const IID := ItemConstants.ITEM_ID
const ST := Event25Data.MS_STATUS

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


static func _flat(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := FlatBuf.encode("event25." + type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return Event25Manager.getInstance().getNetworkHandler().onGameMessage(cmd, _flat(cmd, type, msg))


static func _gift(id: int, amount: float) -> Dictionary:
	return {"itemId": id, "amount": amount}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var data := Event25Data.getInstance()
	var now := int(SystemModule.getInstance().getTimeServer() / 1000.0)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO: day 1 free claimed, day 2 paid unlocked, day 3.. paid locked ──
	var milestones := [{"id": 1, "status": ST.Claimed, "gifts": [_gift(IID.GOLD, 50000)], "bonusPercent": 150, "day": 1, "rewardType": 0}]
	for d in range(2, 8):
		milestones.append({"id": d, "status": ST.Unlocked if d == 2 else ST.Locked,
			"gifts": [_gift(IID.GOLD, 100000 * d), _gift(IID.GEM, 10 * d), _gift(IID.MEDAL, 100 * d)],
			"bonusPercent": 200 + d * 10, "day": d, "rewardType": 1})
	_check("info handled", _send(PacketId.EVENT25_INFO, "ResponseEvent25Info", {"timeEnd": now + 86400 * 3,
		"milestones": milestones, "isTodayFinished": false, "priceMin": 20000.0}))
	_check("info", data.isEnabled() and data.isAvailable() and data.getMilestones().size() == 7)
	_check("first locked paid -> purchase", data.getMilestone(3).isPurchase() and data.getMilestone(4).getStatus() == ST.Locked)
	_check("reddot (day 2 claimable)", data.hasReddot())
	_check("lobby icon", EventItem.create(EventConstant.EVENT_ID.EVENT_25) is Event25Layer.Item)

	# ── layer ──
	var layer := Event25Manager.getInstance().showLayer(Callable(), false) as Event25Layer
	await get_tree().create_timer(1.0).timeout
	_check("layer rows", layer != null and layer._slots.size() == 7)
	if layer == null:
		return 1
	var day2: Event25Layer.Slot = layer.getMilesWidgetByID(2)
	_check("day 2: claim button", day2.ui("button_receive").visible)
	_check("day 1: received", layer.getMilesWidgetByID(1).ui("image_received").visible)
	_check("day 3: buy + highlight", layer.getMilesWidgetByID(3).ui("img_highLight").visible)
	_check("bonus %", (layer.ui("label_bonus_percentage") as Label).text == "%d%%" % data.getAvgBonusPercentage())
	await _shot("event25_layer")
	if TapProbe.enabled():
		await TapProbe.run(self, layer, "event25")
		return _fail

	# ── gift hint ──
	EventBus.dispatchCustomEvent(CustomEvent.EVENT25_SHOW_HINT, {"pos": GameUtils.getWorldPosition(day2), "itemID": IID.GEM})
	await get_tree().create_timer(0.5).timeout
	_check("hint", is_instance_valid(layer._nodeHint))
	await _shot("event25_hint")
	EventBus.dispatchCustomEvent(CustomEvent.EVENT25_REMOVE_HINT)

	# ── claim day 2 ──
	_send(PacketId.EVENT25_CLAIM, "ResponseEvent25ClaimMS", {"msReceivedIds": [2], "rewards": [_gift(IID.GOLD, 200000), _gift(IID.GEM, 20)]})
	_check("claimed", data.getMilestone(2).isClaimed() and not data.hasReddot())
	await get_tree().create_timer(1.4).timeout
	_check("claimed: received stamp", day2.ui("image_received").visible)
	await _shot("event25_claimed")
	layer.queue_free()
	await get_tree().process_frame
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1

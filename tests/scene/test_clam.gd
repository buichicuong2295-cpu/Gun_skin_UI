## Clams offline: DAILY_REWARD_GET-like clam list -> medal shop items tab starts with MedalShopClamSlot (waiting / opening
## countdown / ready + red dot), CLAIM_CLAM with gifts -> ClamOpenEffect over the shop, the slot moves to the next clam.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_clam.gd [shot_dir]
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


static func _packet(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


## readClamInfoList + readClamRewards: [id, serverState (1 open, 2 cooldown), claimTime]
static func _putClams(p: OutPacket, clams: Array) -> void:
	p.putByte(clams.size())
	for c in clams:
		p.putInt(c[0])
		p.putByte(c[1])
		p.putInt(c[2])
		p.putInt(3600 * 4)


static func _putRewards(p: OutPacket, clams: Array) -> void:
	p.putByte(clams.size())
	for c in clams:
		p.putInt(c[0])
		p.putInt(1000)
		p.putInt(50000)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var info := LobbyModule.getInstance().getMyUserInfo()
	info["level"] = 20
	info["gold"] = 1000.0
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var d := DailyModuleData.getInstance()
	var now := int(SystemModule.getInstance().getTimeServer() / 1000.0)
	# clam 9003 opening (2 h left), the others disabled
	var list := [DailyModuleData.ClamInfo.new(9001, 0, 3600, 0), DailyModuleData.ClamInfo.new(9003, now + 7200, 14400, 1)]
	list[1].setState(DailyModuleData.CLAM_OPENING)
	list[0].setState(DailyModuleData.CLAM_DISABLE)
	list[1].setRangeReward(1000, 50000)
	d.setClamInfoList(list)
	d.setClamBonus(10)
	d.setClamGiftId(ItemConstants.ITEM_ID.GOLD)
	_check("clam to show = the opening one", d.getClamToShow().getId() == 9003)

	var shop := MedalShopModule.getInstance().showMedalShop(-1, MedalShopData.Tab.ITEMS)
	await get_tree().create_timer(0.8).timeout
	var slot: MedalShopClamSlot = shop._itemsTab.getClamSlot()
	_check("clam slot first in the items tab", slot != null and slot.getClamId() == 9003 \
		and shop._itemsTab._scroll.get_item_count() >= 1 and slot.get_parent() == shop._itemsTab._scroll.get_items()[0])
	_check("opening: countdown, no red dot", slot._status == DailyModuleData.CLAM_OPENING and slot.ui("_bgTimer").visible \
		and slot.ui("_txtOpening").visible and not slot.ui("_reddot").visible \
		and (slot.ui("_txtTimer") as Label).text != "")
	slot._onButtonInfoClicked()
	await get_tree().process_frame
	_check("info panel with the reward range", slot.ui("_imgPanelInfo").visible and slot._txtInfo.get_child_count() == 3)  # range, level, VIP lines
	await _shot("clam_opening")
	slot._onButtonInfoClicked()
	# time up -> ready
	slot._remainTimeCooldown = 0.05
	await get_tree().create_timer(0.3).timeout
	_check("ready: touch to open + red dot", slot._status == DailyModuleData.CLAM_READY_TO_CLAIM and slot.ui("_reddot").visible \
		and slot.ui("_txtTouchToOpen").visible and not slot.ui("_txtTimeDuration").visible and slot.hasRedDot())
	await _shot("clam_ready")
	# CLAIM_CLAM: next clam 9004 waiting, gifts gold 33000
	DailyModule.getInstance()._idClamClaim = 9003
	var c := _packet(PacketId.DAILY_CLAIM_CLAM)
	c.putByte(1)
	_putClams(c, [[9004, 1, 0], [9005, 1, 0]])
	c.putByte(1)
	c.putInt(ItemConstants.ITEM_ID.GOLD)
	c.putInt(33000)
	_putRewards(c, [[9004], [9005]])
	c.putDouble(10)
	DailyModule.getInstance().onGameMessage(PacketId.DAILY_CLAIM_CLAM, c.getData())  # returns false like the JS switch
	await get_tree().create_timer(0.1).timeout
	var eff := shop.get_children().filter(func(n): return n is ClamOpenEffect)
	_check("clam opens over the shop", eff.size() == 1 and eff[0]._nodeGifts.size() == 1)
	await get_tree().create_timer(1.4).timeout
	await _shot("clam_open")
	_check("lucky bonus split", eff.size() == 1 and is_instance_valid(eff[0]) \
		and eff[0]._nodeGifts[0].getTxtAmount().text.contains("+"))
	_check("slot moved to the next clam (waiting)", slot.getClamId() == 9005 and slot._status == DailyModuleData.CLAM_WAITING_START \
		and slot.ui("_txtTimeDuration").visible)
	await get_tree().create_timer(2.5).timeout
	_check("effect done, gifts fly", eff.size() == 1 and not is_instance_valid(eff[0]))
	await _shot("clam_after")
	return _fail

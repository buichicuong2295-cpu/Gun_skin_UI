## Lucky star offline: LUCKY_STAR_INFO (quest waiting) -> manager + icon + quest popup (fish, gun, gifts); START /
## RESULT progress -> icon; LUCKY_STAR_NEXT (locked, cool down, unlock cost) -> popup locked; UNLOCK -> playable;
## completed -> finish popup (claim); failed -> fail popup (next asked).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_lucky_star.gd [shot_dir]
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


static func _pk(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


func _send(p: OutPacket, cmd: int) -> bool:
	return LuckyStarNetworkHandler.getInstance().onGameMessage(cmd, p.getData())


func _info(progress: int, started: bool, expire: int) -> OutPacket:
	var p := _pk(PacketId.LUCKY_STAR_INFO)
	p.putInt(RoomConstants.FishType.FISH_GA)
	p.putInt(5000)
	p.putInt(progress)
	p.putInt(10)
	p.putBool(started)
	p.putInt(600)
	p.putInt(expire)
	p.putByte(2)
	p.putInt(ItemConstants.ITEM_ID.GOLD)
	p.putInt(500000)
	p.putInt(ItemConstants.ITEM_ID.GEM)
	p.putInt(20)
	p.putInt(5)
	p.putDouble(100000000)
	return p


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	LobbyModule.getInstance().getMyUserInfo()["userId"] = 999008
	LobbyModule.getInstance().getMyUserInfo()["ticket"] = 100.0
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var m := LuckyStarManager.getInstance()
	var now := int(SystemModule.getInstance().getTimeServer() / 1000.0)
	_check("info handled", _send(_info(0, false, 0), PacketId.LUCKY_STAR_INFO))
	var info := m.getLuckyStarInfo()
	_check("quest waiting", info != null and info.getStatus() == LuckyStarConstants.STATUS_WAITING \
		and info.getListGift().size() == 2 and info.getGunPower() == 5000)
	var icon := LuckyStarIcon.create()
	scene.add_child(icon)
	icon.position = Vector2(40, 300)
	var popup := m.showLuckyStarPopup() as LuckyStarPopup
	await get_tree().create_timer(0.8).timeout
	_check("popup: 2 gifts, refresh shown", popup != null and popup.getRewardNodes().size() == 4 and popup.ui("_btnRefresh").visible \
		and popup.gunPower == 5000)
	await _shot("lucky_star_popup")
	popup.hide_popup()
	await get_tree().create_timer(0.5).timeout
	# started, progress 3/10
	var st := _pk(PacketId.LUCKY_STAR_START)
	st.putByte(1)
	st.putInt(now + 300)
	_send(st, PacketId.LUCKY_STAR_START)
	var res := _pk(PacketId.LUCKY_STAR_RESULT)
	res.putByte(2)
	res.putInt(3)
	res.putInt(10)
	res.putInt(now + 300)
	_send(res, PacketId.LUCKY_STAR_RESULT)
	icon.updateInfo()
	await get_tree().create_timer(0.3).timeout
	_check("in progress 3/10 on the icon", info.getStatus() == LuckyStarConstants.STATUS_IN_PROGRESS \
		and (icon.ui("_txtNumFish") as Label).text == "3/10" and icon._counting)
	await _shot("lucky_star_icon")
	# next quest locked
	var nx := _pk(PacketId.LUCKY_STAR_NEXT)
	nx.putInt(RoomConstants.FishType.FISH_GA)
	nx.putInt(10000)
	nx.putInt(15)
	nx.putInt(900)
	nx.putInt(now + 7200)
	nx.putInt(30)
	nx.putByte(1)
	nx.putInt(ItemConstants.ITEM_ID.GOLD)
	nx.putInt(900000)
	nx.putInt(5)
	_send(nx, PacketId.LUCKY_STAR_NEXT)
	_check("next: current cleared", m.getLuckyStarInfo() == null and m.getLuckyStarNextInfo() != null)
	popup = m.showLuckyStarPopup() as LuckyStarPopup
	await get_tree().create_timer(0.8).timeout
	_check("popup locked: cool down + unlock price", not popup.isActive and popup._labelCooldown != null \
		and popup._textPrice != null and not popup.ui("_btnRefresh").visible)
	await _shot("lucky_star_locked")
	var ul := _pk(PacketId.LUCKY_STAR_UNLOCK)
	ul.putByte(1)
	ul.putInt(now + 900)
	_send(ul, PacketId.LUCKY_STAR_UNLOCK)
	await get_tree().create_timer(0.3).timeout
	_check("unlocked: playable", m.getLuckyStarInfo() != null and popup.isActive and not popup._textPrice.visible)
	for c in scene.get_children():
		if c is PopupBehavior:
			c.queue_free()
	await get_tree().create_timer(0.3).timeout
	# completed -> finish popup
	_send(_info(10, true, now + 100), PacketId.LUCKY_STAR_INFO)
	await get_tree().create_timer(0.6).timeout
	var fin := scene.get_node_or_null(LuckyStarManager.FINISH_NAME) as LuckyStarFinishPopup
	_check("finish popup", fin != null)
	await _shot("lucky_star_finish")
	await get_tree().create_timer(4.0).timeout
	_check("finish popup gone", not is_instance_valid(fin))
	# failed -> fail popup
	_send(_info(4, true, now - 10), PacketId.LUCKY_STAR_INFO)
	await get_tree().create_timer(0.6).timeout
	var fl := scene.get_node_or_null(LuckyStarManager.FAIL_NAME) as LuckyStarFailPopup
	_check("fail popup, quest ended", fl != null and m.getLuckyStarInfo().getStatus() == LuckyStarConstants.STATUS_END)
	await _shot("lucky_star_fail")
	return _fail

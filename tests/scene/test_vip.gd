## VIP offline: PROFILE_VIP_INFO_PROTO -> VipData (packs, benefits sorted, gifts, recommend), benefit sums, coupons;
## VipPopup (tabs, benefits, gifts of the selected type, prev / next, info text), VIP_CLAIM_DAILY_GIFT, VipUnlockPopup,
## the streak popup's VipDailyGiftBox.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_vip.gd [shot_dir]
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


static func _packet(cmd: int, body: PackedByteArray) -> PackedByteArray:
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


static func _gifts(type: int, items: Array) -> Dictionary:
	return {"rewardType": type, "gifts": items.map(func(p): return {"itemId": p[0], "amount": p[1]})}


static func _pack(group: int, price: float, bonus: int, expire: float) -> Dictionary:
	var gold := ItemConstants.ITEM_ID.GOLD
	var gem := ItemConstants.ITEM_ID.GEM
	return {"group": group, "price": price, "bonus": bonus, "day": 30, "expireTime": expire,
		"benefits": [{"benefitType": VipConstants.BENEFIT_QUEST_BONUS, "benefitValue": 10 * group},
			{"benefitType": VipConstants.BENEFIT_SUPER_MODE_BOOSTER, "benefitValue": 5 * group},
			{"benefitType": VipConstants.BENEFIT_AVATAR_FRAME, "benefitValue": 30},
			{"benefitType": VipConstants.BENEFIT_SHELL_BONUS, "benefitValue": 20},
			{"benefitType": VipConstants.BENEFIT_DAILY_BONUS, "benefitValue": 1},
			{"benefitType": VipConstants.BENEFIT_PAYMENT_BONUS, "benefitValue": 15}],
		"dailyGifts": [_gifts(VipConstants.GIFT_GOLD, [[gold, 50000 * group]]), _gifts(VipConstants.GIFT_DIAMOND, [[gem, 20 * group]]),
			_gifts(VipConstants.GIFT_ITEM, [[gold, 10000], [gem, 5], [ItemConstants.ITEM_ID.MEDAL, 30]])],
		"instantGifts": [_gifts(VipConstants.GIFT_GOLD, [[gold, 1000000 * group]]), _gifts(VipConstants.GIFT_DIAMOND, [[gem, 300 * group]]),
			_gifts(VipConstants.GIFT_ITEM, [[gold, 200000], [gem, 50]])]}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	LobbyModule.getInstance().getMyUserInfo()["userId"] = 999007
	LobbyModule.getInstance().getMyUserInfo()["gold"] = 5000000.0
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var now := Time.get_unix_time_from_system()
	var info := {"recommend": 0, "selectedGiftType": VipConstants.GIFT_GOLD, "canClaimDaily": true, "canExtend": true,
		"useVipCoupon": false, "vipInfos": [_pack(1, 50000, 10, now + 5 * 86400), _pack(2, 100000, 20, 0), _pack(3, 200000, 30, 0)]}
	var h := VipNetworkHandler.getInstance()
	var body := Proto.encode("vip.ResponseVipInfo", info)
	_check("VIP info handled", h.onGameMessage(ProtoCmd.PROFILE_VIP_INFO_PROTO, _packet(ProtoCmd.PROFILE_VIP_INFO_PROTO, body)))
	var d := VipData.getInstance()
	_check("packs, recommend NONE -> DIAMOND", d.getPacks().size() == 3 and d.getRecommendType() == VipConstants.TYPE_DIAMOND)
	_check("gold active only", d.hasVip() and d.hasVipType(VipConstants.TYPE_GOLD) and not d.hasVipType(VipConstants.TYPE_PLATINUM) \
		and d.getPackShowFeature().getType() == VipConstants.TYPE_GOLD)
	_check("benefits sorted", d.getPack(1).getBenefits()[0].getType() == VipConstants.BENEFIT_SUPER_MODE_BOOSTER)
	_check("super mode booster 5 (active gold)", is_equal_approx(d.getVipBenefitBonusValue(VipConstants.BENEFIT_SUPER_MODE_BOOSTER), 5))
	_check("daily gifts available (gold pack)", d.getDailyGiftsAvailable().size() == 3 \
		and d.getPack(1).getCurrentDailyGiftsNumber() == 50000.0)
	_check("total gifts", d.getPack(1).getCurrentTotalGifts() == 50000.0 * 30 + 1000000.0)
	# popup
	var popup := VipManager.getInstance().showPopup(VipConstants.TYPE_PLATINUM) as VipPopup
	await get_tree().create_timer(0.8).timeout
	_check("popup, 3 tabs, platinum", popup != null and popup.getButtons().size() == 3 and popup._currentType == VipConstants.TYPE_PLATINUM)
	_check("benefits without daily / rooms", popup.getBenefitIcons().size() == 5)
	await _shot("vip_popup")
	popup._onBtnNextClicked()
	await get_tree().create_timer(0.5).timeout
	_check("next gift type: diamonds", d.getSelectedGiftType() == VipConstants.GIFT_DIAMOND)
	popup._onBtnVipClicked(VipConstants.TYPE_GOLD)
	await get_tree().create_timer(0.5).timeout
	_check("gold tab", popup._currentType == VipConstants.TYPE_GOLD)
	await _shot("vip_popup_gold")
	popup.showTip(VipConstants.TYPE_GOLD, VipConstants.BENEFIT_QUEST_BONUS, -1, popup.getBenefitIcons()[1].global_position)
	await get_tree().create_timer(0.4).timeout
	_check("tip shown", popup._tip.visible)
	await _shot("vip_popup_tip")
	popup.hide_popup()
	await get_tree().create_timer(0.6).timeout
	# unlock popup
	var unlock := VipManager.getInstance().showPopupUnlock(VipConstants.TYPE_PLATINUM,
		[ItemGiftData.create(ItemConstants.ITEM_ID.GOLD, 2000000), ItemGiftData.create(ItemConstants.ITEM_ID.GEM, 600)]) as VipUnlockPopup
	await get_tree().create_timer(0.6).timeout
	_check("unlock popup: 2 gifts", unlock != null and unlock.getGiftIcons().size() == 2)
	await _shot("vip_unlock")
	unlock._onPopupClosed()
	await get_tree().create_timer(1.2).timeout
	_check("unlock closed", not is_instance_valid(unlock))
	# the streak popup's VIP box
	var box := VipDailyGiftBox.new(VipDailyGiftBox_holder(scene))
	await get_tree().create_timer(0.3).timeout
	_check("gift box: 3 icons, 3 gift types, claim on", box.getIcons().size() == 3 and box.getGiftBox().getGiftNodes().size() == 3 \
		and box._claimEnabled)
	await _shot("vip_daily_box")
	var claim := OutPacket.new(PacketId.VIP_CLAIM_DAILY_GIFT)
	claim.putByte(1)
	claim.putShort(PacketId.VIP_CLAIM_DAILY_GIFT)
	claim.putByte(0)
	claim.putByte(1)
	claim.putByte(1)
	claim.putInt(ItemConstants.ITEM_ID.GOLD)
	claim.putInt(50000)
	h.onGameMessage(PacketId.VIP_CLAIM_DAILY_GIFT, claim.getData())
	await get_tree().create_timer(0.3).timeout
	_check("claimed: countdown", not d.canClaimDailyGifts() and not box._claimEnabled and box.n("_imgTimeBox").visible)
	# VIP room kick: buy popup counting down
	var bp := VipBuyPopup.showPopup()
	bp.setRoomType(RoomConstants.ROOM_TYPE["VIP_PLATINUM"])
	bp.setExpireState(TimeUtil.now() + 125)
	await get_tree().create_timer(0.6).timeout
	var msg = bp.ui("_txtMessage")
	var msgText: String = msg.text if msg is Label else str(msg.get("_innerString"))
	_check("buy popup: kick countdown", bp.is_processing() and not bp.ui("_imgVip_1").visible 		and msgText.find(VipBuyPopup.getTimeLeftString(125)) >= 0)
	await _shot("vip_buy_kick")
	return _fail


## a standalone VipDailyGiftBox layout (the streak popup holds the same nested instance)
func VipDailyGiftBox_holder(parent: Control) -> Control:
	var root := (load(Ccs.VipDailyGiftBox) as PackedScene).instantiate() as Control
	parent.add_child(root)
	root.position = Vector2(320, 900)
	return root

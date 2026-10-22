## Membership offline: MEMBER_SHIP_INFO (card 2 of 5, points, benefits) -> data + card infos; in the lobby the
## membership tag opens the main popup (benefit rows, point bar + next card), leveling popup (card line, swipe),
## tutorial, extend popup (lobby checkPopupSecondVN at the end of the month), UPGRADE -> congrat, RESET with
## vouchers -> reset popup, VOUCHERS_LIST -> take vouchers popup, TRIAL -> trial (congrat) popup, coming soon /
## not available popups. Screenshots of each.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_member_ship.gd [shot_dir]
extends Node

const CB := ProtoEnum.membership.CardBenefit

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


static func _proto(cmd: int, body: PackedByteArray) -> PackedByteArray:
	var b := PackedByteArray([1, cmd >> 8, cmd & 255, 0])
	var n := PackedByteArray()
	n.resize(4)
	n.encode_s32(0, body.size())
	return b + n + body


static func _binary(cmd: int, ints: Array) -> PackedByteArray:
	var b := PackedByteArray([1, cmd >> 8, cmd & 255, 0])
	for v in ints:
		b.append_array(PackedByteArray([(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]))
	return b


func _cardInfos() -> Array:
	var all := [
		{"id": CB.Cost, "value": 1}, {"id": CB.RefreshQuest, "value": 2}, {"id": CB.BuffEventToken, "value": 5},
		{"id": CB.Energy, "value": 20}, {"id": CB.BuyEnergy, "value": 2}, {"id": CB.GuildContrib, "value": 2},
		{"id": CB.GuildScore, "value": 5}, {"id": CB.Freeze, "value": 3}, {"id": CB.GuildImmutable, "value": 1},
		{"id": CB.BuffGoldLogin, "value": 10}, {"id": CB.StreakKeep, "value": 3}, {"id": CB.BuffGoldSupport, "value": 10},
		{"id": CB.HowToPay, "value": 0}]
	var points := [100, 500, 1000, 3000, 10000]
	var out := []
	for lv in range(1, 6):
		var benefits := []
		for i in all.size():
			if i < 4 + lv * 2:  # higher cards have more benefits
				var b: Dictionary = all[i].duplicate()
				if b["id"] == CB.GuildImmutable and lv < 3:
					continue
				benefits.append(b)
		out.append({"level": lv, "point": points[lv - 1], "benefits": benefits})
	return out


func _info(level: int, active: bool) -> PackedByteArray:
	var now := Time.get_unix_time_from_system()
	return _proto(ProtoCmd.MEMBER_SHIP_INFO, Proto.encode("membership.ResponseMembershipInfo", {
		"currentCardLevel": level, "expireTime": now + (30 * 86400 if active else -3600), "cost": 20000,
		"ratingTime": now + 10 * 86400, "currentPoint": 300, "relegationPoint": 500, "promotionPoint": 1000,
		"promotionPointInt": 1000, "expirePoint": 50, "cardInfos": _cardInfos()}))


func _closeAll(lobby: Node) -> void:
	for c in lobby.get_children():
		if c is PopupBehavior:
			c.queue_free()
	await get_tree().process_frame


func _find(lobby: Node, n: String) -> Node:
	return lobby.get_node_or_null(n)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 786000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 120
	lm.getData()["timesEnterMenu"] = 1
	var m := MemberShipModule.getInstance()
	var data := MemberShipData.getInstance()
	m.onDisconnect()
	_check("not available before info", not data.isAvailable() and not m.isActive())
	_check("info handled", m.onGameMessage(ProtoCmd.MEMBER_SHIP_INFO, _info(2, true)))
	_check("data: level 2 active", data.isAvailable() and data.getCurrentLevel() == 2 and m.isActive() and data.getRealCurrentLevel() == 2)
	_check("data: points", data.getCurrentPoint() == 300 and data.getRelegationPoint() == 500 and data.getPromotionPoint() == 1000 and data.getExpirePoint() == 50)
	_check("5 card infos (+ map saga benefit)", data.getInfos().size() == 5 and data.getMaxCardLevel() == 5 \
		and data.getMemberShipCardInfo(1).getBenefitValue(CB.MapSaga) == 1)
	_check("guild: card info benefit value", data.getMemberShipCardInfo(3).getBenefitValue(CB.GuildImmutable) == 1 \
		and data.getMemberShipCardInfo(1).getBenefitValue(CB.GuildImmutable) == 0 and data.getMemberShipCardInfo(9) == null)
	_check("buff2 of the active card", data.getCurrentBenefitBuff2(CB.GuildScore) == 5 and data.getCurrentBenefitBuff(CB.BuffGoldLogin) == 0)
	var tb := data.getMemberShipCardInfo(5).getTotalBenefits()
	_check("total benefits sorted (map saga, cost first, how to pay last)", tb[0].getID() == CB.MapSaga and tb[1].getID() == CB.Cost and tb[tb.size() - 1].getID() == CB.HowToPay)
	_check("level by point", data.getLevelByPoint(300) == 1 and data.getLevelByPoint(1000) == 3 and data.getLevelByPoint(50) == 0)
	_check("price to pay: 200 points * 20000", is_equal_approx(data.getPriceNeedToPay(), 200 * 20000.0))
	_check("level trigger", m.getUserMembershipLevelTrigger() == 2)
	_check("JS name MemberShipNetworkHandler (shop _callIf)", MemberShipNetworkHandler.getInstance() == m 		and NotifyUtil.globalClass("MemberShipNetworkHandler") != null)

	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.2).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	await _closeAll(lobby)
	# the membership tag
	var info := lobby.find_child("_extendInfo", true, false) as UserNodeInfo
	var tag: UserNodeInfo.Tag = info.getIconByTag(UserNodeInfo.Tag.TYPE.MEMBER_SHIP) if info else null
	_check("membership tag", tag != null)
	if tag:
		tag._onTouched()
	await get_tree().create_timer(0.6).timeout
	var popup := _find(lobby, "MemberShipPopup") as MemberShipPopup
	_check("tag opens the main popup", popup != null and m.getPopup() == popup)
	if popup:
		_check("main popup: benefit rows of card 2", popup.getBenefitMilestones().size() == data.getMemberShipCardInfo(2).getBenefits().size())
		var pm := popup.getPaymentMilestone()
		_check("point bar with the next card (3)", pm != null and pm.getCard() != null and pm.getCard().getCardId() == 3)
		_check("note text", popup.getTextNote() != null and popup.getTextNote().getPlainString() != "")
		await _shot("member_ship_popup")
		popup._onBtnInfoClicked()
		await get_tree().create_timer(0.8).timeout
		var lv := _find(lobby, "MemberShipLevelingPopup") as MemberShipLevelingPopup
		_check("leveling popup: 5 cards, current 2", lv != null and lv.getCardPanel().getCards().size() == 5 and lv.getCardPanel().getCurrentCardId() == 2)
		if lv:
			_check("leveling benefits of card 2", lv.getBenefits().size() == data.getMemberShipCardInfo(2).getBenefits().size())
			await _shot("member_ship_leveling")
			lv.getCardPanel().moveNext()
			await get_tree().create_timer(0.8).timeout
			_check("swipe next: card 3", lv.getCardPanel().getCurrentCardId() == 3 and lv.getBenefits().size() == data.getMemberShipCardInfo(3).getBenefits().size())
			await _shot("member_ship_leveling_3")
			lv.queue_free()
		popup._onBtnHelpClicked()
		await get_tree().create_timer(0.6).timeout
		var tut := _find(lobby, "MemberShipTutorialPopup")
		_check("tutorial popup", tut != null)
		await _shot("member_ship_tutorial")
		if tut:
			tut.queue_free()
		await get_tree().process_frame
	await _closeAll(lobby)
	# the extend popup
	var ext := MemberShipExtendPopup.showPopup(false)
	await get_tree().create_timer(0.6).timeout
	_check("extend popup", ext != null and (ext.ui("_nodeNext") as Control).visible and (ext.ui("_nodePrevious") as Control).visible)
	await _shot("member_ship_extend")
	await _closeAll(lobby)
	# the lobby's second popups: the extend popup in the last 10 days of the month, twice a day
	var key := Time.get_date_string_from_system() + str(lm.getMyUserInfo()["userId"])
	UserData.setNumberFromKey(key, 0)
	var now := Time.get_datetime_dict_from_system()
	var endOfMonth: bool = MemberShipModule._daysInMonth(now["year"], now["month"]) - int(now["day"]) <= MemberShipConstants.REMAIN_DAY_TO_NOTIFY_EXTEND
	lobby.checkPopupSecondVN()
	await get_tree().create_timer(0.6).timeout
	_check("checkPopupSecondVN: extend popup at the end of the month only", (_find(lobby, MemberShipExtendPopup.POPUP_NAME) != null) == endOfMonth)
	await _closeAll(lobby)
	if endOfMonth:
		lobby.checkPopupSecondVN()
		await get_tree().create_timer(0.3).timeout
		await _closeAll(lobby)
		_check("third time today: no extend popup", not m.canShowExtendPopup())
	data.setCurrentLevel(5)
	UserData.setNumberFromKey(key, 0)
	_check("level 5: no extend popup", not m.canShowExtendPopup())
	data.setCurrentLevel(2)
	# upgrade -> congrat
	_check("upgrade handled", m.onGameMessage(PacketId.MEMBER_SHIP_UPGRADE, _binary(PacketId.MEMBER_SHIP_UPGRADE, [3, 2])))
	await get_tree().create_timer(0.6).timeout
	var cg := _find(lobby, "MemberShipCongratPopup") as MemberShipCongratPopup
	_check("congrat popup: card 3 + its benefits", cg != null and cg.getCardId() == 3 and cg.getBenefits().size() == data.getMemberShipCardInfo(3).getBenefits().size())
	await _shot("member_ship_congrat")
	if cg:
		cg.hide_popup()
		await get_tree().create_timer(0.8).timeout
		_check("congrat closed -> main popup", _find(lobby, "MemberShipPopup") != null)
	await _closeAll(lobby)
	# reset with vouchers (down)
	var expT := int(Time.get_unix_time_from_system()) + 86400 * 5
	var vouchers := [{"id": 1, "type": 1, "shopType": ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, "price": 50000, "expireTime": expT, "bonusPercentage": 20},
		{"id": 2, "type": 2, "shopType": ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, "price": 100000, "expireTime": expT, "bonusPercentage": 30}]
	_check("reset handled", m.onGameMessage(ProtoCmd.MEMBER_SHIP_RESET, _proto(ProtoCmd.MEMBER_SHIP_RESET,
		Proto.encode("membership.ResponseMembershipReset", {"currentCardId": 1, "previousCardId": 2, "vouchers": vouchers}))))
	await get_tree().create_timer(0.6).timeout
	var rs := _find(lobby, "MemberShipResetPopup") as MemberShipResetPopup
	_check("reset popup: 2 vouchers", rs != null and rs.getVoucherWidgets().size() == 2)
	if rs:
		rs.showVoucherInfo(rs.getVoucherWidgets()[0])
		await get_tree().create_timer(0.5).timeout
	await _shot("member_ship_reset")
	await _closeAll(lobby)
	# reset without vouchers (keep) -> rating (congrat) popup
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_RESET, _proto(ProtoCmd.MEMBER_SHIP_RESET,
		Proto.encode("membership.ResponseMembershipReset", {"currentCardId": 2, "previousCardId": 2})))
	await get_tree().create_timer(0.6).timeout
	_check("reset keep -> rating popup", _find(lobby, "MemberShipRatingPopup") is MemberShipCongratPopup)
	await _shot("member_ship_rating")
	await _closeAll(lobby)
	# take vouchers
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_VOUCHERS_LIST, _proto(ProtoCmd.MEMBER_SHIP_VOUCHERS_LIST,
		Proto.encode("membership.ResponseMembershipVoucherList", {"vouchers": vouchers})))
	await get_tree().create_timer(0.6).timeout
	var tv := _find(lobby, "MemberShipTakeVoucherPopup") as MemberShipTakeVoucherPopup
	_check("take vouchers popup", tv != null and tv.getVoucherWidgets().size() == 2)
	await _shot("member_ship_take_vouchers")
	await _closeAll(lobby)
	# trial
	m.onGameMessage(PacketId.MEMBER_SHIP_TRIAL, _binary(PacketId.MEMBER_SHIP_TRIAL, [1, 3]))
	await get_tree().create_timer(0.6).timeout
	var tr := _find(lobby, "MemberShipTrialPopup") as MemberShipCongratPopup
	_check("trial popup (card 1)", tr != null and tr.getCardId() == 1)
	await _shot("member_ship_trial")
	await _closeAll(lobby)
	# the layouts the module doesn't open itself (MemberShipRatingPopup / MemberShipTrialPopup) + the quest box
	var rp := MemberShipRatingPopup.showPopup(2, MemberShipConstants.RATING.KEEP)
	await get_tree().create_timer(0.6).timeout
	_check("rating layout popup", rp != null and (rp.ui("_imgTitle1") as Control).visible and not (rp.ui("_imgTitle2") as Control).visible)
	await _shot("member_ship_rating_layout")
	await _closeAll(lobby)
	var tp := MemberShipTrialPopup.showPopup(2, 7)
	await get_tree().create_timer(0.6).timeout
	_check("trial layout popup", tp != null and (tp.ui("_txtTime") as Label).text.begins_with("7 "))
	await _shot("member_ship_trial_layout")
	await _closeAll(lobby)
	var box := MemberShipBenefitContainer.create()
	box.position = Vector2(320, 600)
	lobby.add_child(box)
	box.setBenefitID(MemberShipConstants.BENEFIT.REFRESH_QUEST)
	_check("quest benefit box", (box.ui("_txtNote") as Label).text.contains("2"))
	await _shot("member_ship_benefit_box")
	box.queue_free()
	# not available (no card) / coming soon (no info)
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_INFO, _info(1, false))
	_check("expired card", not m.isActive() and data.getRealCurrentLevel() == 0)
	m.showNotAvailablePopup()
	await get_tree().create_timer(0.6).timeout
	_check("not available popup", _find(lobby, "MemberShipNotAvailablePopup") != null)
	await _shot("member_ship_not_available")
	await _closeAll(lobby)
	m.showPopup()
	await get_tree().create_timer(0.6).timeout
	await _shot("member_ship_popup_inactive")
	await _closeAll(lobby)
	data.setIsAvailable(false)
	m.showPopup()
	await get_tree().create_timer(0.6).timeout
	_check("coming soon when not available", _find(lobby, "MemberShipComingSoonPopup") != null and _find(lobby, "MemberShipPopup") == null)
	await _shot("member_ship_coming_soon")
	await _closeAll(lobby)

	m.onDisconnect()
	return _fail

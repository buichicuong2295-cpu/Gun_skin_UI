## Membership offline: MEMBER_SHIP_RANK_INFO (rank Noc Vang of 7, points, benefits; Con Bang (7) ranks below
## Than Long (6)) -> data + rank infos (by rank: next / previous / rank order / max rank); in the lobby the membership
## tag opens the main popup (benefit rows, point bar + next card), leveling popup (card line by rank, swipe),
## tutorial, extend popup (lobby checkPopupSecondVN at the end of the month), RANK_CHANGE up -> congrat (compared by
## rank: Con Bang -> Than Long is up), RANK_RESET with vouchers -> reset popup, down insured -> the insurance copy,
## keep -> rating popup, VOUCHERS_LIST -> take vouchers popup, the Than Long card / spine icon effects, the member
## name effect, coming soon / not available popups. Screenshots of each.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_member_ship.gd [shot_dir]
extends Node

const CB := ProtoEnum.membership.CardBenefit
const MID := MemberShipConstants.MEMBER_ID
## member ids by rank (Con Bang below Than Long)
const RANKED_IDS := [1, 2, 3, 4, 5, 7, 6]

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


func _memberships() -> Array:
	var all := [
		{"id": CB.Cost, "value": 1}, {"id": CB.RefreshQuest, "value": 2}, {"id": CB.BuffEventToken, "value": 5},
		{"id": CB.Energy, "value": 20}, {"id": CB.BuyEnergy, "value": 2}, {"id": CB.GuildContrib, "value": 2},
		{"id": CB.GuildScore, "value": 5}, {"id": CB.Freeze, "value": 3}, {"id": CB.GuildImmutable, "value": 1},
		{"id": CB.BuffGoldLogin, "value": 10}, {"id": CB.StreakKeep, "value": 3}, {"id": CB.BuffGoldSupport, "value": 10},
		{"id": CB.HowToPay, "value": 0}]
	var points := [100, 500, 1000, 3000, 10000, 20000, 50000]
	var out := []
	# sent out of rank order on purpose (setInfos sorts by rank)
	for r in [3, 1, 2, 4, 5, 7, 6]:
		var benefits := []
		for i in all.size():
			if i < 4 + mini(r, 5) * 2:  # higher ranks have more benefits
				var b: Dictionary = all[i].duplicate()
				if b["id"] == CB.GuildImmutable and r < 3:
					continue
				benefits.append(b)
		out.append({"memberId": RANKED_IDS[r - 1], "rank": r, "point": points[r - 1], "benefits": benefits})
	return out


func _info(memberId: int, active: bool) -> PackedByteArray:
	var now := Time.get_unix_time_from_system()
	return _proto(ProtoCmd.MEMBER_SHIP_RANK_INFO, Proto.encode("membership.ResponseMembershipRankInfo", {
		"currentMemberId": memberId, "currentRank": RANKED_IDS.find(memberId) + 1,
		"expireTime": now + (30 * 86400 if active else -3600), "cost": 20000,
		"ratingTime": now + 10 * 86400, "currentPoint": 300, "relegationPoint": 500, "promotionPoint": 1000,
		"promotionPointInt": 1000, "expirePoint": 50, "memberships": _memberships()}))


func _closeAll(lobby: Node) -> void:
	for c in lobby.get_children():
		if c is PopupBehavior:
			c.queue_free()
	await get_tree().process_frame


func _find(lobby: Node, n: String) -> Node:
	return lobby.get_node_or_null(n)


## Ca Ho (8): its icon sits at CA_HO_ICON_ANCHOR of the card (off-centre art), another rank on the same card goes back
## to the layout spot; the popup header shares Noc Vang's art
func _checkCaHoCard() -> void:
	var card := MemberShipCard.create()
	add_child(card)
	await get_tree().process_frame
	var icon := card.ui("_imgIcon") as Control
	var img := card.ui("_imgCard") as Control
	card.setCardInfo(MID.CON_BANG, 6)
	var otherPos := Vector2(UIUtils.getCocosX(icon), UIUtils.getCocosY(icon))
	card.setCardInfo(MID.CA_HO, 3)
	var p := Vector2(UIUtils.getCocosX(icon), UIUtils.getCocosY(icon))
	_check("Ca Ho card: frames, icon at (0.553, 0.511) of the card", (img as TextureRect).texture == ResMgr.getTexture("member_card_small_8.png")
		and p.distance_to(img.size * MemberShipUtils.CA_HO_ICON_ANCHOR) < 0.5)
	card.setCardInfo(MID.CON_BANG, 6)
	_check("back to another rank: the layout spot", Vector2(UIUtils.getCocosX(icon), UIUtils.getCocosY(icon)).distance_to(otherPos) < 0.5)
	_check("Ca Ho popup header = Noc Vang art, profile background 8", MemberShipUtils.getPopupFile(MID.CA_HO) == Res.background_member_ship_popup_2
		and MemberShipUtils.getPopupProfile(MID.CA_HO) == Res.background_profile_popup_member_8)
	card.queue_free()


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
	await _checkCaHoCard()
	_check("not available before info", not data.isAvailable() and not m.isActive())
	_check("rank info handled", m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_INFO, _info(2, true)))
	_check("data: member 2 (rank 2) active", data.isAvailable() and data.getCurrentMemberId() == 2 and data.getCurrentRank() == 2 \
		and m.isActive() and data.getRealCurrentMemberId() == 2)
	_check("data: points (3 / 4 months)", data.getPoint3M() == 300 and data.getPoint4M() == 350 and data.getRelegationPoint() == 500 \
		and data.getPromotionPoint() == 1000 and data.getExpirePoint() == 50)
	var ids := data.getInfos().map(func(c): return c.getMemberId())
	_check("7 ranks sorted by rank (+ map saga benefit)", ids == RANKED_IDS and data.getMaxRankMemberId() == MID.THAN_LONG \
		and data.getMemberShipCardInfo(1).getBenefitValue(CB.MapSaga) == 1)
	_check("by rank: 5 -> Con Bang -> Than Long (top)", data.getNextMemberId(5) == MID.CON_BANG and data.getNextMemberId(MID.CON_BANG) == MID.THAN_LONG \
		and data.getNextMemberId(MID.THAN_LONG) == MID.NOT_AVAILABLE and data.getPreviousMemberId(MID.THAN_LONG) == MID.CON_BANG \
		and data.getPreviousMemberId(1) == MID.NOT_AVAILABLE and data.isMaxRank(MID.THAN_LONG) and not data.isMaxRank(MID.CON_BANG))
	_check("rank order (shown number)", data.getRankOrder(MID.CON_BANG) == 6 and data.getRankOrder(MID.THAN_LONG) == 7 and data.getRankOrder(9) == 0)
	_check("guild: card info benefit value", data.getMemberShipCardInfo(3).getBenefitValue(CB.GuildImmutable) == 1 \
		and data.getMemberShipCardInfo(1).getBenefitValue(CB.GuildImmutable) == 0 and data.getMemberShipCardInfo(9) == null)
	_check("buff2 of the active card", data.getCurrentBenefitBuff2(CB.GuildScore) == 5 and data.getCurrentBenefitBuff(CB.BuffGoldLogin) == 0)
	var tb := data.getMemberShipCardInfo(5).getTotalBenefits()
	_check("total benefits sorted (map saga, cost first, how to pay last)", tb[0].getID() == CB.MapSaga and tb[1].getID() == CB.Cost and tb[tb.size() - 1].getID() == CB.HowToPay)
	_check("member id by point", data.getMemberIdByPoint(300) == 1 and data.getMemberIdByPoint(1000) == 3 and data.getMemberIdByPoint(50) == 0 \
		and data.getMemberIdByPoint(25000) == MID.CON_BANG)
	_check("price to pay: 200 points * 20000", is_equal_approx(data.getPriceNeedToPay(), 200 * 20000.0))
	_check("level trigger", m.getUserMembershipLevelTrigger() == 2)
	_check("JS name MemberShipNetworkHandler (shop _callIf)", MemberShipNetworkHandler.getInstance() == m 		and NotifyUtil.globalClass("MemberShipNetworkHandler") != null)
	_check("rating text: down insured names both ranks", MemberShipUtils.buildRatingText(2, MemberShipConstants.RATING.DOWN_INSURED, 3)["title"] \
		== Localization.text("txt_member_ship_down_rank") and MemberShipUtils.buildRatingText(2, MemberShipConstants.RATING.DOWN_INSURED, 0)["title"] \
		== Localization.text("txt_what_a_pity"))
	_check("name effect: Than Long / Con Bang only", MemberShipNameEffect.hasEffect(MID.THAN_LONG) and MemberShipNameEffect.hasEffect(MID.CON_BANG) \
		and not MemberShipNameEffect.hasEffect(5) and MemberShipNameEffect.getFontSize(20, MID.THAN_LONG) == 23 \
		and MemberShipNameEffect.getFontSize(20, 5) == 20)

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
		_check("leveling popup: 7 cards, current 2", lv != null and lv.getCardPanel().getCards().size() == 7 and lv.getCardPanel().getCurrentCardId() == 2)
		if lv:
			_check("leveling benefits of card 2", lv.getBenefits().size() == data.getMemberShipCardInfo(2).getBenefits().size())
			var cards: Array = lv.getCardPanel().getCards()
			_check("card line by rank: 6th = Con Bang (milestone 6), 7th = Than Long (7)", cards[5].getCardId() == MID.CON_BANG \
				and (cards[5].ui("_txtMilestone") as Label).text == "6" and cards[6].getCardId() == MID.THAN_LONG \
				and (cards[6].ui("_txtMilestone") as Label).text == "7")
			_check("Than Long card: diamond sparkle + spine icon", (cards[6].ui("_imgCard") as CanvasItem).material is ShaderMaterial \
				and cards[6].ui("_imgIcon").get_node_or_null("_iconSpine") != null \
				and cards[5].ui("_imgIcon").get_node_or_null("_iconSpine") != null and (cards[5].ui("_imgCard") as CanvasItem).material == null)
			await _shot("member_ship_leveling")
			lv.getCardPanel().moveNext()
			await get_tree().create_timer(0.8).timeout
			_check("swipe next: card 3", lv.getCardPanel().getCurrentCardId() == 3 and lv.getBenefits().size() == data.getMemberShipCardInfo(3).getBenefits().size())
			for i in 3:
				lv.getCardPanel().moveNext()
				await get_tree().create_timer(0.35).timeout
			_check("swipe next from 5: Con Bang (by rank)", lv.getCardPanel().getCurrentCardId() == MID.CON_BANG)
			lv.getCardPanel().moveNext()
			await get_tree().create_timer(0.6).timeout
			_check("then Than Long", lv.getCardPanel().getCurrentCardId() == MID.THAN_LONG)
			await _shot("member_ship_leveling_than_long")
			lv.getCardPanel().moveNext()
			await get_tree().create_timer(0.3).timeout
			_check("top rank: no next", lv.getCardPanel().getCurrentCardId() == MID.THAN_LONG)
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
	_check("extend points: keep 200 (3 months), next 650 (4 months)", ext != null and ext.getPoints()[0] == 200.0 and ext.getPoints()[2] == 650.0)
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
	data.setCurrentMemberId(MID.THAN_LONG)
	UserData.setNumberFromKey(key, 0)
	_check("top rank (Than Long): no extend popup", not m.canShowExtendPopup())
	data.setCurrentMemberId(MID.CON_BANG)
	UserData.setNumberFromKey(key, 0)
	_check("Con Bang (id 7, not top): extend popup possible at the end of the month", m.canShowExtendPopup() == endOfMonth)
	data.setCurrentMemberId(2)
	# rank change Con Bang (7, rank 6) -> Than Long (6, rank 7): up by rank -> congrat
	_check("rank change handled", m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_CHANGE, _proto(ProtoCmd.MEMBER_SHIP_RANK_CHANGE,
		Proto.encode("membership.ResponseMembershipRankChange", {"currentMemberId": MID.THAN_LONG, "previousMemberId": MID.CON_BANG,
			"currentRank": 7, "previousRank": 6}))))
	await get_tree().create_timer(0.6).timeout
	var cg := _find(lobby, "MemberShipCongratPopup") as MemberShipCongratPopup
	_check("congrat popup: Than Long + its benefits + effects", cg != null and cg.getCardId() == MID.THAN_LONG \
		and cg.getBenefits().size() == data.getMemberShipCardInfo(MID.THAN_LONG).getBenefits().size() \
		and (cg.ui("_imgCard") as CanvasItem).material is ShaderMaterial and cg.ui("_imgIcon").get_node_or_null("_iconSpine") != null)
	await get_tree().create_timer(0.5).timeout
	await _shot("member_ship_congrat_than_long")
	if cg:
		cg.hide_popup()
		await get_tree().create_timer(0.8).timeout
		_check("congrat closed -> main popup", _find(lobby, "MemberShipPopup") != null)
	await _closeAll(lobby)
	# rank change down (Than Long id 6 -> Con Bang id 7: id up, rank down) -> no congrat
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_CHANGE, _proto(ProtoCmd.MEMBER_SHIP_RANK_CHANGE,
		Proto.encode("membership.ResponseMembershipRankChange", {"currentMemberId": MID.CON_BANG, "previousMemberId": MID.THAN_LONG,
			"currentRank": 6, "previousRank": 7})))
	await get_tree().create_timer(0.4).timeout
	_check("rank down with a bigger id: no congrat", _find(lobby, "MemberShipCongratPopup") == null)
	await _closeAll(lobby)
	# reset with vouchers (down)
	var expT := int(Time.get_unix_time_from_system()) + 86400 * 5
	var vouchers := [{"id": 1, "type": 1, "shopType": ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, "price": 50000, "expireTime": expT, "bonusPercentage": 20},
		{"id": 2, "type": 2, "shopType": ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, "price": 100000, "expireTime": expT, "bonusPercentage": 30}]
	_check("reset handled", m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_RESET, _proto(ProtoCmd.MEMBER_SHIP_RANK_RESET,
		Proto.encode("membership.ResponseMembershipRankReset", {"currentMemberId": 1, "previousMemberId": 2, "currentRank": 1,
			"previousRank": 2, "vouchers": vouchers}))))
	await get_tree().create_timer(0.6).timeout
	var rs := _find(lobby, "MemberShipResetPopup") as MemberShipResetPopup
	_check("reset popup: 2 vouchers", rs != null and rs.getVoucherWidgets().size() == 2)
	if rs:
		rs.showVoucherInfo(rs.getVoucherWidgets()[0])
		await get_tree().create_timer(0.5).timeout
	await _shot("member_ship_reset")
	await _closeAll(lobby)
	# reset down with the insurance, no vouchers -> rating popup with the insurance copy
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_RESET, _proto(ProtoCmd.MEMBER_SHIP_RANK_RESET,
		Proto.encode("membership.ResponseMembershipRankReset", {"currentMemberId": 2, "previousMemberId": 3, "currentRank": 2,
			"previousRank": 3, "insuranceApplied": true})))
	await get_tree().create_timer(0.6).timeout
	var ins := _find(lobby, "MemberShipRatingPopup") as MemberShipCongratPopup
	_check("reset down insured -> rating popup, insurance title", ins != null \
		and (ins.ui("_txtTitle") as Label).text == Localization.text("txt_member_ship_down_rank"))
	await _shot("member_ship_rating_insured")
	await _closeAll(lobby)
	# reset without vouchers (keep) -> rating (congrat) popup
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_RESET, _proto(ProtoCmd.MEMBER_SHIP_RANK_RESET,
		Proto.encode("membership.ResponseMembershipRankReset", {"currentMemberId": 2, "previousMemberId": 2, "currentRank": 2, "previousRank": 2})))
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
	var box := MemberShipBenefitContainer.create()
	box.position = Vector2(320, 600)
	lobby.add_child(box)
	box.setBenefitID(MemberShipConstants.BENEFIT.REFRESH_QUEST)
	_check("quest benefit box", (box.ui("_txtNote") as Label).text.contains("2"))
	await _shot("member_ship_benefit_box")
	box.queue_free()
	# the member name effects (the broadcast / room profile / share board labels)
	var names := []
	for i in 3:
		var l := Label.new()
		l.text = ["Than Long Player", "Con Bang Player", "Normal Player"][i]
		Utility._settings(l).font_size = MemberShipNameEffect.getFontSize(26, [MID.THAN_LONG, MID.CON_BANG, 5][i])
		Utility.setTextColor(l, Color("#FFE38A"))
		l.position = Vector2(150, 400 + i * 60)
		lobby.add_child(l)
		l.reset_size()
		names.append(l)
	MemberShipNameEffect.applyToText(names[0], MID.THAN_LONG)
	MemberShipNameEffect.applyToText(names[1], MID.CON_BANG)
	_check("name effect: shader + rank colour", names[0].material is ShaderMaterial and Utility._settings(names[1]).font_color == Color("#A0E9ED") \
		and MemberShipNameEffect.applyToText(names[2], 5) == null and names[2].material == null)
	await get_tree().create_timer(0.5).timeout
	await _shot("member_ship_name_effect")
	MemberShipNameEffect.clearFromText(names[1])
	_check("name effect cleared", names[1].material == null and Utility._settings(names[1]).font_color == Color("#FFE38A"))
	for l in names:
		l.queue_free()
	# not available (no card) / coming soon (no info)
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_INFO, _info(1, false))
	_check("expired card", not m.isActive() and data.getRealCurrentMemberId() == 0)
	m.showNotAvailablePopup()
	await get_tree().create_timer(0.6).timeout
	_check("not available popup", _find(lobby, "MemberShipNotAvailablePopup") != null)
	await _shot("member_ship_not_available")
	await _closeAll(lobby)
	m.showPopup()
	await get_tree().create_timer(0.6).timeout
	await _shot("member_ship_popup_inactive")
	await _closeAll(lobby)
	# the Than Long main popup
	m.onGameMessage(ProtoCmd.MEMBER_SHIP_RANK_INFO, _info(MID.THAN_LONG, true))
	m.showPopup()
	await get_tree().create_timer(0.8).timeout
	var tlPopup := _find(lobby, "MemberShipPopup") as MemberShipPopup
	_check("Than Long main popup: card effect + spine icon", tlPopup != null and (tlPopup.ui("_imgCard") as CanvasItem).material is ShaderMaterial \
		and tlPopup.ui("_imgIcon").get_node_or_null("_iconSpine") != null)
	await _shot("member_ship_popup_than_long")
	await _closeAll(lobby)
	data.setIsAvailable(false)
	m.showPopup()
	await get_tree().create_timer(0.6).timeout
	_check("coming soon when not available", _find(lobby, "MemberShipComingSoonPopup") != null and _find(lobby, "MemberShipPopup") == null)
	await _shot("member_ship_coming_soon")
	await _closeAll(lobby)

	m.onDisconnect()
	return _fail

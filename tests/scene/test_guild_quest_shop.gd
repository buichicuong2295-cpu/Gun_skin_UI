## Guild quests / contributions / shop offline: fake GUILD_QUEST_LIST, quest select / progress / claim updates,
## GUILD_CONTRIBUTE_CONFIG + a GUILD_CONTRIBUTE, GUILD_SHOP_INFO + a GUILD_SHOP_BUY fed to the guild network handler;
## every popup of the quest / contribute / shop views opened, screenshots.
## Run: godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_guild_quest_shop.gd [shot_dir]
extends Node

const IID := ItemConstants.ITEM_ID
const QT := GuildConstants.QUEST_TYPE
const UT := GuildConstants.QUEST_UPDATE_TYPE
const ME := 786123

var _fail := 0
var _shots := ""
var _host: Control = null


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


func _feed(cmd: int, type: String, msg: Dictionary) -> bool:
	return GuildManager.getInstance().getNetwork().onServiceResponse2(cmd, _proto(cmd, Proto.encode(type, msg)))


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _firstOfCategory(category: String, fallback: int) -> int:
	var list := ItemsManager.getInstance().getItemsConfigByCategories([category])
	return list[0].getId() if list.size() > 0 else fallback


## items with a given attribute / group (eternal skin, blind box)
func _findItem(pred: Callable, fallback: int) -> int:
	var im := ItemsManager.getInstance()
	for c in im.getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN]):
		if pred.call(c):
			return c.getId()
	return fallback


func _hideAll() -> void:
	for c in _host.get_children():
		if c is PopupBehavior:
			c.queue_free()
	await _wait(0.1)


func _popups(cls: GDScript) -> Array:
	return _host.get_children().filter(func(c): return is_instance_of(c, cls))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	if _shots != "":
		DirAccess.make_dir_recursive_absolute(_shots)
	# a plain screen to host the popups
	_host = Control.new()
	_host.name = "Host"
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.35, 0.5)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host.add_child(bg)
	get_tree().root.add_child.call_deferred(_host)
	await get_tree().process_frame
	get_tree().current_scene = _host
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = ME
	lm.getMyUserInfo()["gold"] = 5000000
	lm.getMyUserInfo()["ticket"] = 10
	var gm := GuildManager.getInstance()
	var guild := GuildData.create()
	guild.setGuildID(77)
	guild.setGuildName("Lang Chai")
	guild.setLevel(3)
	guild.setGuildExpInfo({"currentExp": 1200.0, "nextExp": 5000.0})
	gm.setMyGuildInfo(guild)
	var coupon := _firstOfCategory(ItemConstants.CATEGORY.OFFER_COUPON, 0)
	print("  offer coupon item ", coupon)
	var now := TimeUtil.now()

	# ── quest list ──
	var quests := [
		{"questId": 11, "questType": QT.CATCH_FISH, "targetValue": 50, "rewardPoints": 120, "duration": 30, "extraId": 1},
		{"questId": 12, "questType": QT.GUN_CATCH, "targetValue": 20, "rewardPoints": 150, "duration": 60, "extraId": 1000},
		{"questId": 13, "questType": QT.USE_ITEM, "targetValue": 10, "rewardPoints": 80, "duration": 20},
		{"questId": 14, "questType": QT.WIN_MINIGAME, "targetValue": 3, "rewardPoints": 200, "duration": 90},
	]
	# "currentQuest": {} -> an empty sub-message on the wire (no current quest): JS skips it (no own key), it is no
	# 5th "txt_guild_quest_action_0" row
	var listMsg := {"quests": quests, "currentQuest": {}, "limitPerDay": 5, "dailyCount": 1, "refreshTime": int(now + 3 * 3600),
		"dailyRemainOfferCoupon": 1, "extraRewards": [{"itemId": coupon, "amount": 1}] if coupon > 0 else []}
	_check("quest list handled", _feed(ProtoCmd.GUILD_QUEST_LIST, "guild.ResponseGuildQuestList", listMsg))
	var qd := gm.getQuestData()
	_check("4 quests, 1/5 today", qd.getQuests().size() == 4 and qd.getDailyCount() == 1 and qd.getLimitPerDay() == 5)
	var qp := GuildQuestPopup.showLayer()
	await _wait(0.6)
	_check("quest popup: 4 quest widgets", qp != null and qp.getQuestWidgets().size() == 4)
	_check("quest popup: coupon info", qp != null and (coupon <= 0 or qp.ui("_layoutCouponInfo").visible))
	await _shot("guild_quest_popup")
	await _hideAll()
	var qcp := GuildQuestContributePopup.showLayer() as GuildQuestContributePopup
	await _wait(0.6)
	_check("quest contribute popup: 4 quests, Lv.3", qcp != null and qcp.getQuestWidgets().size() == 4 \
		and (qcp.getTxtLevel() as Label).text == "Lv.3")
	await _shot("guild_quest_contribute_popup")

	# ── select a quest (accept pressed -> request; the server answers SELECT_QUEST) ──
	var w0: GuildQuestItemWidget = qcp.getQuestWidgets()[2]
	qcp.onSelectQuest(w0)
	_check("select: accept disabled 2 s", w0._selectDisabled)
	_feed(ProtoCmd.GUILD_QUEST_UPDATE, "guild.ResponseGuildQuestUpdate",
		{"updateType": UT.SELECT_QUEST, "quest": {"questId": 13, "expireTime": int(now + 900)}})
	var doing := gm.getDoingQuest()
	_check("doing quest 13, 2/5 today", doing != null and doing.getQuestId() == 13 and qd.getDailyCount() == 2)
	await _wait(0.6)
	_check("quest popup closed on select", not is_instance_valid(qcp) or qcp.is_queued_for_deletion() or not qcp.is_inside_tree())
	await _hideAll()

	# ── quest icon + progress ──
	var icon := GuildQuestIcon.create()
	_host.add_child(icon)
	icon.position = Vector2(500, 300)
	await _wait(0.1)
	_check("quest icon registered", gm.getQuestIcon() == icon)
	_check("quest icon doing", icon.ui("_layoutQuestIcon").visible and icon.ui("_layoutProgress").visible)
	_feed(ProtoCmd.GUILD_QUEST_UPDATE, "guild.ResponseGuildQuestUpdate",
		{"updateType": UT.UPDATE_PROGRESS, "quest": {"questId": 13, "currentProgress": 4}})
	_check("progress 4/10", doing.getCurrentProgress() == 4 and (icon.ui("_txtProgress") as Label).text == "4/10")
	await _shot("guild_quest_icon_doing")
	var pp := GuildQuestProgressPopup.create()
	pp.setData(doing)
	PopupManager.showLayer(pp)
	await _wait(0.6)
	_check("progress popup 4/10", (pp.ui("_txtProgress") as Label).text == "4/10" and pp.getRewardWidgets().size() == 2)
	await _shot("guild_quest_progress_popup")
	_feed(ProtoCmd.GUILD_QUEST_UPDATE, "guild.ResponseGuildQuestUpdate",
		{"updateType": UT.UPDATE_PROGRESS, "quest": {"questId": 13, "currentProgress": 10}})
	_check("completed", doing.isCompleted() and gm.hasQuestRedDot())
	_check("icon: check mark", icon.ui("_layoutResult").visible and icon.ui("_imgCheck").visible)
	await _wait(0.6)
	_check("progress popup closed when done", not is_instance_valid(pp) or not pp.is_inside_tree())
	await _shot("guild_quest_icon_completed")

	# ── claim ──
	_feed(ProtoCmd.GUILD_QUEST_CLAIM, "guild.ResponseGuildQuestClaim",
		{"rewardPoints": 80, "extraRewards": [{"itemId": coupon, "amount": 1}] if coupon > 0 else []})
	await _wait(0.6)
	var cps := _popups(GuildQuestCompletedPopup)
	_check("completed popup with the rewards", cps.size() == 1 and cps[0].getRewardWidgets().size() == (3 if coupon > 0 else 2))
	_check("claimed: no doing quest, 3 quests left", gm.getDoingQuest() == null and qd.getQuests().size() == 3)
	_check("icon back to the quest button", icon.ui("_layoutQuestBtn").visible)
	await _shot("guild_quest_completed_popup")
	await _hideAll()
	var fp := GuildQuestFailedPopup.showLayer()
	await _wait(0.6)
	_check("failed popup", fp != null and fp.is_inside_tree())
	await _shot("guild_quest_failed_popup")
	await _hideAll()
	icon.queue_free()
	await _wait(0.1)
	_check("quest icon unregistered", gm.getQuestIcon() == null)

	# ── contributions ──
	var cfg := {"contribType": [
			{"id": 1, "type": 0, "itemId": IID.GOLD, "cost": 100000, "point": 50},
			{"id": 2, "type": 1, "itemId": IID.GOLD, "cost": 1000000, "point": 600},
			{"id": 3, "type": 1, "itemId": IID.GEM, "cost": 50, "point": 1500}],
		"limitPerDay": 5, "dailyCount": 1, "free": [{"id": 1, "count": 1}],
		"guildWeeklyContrib": {"exp": {"current": 300, "max": 1000}, "warning": {"current": 0, "max": 3}}}
	_check("contribute config handled", _feed(ProtoCmd.GUILD_CONTRIBUTE_CONFIG, "guild.ResponseGuildContributeInfo", cfg))
	var cd := gm.getContributeConfigData()
	_check("config: 3 types, 1 free", cd != null and cd.getContributeItems().size() == 3 and gm.canFreeContribute())
	var cp := GuildContributePopup.showPopup()
	await _wait(0.6)
	_check("contribute popup registered, 3 widgets", cp != null and gm.getContributePopup() == cp and cp.getContributeWidgets().size() == 3)
	await _shot("guild_contribute_popup")
	cp._onPressContribute(cp.getContributeWidgets()[0])
	_feed(ProtoCmd.GUILD_CONTRIBUTE, "guild.ResponseGuildContribute", {"myPoint": 1550, "rewardPoint": 50, "userId": ME, "id": 1})
	_check("contributed: 2/5, no free left, my point 1550", cd.getDailyCount() == 2 and not gm.canFreeContribute() \
		and gm.getMyPoint() == 1550 and not cp.getContributeWidgets()[0].ui("_layoutFree").visible)
	_check("guild exp +50", float(guild.getGuildExpInfo()["currentExp"]) == 1250.0)
	await _wait(2.5)
	_check("exp bar 1,250/5,000", (cp.ui("_txtProgress") as Label).text == GuildUtils.formatNumber(1250) + "/" + GuildUtils.formatNumber(5000))
	await _shot("guild_contribute_after")
	var sp := GuildContributeSuccessPopup.create()
	sp.setPoint(50)
	PopupManager.showLayer(sp)
	await _wait(0.6)
	_check("contribute success popup", sp.getRewardWidgets().size() == 2)
	await _shot("guild_contribute_success_popup")
	await _hideAll()
	_check("contribute popup unregistered", gm.getContributePopup() == null)
	var ci := GuildContributeIcon.create()
	_host.add_child(ci)
	ci.position = Vector2(270, 500)
	await _wait(0.1)
	_check("contribute icon: 3 left, no red dot", (ci.ui("_txtAmount") as Label).text.begins_with("3") and not ci.ui("_imgRedDot").visible)
	var qcp2 := GuildQuestContributePopup.showLayer() as GuildQuestContributePopup
	await _wait(0.6)
	_check("quest screen: 3 quests, points 1,550", qcp2.getQuestWidgets().size() == 3 \
		and (qcp2.getTxtPoint() as Label).text == GuildUtils.formatNumber(1550))
	await _shot("guild_quest_contribute_popup_2")
	await _hideAll()
	ci.queue_free()

	# ── shop ──
	var eternal := _findItem(func(c): return c.getAttributes().any(func(a): return int(a.get("type", 0)) == ItemConstants.ATTRIBUTE_TYPE.ETERNAL_ITEM), IID.BUFF_50)
	var blind := _firstOfCategory("BLIND_BOX", IID.BUFF_25)
	var reset := (now + 5 * 3600) * 1000
	var shop := {"myPoint": 1550, "weeklyReset": int(reset), "shopItems": [
		{"shopID": 1, "itemData": {"itemId": IID.BUFF_25, "amount": 5}, "pointCost": 100, "available": true, "guildLevelRequire": 1},
		{"shopID": 2, "itemData": {"itemId": IID.BUFF_50, "amount": 2}, "pointCost": 300, "available": true, "guildLevelRequire": 2,
			"limited": {"current": 1, "max": 3}},
		{"shopID": 3, "itemData": {"itemId": blind, "amount": 1}, "pointCost": 900, "available": true, "guildLevelRequire": 3,
			"limited": {"current": 2, "max": 2}},
		{"shopID": 4, "itemData": {"itemId": eternal, "amount": 1}, "pointCost": 5000, "available": true, "guildLevelRequire": 3},
		{"shopID": 5, "itemData": {"itemId": IID.GOLD, "amount": 1000000}, "pointCost": 500, "available": true, "guildLevelRequire": 5}]}
	_check("shop info handled", _feed(ProtoCmd.GUILD_SHOP_INFO, "guild.ResponseGuildShopInfo", shop))
	_check("shop: 5 items, 1550 points", gm.getShopItems().size() == 5 and gm.getMyPoint() == 1550)
	var shopPopup := PopupManager.showLayerClass(GuildShopPopup) as GuildShopPopup
	await _wait(0.6)
	var cells: Array = shopPopup.getItemWidgets()
	_check("shop popup: 5 cells", cells.size() == 5)
	_check("level 5 item locked, sold out item", cells.size() == 5 and cells[4].isLocked() and cells[2].isSoldOut() and not cells[0].isLocked())
	await _shot("guild_shop_popup")
	# not enough points for the eternal item: the "get contribute points" popup (or an inform while it is not ported)
	shopPopup._onBuyItemPressed(cells[3])
	await _wait(0.4)
	_check("no buy popup without the points", shopPopup.getPopupShopBuy() == null)
	await _hideAllExcept(shopPopup)
	shopPopup._onBuyItemPressed(cells[1])
	await _wait(0.6)
	var buy := shopPopup.getPopupShopBuy()
	_check("buy popup: limit 2/3 as the hot deal, max 2", buy != null and buy._isHotDeal and buy.getMaxAmountCanBuy() == 2)
	await _shot("guild_shop_buy_popup")
	_feed(ProtoCmd.GUILD_SHOP_BUY, "guild.ResponseGuildShopBuy",
		{"items": {"itemId": IID.BUFF_50, "amount": 2}, "myPoint": 1250, "count": 1, "shopID": 2})
	_check("bought: 1250 points, limit 2/3", gm.getMyPoint() == 1250 and gm.getShopItems().filter(func(s): return s.getShopID() == 2)[0].getLimited()["current"] == 2)
	shopPopup.onBuyItemSuccess(1250, ItemGiftData.create(IID.BUFF_50, 2))
	await _wait(0.8)
	_check("buy popup closed", shopPopup.getPopupShopBuy() == null or not shopPopup.getPopupShopBuy().is_inside_tree())
	_check("cell: left 1/3", (cells[1].ui("_txtAmountLimit") as Label).text.ends_with("1/3"))
	await _shot("guild_shop_after_buy")
	# the eternal item with enough points
	gm.updateMyPoint(9000)
	shopPopup._onBuyItemPressed(cells[3])
	await _wait(0.6)
	var buy2 := shopPopup.getPopupShopBuy()
	_check("eternal item: one at a time", buy2 != null and buy2.getValueEditBox() == 1)
	await _shot("guild_shop_buy_eternal")
	await _hideAll()
	return _fail


func _hideAllExcept(keep: Node) -> void:
	for c in _host.get_children():
		if c is PopupBehavior and c != keep:
			c.queue_free()
	await _wait(0.1)

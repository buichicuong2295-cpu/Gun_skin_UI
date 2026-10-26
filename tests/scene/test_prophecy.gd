## Prophecy offline: protobuf INFO / PAY_GEM / ROLL / CHANGE_BUFF packets -> ProphecyData, the lobby icon, the
## ProphecyLayer of the theme (roll packs, gifts hint, milestones), a gem pay, a roll (the stick box animation, the
## result popup), the claim (the rewards fly, the tokens fill the milestones, a milestone reward pops), the guide,
## the variant 2 buff choice, the max of the day.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_prophecy.gd [shot_dir|-] [theme 0|1|2]
extends Node

const IID := ItemConstants.ITEM_ID

var _fail := 0
var _shots := ""
var _theme := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + "_t" + str(_theme) + ".png"))


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return ProphecyManager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "prophecy." + type, msg))


## SHOP_INFO of SHOP_PROPHECY: ATM (default) and ZaloPay, packs 20k / 50k / 100k / 200k
static func _shopInfo() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_8(0)
	b.put_16(PacketId.SHOP_INFO)
	b.put_8(0)
	b.put_8(ShopConstant.SHOP_TYPE.SHOP_PROPHECY)
	b.put_8(ShopConstant.CHANNEL.ATM)
	var channels := [ShopConstant.CHANNEL.ATM, ShopConstant.CHANNEL.ZALOPAY]
	b.put_8(channels.size())
	for ch in channels:
		b.put_8(ch)
		b.put_32(0)  # bonus
		var prices := [20000.0, 50000.0, 100000.0, 200000.0]
		b.put_8(prices.size())
		for i in prices.size():
			b.put_32(i + 1)
			b.put_double(prices[i])
			b.put_32(7)  # carriers mask
			b.put_32(int(prices[i]))
			b.put_8(0)  # gifts
	b.put_8(1)  # location
	b.put_8(0)  # partner
	b.put_32(1)  # location
	b.put_8(1)  # token rates
	b.put_8(ShopConstant.CHANNEL.ZALOPAY)
	b.put_32(80)
	return b.data_array


## the Cocos y of a label's centre in the gifts hint row (_layoutGiftsHint)
static func _hintY(layer: ProphecyLayer, lb: Control) -> float:
	var hint: Control = layer._layoutGiftsHint
	return hint.size.y - (hint.get_global_transform().affine_inverse() * lb.get_global_rect().get_center()).y


func _showView() -> void:
	ProphecyManager.getInstance().showView()
	ShopModule.getInstance().onGameMessage(PacketId.SHOP_INFO, _shopInfo())


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


func _info(variant: int, todayCount: int, accumulate: int, gemRollCount: int) -> Dictionary:
	var buffIds := [IID.BUFF_FISH_PRIZE, IID.BUFF_DRAGON_PRIZE, IID.BUFF_TURTLE_PRIZE, IID.BUFF_KYLIN_PRIZE]
	var buffs := []
	for i in buffIds.size():
		buffs.append({"id": buffIds[i], "type": i + 1, "effect1": 10, "duration": 3600 * (i + 1)})
	var rewards := [{"itemId": IID.GOLD, "minAmountFactor": 1000, "maxAmountFactor": 5000}]
	for id in buffIds:
		rewards.append({"itemId": id, "minAmountFactor": 1, "maxAmountFactor": 3})
	var ms := []
	for i in 5:
		ms.append({"id": i + 1, "itemId": IID.GEM if i % 2 == 0 else IID.GOLD, "amount": (i + 1) * (10 if i % 2 == 0 else 50000),
			"accumulateReq": (i + 1) * 10})
	var packs := {
		0: {"gemPrice": 50, "pointPerRoll": 1, "bonusFactor2": 1.0, "minBuffType": 1, "maxBuffType": 1},
		1: {"price": 20000.0, "pointPerRoll": 2, "bonusFactor2": 1.5, "minBuffType": 1, "maxBuffType": 2},
		2: {"price": 50000.0, "pointPerRoll": 5, "bonusFactor2": 3.0, "minBuffType": 2, "maxBuffType": 3},
		3: {"price": 100000.0, "pointPerRoll": 10, "bonusFactor2": 6.0, "minBuffType": 2, "maxBuffType": 4},
	}
	return {"limitPerDay": 3, "todayCount": todayCount, "gemRollCount": gemRollCount, "defaultRollId": 1,
		"currentAccumulate": accumulate, "milestones": ms, "buffs": buffs, "canRoll": true,
		"timeEnd": int(TimeUtil.now()) + 86400 * 3, "rollPacks": packs, "theme": _theme, "rewards": rewards,
		"currencyId": 0, "variant": variant, "currentBuffSelected": IID.BUFF_DRAGON_PRIZE}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	_theme = int(args[2]) if args.size() > 2 else 0
	var manager := ProphecyManager.getInstance()
	var data := manager.getData()
	LobbyModule.getInstance().getMyUserInfo()["ticket"] = 1000.0
	LobbyModule.getInstance().getMyUserInfo()["gold"] = 123456.0
	UserData.setBoolFromKey("Prophecy_Tut_" + str(LobbyModule.getInstance().getMyUserInfo().get("userId", 0)), false)
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene

	# ── INFO ──
	_check("info handled", _send(ProtoCmd.PROPHECY_INFO, "ResponseProphecyInfo", _info(1, 0, 12, 1)))
	_check("data", data.isAvailable() and data.getLimitPerDay() == 3 and data.getRollPacks().size() == 4
		and data.getMilestones().size() == 5 and data.getBuffs().size() == 4 and data.getTheme() == _theme)
	_check("milestone claimed", data.getMilestones()[0].isClaimed() and not data.getMilestones()[1].isClaimed())
	_check("reddot (gem pack)", data.hasReddot() and data.getPaidPriceIds().is_empty())
	_check("event info", EventManager.getInstance().getEventInfo(EventConstant.EVENT_ID.PROPHECY) != null)
	_check("has item", data.hasItem(IID.BUFF_KYLIN_PRIZE))
	var icon = EventItem.create(EventConstant.EVENT_ID.PROPHECY)
	_check("lobby icon", icon is ProphecyWidgets.Icon)
	scene.add_child(icon)
	icon.position = Vector2(500, 900)
	await get_tree().process_frame
	_check("icon reddot", icon._imgReddot.visible and icon._timeText.visible)

	# ── layer ──
	_showView()
	_check("shop data", manager.getShopData().getListChannelsData().size() == 2)
	var layer := manager.getView() as ProphecyLayer
	_check("layer", layer != null)
	if layer == null:
		return 1
	await get_tree().create_timer(0.5).timeout
	_check("guide on first open", is_instance_valid(layer._guideLayer) and layer._guideLayer.visible)
	await get_tree().create_timer(1.8).timeout
	await _shot("prophecy_guide")
	layer._guideLayer.hide_popup()
	await get_tree().create_timer(0.5).timeout
	_check("packs", layer._nodePay._btns.size() == 4 and layer._nodePay._btns[1]._txtPrice.text == "20,000 VND")
	_check("channels", layer._layoutChannel.visible and layer._layoutChannel.getChannelCnt() == 2
		and layer._nodePay.getChannel() == ShopConstant.CHANNEL.ATM)
	layer._layoutChannel.onSelectChannel(ShopConstant.CHANNEL.ZALOPAY)
	_check("channel switch", layer._nodePay.getChannel() == ShopConstant.CHANNEL.ZALOPAY
		and layer._nodePay._btns[1].getPack().getChannel() == ShopConstant.CHANNEL.ZALOPAY)
	_check("pack selected", not layer._selectedRollPack.is_empty() and layer._nodePayment.visible)
	_check("milestones", layer._milestoneWidget.getCurrent() == 12 and layer._milestoneWidget._txtProgress.text == "12/20")
	_check("gacha hint items", layer._gachaStaticHint._itemsBuff.size() == 4)
	await _shot("prophecy_layer")
	# PIS-2587: the gifts row (the "?" box, the lamp, the tokens, the currency selector) centred on its panel for
	# every count, the visible centres (Utility.getWorldPosition, the anchor of each) half way of the first / last
	var ids := [IID.BUFF_DRAGON_PRIZE, IID.BUFF_FISH_PRIZE, IID.BUFF_TURTLE_PRIZE]
	for n in 5:
		var cells: Array = []
		for k in n:
			var cell: ItemCell
			if k == n - 1:
				cell = layer._createBtnItemExchange([Event33Data.RewardOption.create3(IID.GOLD, 900000, true)], IID.GOLD)
				cell.setID(IID.GOLD)
			else:
				cell = ItemCell.create()
				cell.setID(ids[k])
			cell.setAmount(252)
			cell.scale = Vector2(0.82, 0.82)
			cell.setAlignVerticalCenter()
			layer._layoutGiftsHint.add_child(cell)
			cells.append(cell)
		var row: Array = [layer._layoutGachaGift, layer._layoutProphecyPoint] + cells
		layer._relayoutBonusItem(row)
		await get_tree().process_frame
		var bg: Control = layer._imgGiftsHintBg
		var panelX := bg.get_global_rect().get_center().x
		var firstX: float = GameUtils.getWorldPosition(row[0]).x
		var lastX: float = GameUtils.getWorldPosition(row[row.size() - 1]).x
		var rowX := (firstX + lastX) * 0.5
		var hint: Control = layer._layoutGiftsHint
		_check("gifts row of %d: centre %.1f on the panel %.1f (hint %.1f)" % [row.size(), rowX, panelX,
			hint.get_global_rect().get_center().x], absf(rowX - panelX) <= 1)
		if n == 3:
			await _shot("prophecy_gifts_hint")
		for c in cells:
			c.get_parent().remove_child(c)
			c.free()
	layer.updateBonusToken()

	# ── the gem pack: pay ──
	layer._nodePay.selectIndex(0)
	layer._nodePay._onSwitchButton()
	_check("gem pack", int(layer._selectedRollPack.get("gemPrice", 0)) == 50 and layer._nodePay.getPrice() == 0)
	_send(ProtoCmd.PROPHECY_PAY_GEM, "ResponseProphecyPayGem", {"gemRollCount": 0, "paid": {0: 1}})
	_check("paid roll", data.getPaidPriceIds() == [0] and layer._layoutBtnRoll.visible and not layer._nodePayment.visible
		and layer._txtRollAmount.text == "1")
	await get_tree().create_timer(0.3).timeout
	await _shot("prophecy_can_roll")

	# ── roll ──
	_send(ProtoCmd.PROPHECY_ROLL, "ResponseProphecyRoll", {"result": 0, "rollType": 2, "currentAccumulate": 23, "rollId": 0,
		"itemRewards": [{"itemId": IID.GOLD, "amount": 30000}, {"itemId": IID.BUFF_DRAGON_PRIZE, "amount": 1}],
		"milestoneRewards": [{"itemId": IID.GOLD, "amount": 100000}], "paid": {}, "gemRollCount": 0})
	_check("roll data", data.getTodayCnt() == 1 and data.getPaidPriceIds().is_empty() and data.getCurrentAccumulate() == 23)
	_check("rolling", not layer._btnRollEnabled and layer._rollResult != null and layer._rollResult.number % 3 == 2 % 3)
	await get_tree().create_timer(1.5).timeout
	await _shot("prophecy_rolling")
	var shown := await _waitFor(func(): return layer._resultPopup.visible and not layer._resultPopup._isShowing, 12.0)
	_check("result popup", shown and layer._resultPopup.getRewardWidgets().size() == 2)
	await get_tree().create_timer(2.5).timeout
	await _shot("prophecy_result")

	# ── claim: the rewards fly, the tokens fill the milestones ──
	layer._resultPopup._onClaimPressed()
	var popped := await _waitFor(func(): return PopupManager.getParentForPopup().get_node_or_null("InboxRewardLayer") != null, 8.0)
	_check("milestone reward popup", popped)
	_check("milestones moved", layer._milestoneWidget.getCurrent() == 23 and layer._btnRollEnabled)
	await get_tree().create_timer(1.0).timeout
	await _shot("prophecy_milestone")
	var inbox = PopupManager.getParentForPopup().get_node_or_null("InboxRewardLayer")
	if inbox:
		inbox.queue_free()
	await get_tree().process_frame

	# ── variant 2: the buff choice ──
	_send(ProtoCmd.PROPHECY_INFO, "ResponseProphecyInfo", _info(2, 1, 23, 0))
	manager.getView().queue_free()
	await get_tree().process_frame
	_showView()
	layer = manager.getView() as ProphecyLayer
	await get_tree().create_timer(0.6).timeout
	_send(ProtoCmd.PROPHECY_CHANGE_BUFF, "ResponseChangeBuff", {"curBuffId": IID.BUFF_TURTLE_PRIZE})
	var selected = layer._gachaStaticHint._itemsBuff.filter(func(w): return w._imgSelected.visible)
	_check("buff chosen", data.getCurrentBuffSelected() == IID.BUFF_TURTLE_PRIZE and selected.size() == 1
		and selected[0].getItemID() == IID.BUFF_TURTLE_PRIZE)
	await _shot("prophecy_variant2")
	# onChangeBuff: the amount on the buff and the lamp's points 10 under the layout's "?" (y 21 in the 60 box)
	_check("variant 2: amount / points at y 11 (%.1f, %.1f)" % [EventUiUtils.getPos(layer._txtQuestionMark).y,
		EventUiUtils.getPos(layer._txtPointPerRoll).y], is_equal_approx(EventUiUtils.getPos(layer._txtQuestionMark).y, 11)
		and is_equal_approx(EventUiUtils.getPos(layer._txtPointPerRoll).y, 11))

	# ── the max of the day ──
	_send(ProtoCmd.PROPHECY_INFO, "ResponseProphecyInfo", _info(1, 3, 23, 0))
	layer.setData(data)
	_check("max today", layer._isMax and not layer._nodePayment.visible and not data.hasRemainRollTimeToday())
	await get_tree().process_frame
	await _shot("prophecy_max")
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1

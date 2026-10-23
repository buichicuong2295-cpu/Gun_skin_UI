## Data / red-dot gaps, offline: VIP + reborn quest bonus (QuestItemWidget amounts, QuestLayer weekly gift split,
## VipFeatureBox / TipUI), VIP daily red dot / reward, the clam VIP shell line, unlock-feature red dots on the lobby
## buttons, new items (ItemsManager.hasNewItem -> inventory red dot, InventoryItemUI dot, blind box "new" tag),
## addItemsToInventory, freemode event 27 tokens, the newbie gift flag, the profile update gold count.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_data_reddot_gaps.gd
extends Node

const IID := ItemConstants.ITEM_ID
const F := UnlockFeatureData.FEATURE_ID

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


static func _vipPack(questBonus: float, shellBonus: float) -> VipData.Info:
	return VipData.Info.createFromProto({"group": VipConstants.TYPE_GOLD, "price": 100, "bonus": 5, "day": 30,
		"expireTime": Time.get_unix_time_from_system() + 86400 * 3,
		"benefits": [{"benefitType": VipConstants.BENEFIT_QUEST_BONUS, "benefitValue": questBonus},
			{"benefitType": VipConstants.BENEFIT_SHELL_BONUS, "benefitValue": shellBonus}]})


func _shot(name: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	var me := lm.getMyUserInfo()
	me["userId"] = 785000 + randi() % 1000
	me["level"] = 120
	me["gold"] = 1000.0
	me["rebornRewardBuff"] = 10
	me["levelReborn"] = 2
	var vip := VipData.getInstance()
	vip.setPacks([_vipPack(20, 10)])

	# 1. quest rewards
	_check("quest gold: +20% VIP +10% reborn", QuestItemWidget.applyRewardBonus(1000, IID.GOLD) == 1300)
	var other := IID.HEART if not QuestConstants.QUEST_REBORN_BONUS_ITEM.has(IID.HEART) else IID.BRICK
	_check("quest non-reborn item: VIP only", QuestItemWidget.applyRewardBonus(1000, other) == 1200)
	_check("inverseOriginal(1300, 30) = 1000", QuestLayer.inverseOriginal(1300, 30) == 1000)
	_check("inverseOriginal(1333, 33.3) = 1000", QuestLayer.inverseOriginal(1333, 33.3) == 1000)
	var box := VipFeatureBox.create()
	add_child(box)
	box.setType(VipConstants.BENEFIT_QUEST_BONUS)
	_check("VipFeatureBox note has the bonus", (box.ui("_txtNote") as Label).text.contains("20%"))
	box.queue_free()
	var tip := TipUI.new()
	add_child(tip)
	tip.runActionShow()
	_check("TipUI shown with the gift hint", tip.visible and (tip.ui("labelContent") as Label).text != "")
	tip.queue_free()

	# 2. daily
	vip.setCanClaimDailyGifts(true)
	_check("daily red dot: VIP daily gifts", DailyModule.getInstance().checkReddot())
	vip.setCanClaimDailyGifts(false)
	_check("daily reward with VIP and no clams", DailyModuleData.getInstance().haveDailyReward())
	var texts := MedalShopClamSlot.infoTexts(1000, 2000, 25)
	_check("clam info: 3 lines, VIP +10%", texts.size() == 3 and texts[2].contains("VIP") and texts[2].contains("+10%")
		and texts[1].contains("+15%"))
	vip.setPacks([])

	# 3. lobby unlock-feature red dots
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(0.6).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	vip.setPacks([_vipPack(20, 10)])
	UnlockFeatureData.getInstance().setRedDotFeature(F.QUEST, true)
	var ql = QuestModule.getInstance().showQuestLayer()
	await get_tree().create_timer(0.5).timeout
	await _shot("quest_layer_vip")
	_check("QuestLayer VIP box", ql != null and ql._pnlVip != null and (ql.ui("listViewItems") as Control).size.y == 530)
	_check("QuestLayer clears the QUEST unlock dot", not UnlockFeatureData.getInstance().checkRedDotFeature(F.QUEST))
	if ql:
		ql.onTouchEndEvent(ql.ui("btnLevelReward"))
		_check("level reward tip shown", ql.Tips != null and ql.Tips.visible)
		await get_tree().create_timer(0.5).timeout
		await _shot("quest_layer_tip")
		ql.onTouchEndEvent(ql.ui("btnLevelReward"))
		_check("level reward tip hidden", not ql.Tips.visible)
		var g := QuestGift.create(IID.GOLD, 1300, Vector2(300, 300), Vector2(320, 300))
		ql.add_child(g)
		_check("QuestGift reborn badge", (g.ui("_nodeReborn") as Node).get_child_count() > 0)
		ql.queue_free()
	await get_tree().process_frame
	vip.setPacks([])
	var uf := UnlockFeatureData.getInstance()
	var dots := {F.INBOX: "_imgReddotMail", F.SHOP: "_imgReddotMedalShop", F.INVENTORY: "_imgReddotInventory",
		F.COMMUNITY: "_imgReddotFriend", F.QUEST: "_imgReddotQuest"}
	UserData.setBoolFromKey("reddot_inventory", false)
	for id in dots:
		uf.setRedDotFeature(id, true)
	lobby.refreshReddots()
	for id in dots:
		_check("unlock red dot " + dots[id], lobby.ui(dots[id]).visible)
		uf.setRedDotFeature(id, false)
	lobby.refreshReddots()
	_check("quest dot off after the unlock dot", not lobby.ui("_imgReddotQuest").visible or QuestModuleData.getInstance().hasRedDot())
	_check("no friend count for the unlock dot alone", not (lobby.ui("_txtReddotFriend") as Label).visible
		or FriendModule.getInstance().getData().getTotalGift() > 0)

	# 4. new items: the second inventory list with more of an item lights the inventory dot
	var im := ItemsManager.getInstance()
	lm.cmdReceiveInventory({"simpleItems": [{"itemId": IID.HEART, "quantity": 1}], "expiredItems": []})
	lm.hideReddotInventory()
	_check("inventory dot off", not lobby.ui("_imgReddotInventory").visible)
	_check("hasNewItem: more of it", im.hasNewItem([{"itemId": IID.HEART, "quantity": 3}], []))
	_check("hasNewItem: same amount", not im.hasNewItem([{"itemId": IID.HEART, "quantity": 1}], []))
	lm.cmdReceiveInventory({"simpleItems": [{"itemId": IID.HEART, "quantity": 3}], "expiredItems": [],
		"skinState": {"newSkinIds": [IID.TANJIRO_SECRET_GUN], "showSkinIds": []}})
	_check("new item -> inventory red dot", lobby.ui("_imgReddotInventory").visible
		and UserData.getBoolFromKey("reddot_inventory", false))
	_check("skin state kept", InventoryManager.getInstance().isNewSkin(IID.TANJIRO_SECRET_GUN))
	lm.hideReddotInventory()
	InventoryManager.getInstance().addNewItem(IID.HEART)
	var cellUI := InventoryItemUI.new()
	add_child(cellUI)
	cellUI.setId(IID.HEART)
	_check("InventoryItemUI new red dot", cellUI.ui("_imgReddot").visible)
	cellUI.queue_free()
	var cell := ItemCell.create()
	add_child(cell)
	cell.setID(IID.BLIND_BOX_GUN)
	_check("blind box new tag", cell._tagNewBlindBox != null and is_instance_valid(cell._tagNewBlindBox))
	InventoryManager.getInstance().setNewSkinIds([])
	EventBus.dispatchCustomEvent(CustomEvent.BLIND_BOX_INFO_UPDATE)
	_check("blind box tag gone without new skins", cell._tagNewBlindBox == null)
	cell.queue_free()
	InventoryManager.getInstance().resetNew()

	# 5. addItemsToInventory
	var goldBefore := float(me["gold"])
	lm.addItemsToInventory([RewardItemData.createWithData(IID.GOLD, 50), RewardItemData.createWithData(IID.HEART, 2)])
	_check("addItemsToInventory: gold", float(me["gold"]) == goldBefore + 50)
	_check("addItemsToInventory: item", im.getItemAmount(IID.HEART) == 5)
	lm.removeItemFromInventory(IID.HEART, 1)
	_check("removeItemFromInventory", im.getItemAmount(IID.HEART) == 4)

	# 6. freemode event 27 / 32 tokens
	var e27 := Event27Manager.getInstance().getData()
	var tokens := e27.getToken()
	FreemodeData.getInstance().collectItem(IID.EVENT_27_TOKEN, 3)
	FreemodeData.getInstance().collectItem(IID.EVENT_32_TOKEN, 2)
	_check("event 27 / 32 tokens earned", e27.getToken() == tokens + 5)

	# 7. newbie gift flag
	UserData.setBoolFromKey("NewbieGiftShown_" + str(me["userId"]), false)
	_check("newbie gift not shown yet", not lm.isShownNewbieGift())
	lm.cacheShowNewbieGift()
	_check("newbie gift cached", lm.isShownNewbieGift())

	# 8. profile update: the lobby gold counts up to the new value
	lobby.effectUpdateGold(2000, 900)
	await get_tree().create_timer(0.1).timeout
	me["gold"] = 2000.0
	var mid := (lobby.ui("_txtAmountGold") as Label).text
	await get_tree().create_timer(2.0).timeout
	_check("gold counted up (%s -> %s)" % [mid, (lobby.ui("_txtAmountGold") as Label).text],
		(lobby.ui("_txtAmountGold") as Label).text == MeowUtils.formatNumber(2000, 9, true) and mid != (lobby.ui("_txtAmountGold") as Label).text)
	return _fail

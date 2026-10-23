## QuestLayer — ported from src/game/quest/view/QuestLayer.js (layout Res.QstLayer)
## Daily quests (QuestItemWidget rows in a ScrollList over listViewItems), "all done" state with renew (gems,
## remaining refreshes), quick finish, weekly progress bar + chest (hint of the random gifts, weekly gift effect).
## Black layer (150) / tap outside / back key close it.
## Membership box (MemberShipBenefitContainer, REFRESH_QUEST) shown with the "all done" state.
## VipFeatureBox (QUEST_BONUS) above the list when VIP is available; TipUI of btnLevelReward (txt_quest_gift_hint).
## Weekly gift amounts split into basic / VIP / reborn. Entering clears the QUEST unlock-feature red dot.
class_name QuestLayer
extends PopupBehavior

const BGR_ALPHA_QUEST := 150

var _quests: Array = []
var _tableViewItems: ScrollList = null
var _txtQuickFinishCost: TextWithIcon = null
var _isShowingHintGift := false
var _hintTimer: SceneTreeTimer = null
var gifts: Array = []
var oldValue := 0
var oldMax1 := 0
var oldMax2 := 0
var curSpriteButton := ""
var nodeGifts: Array = []
var _effectWeeklyGiftFinished := false
var allowSkip := false
var _pnlMemberShip: MemberShipBenefitContainer = null
var _pnlVip: VipFeatureBox = null
var Tips: TipUI = null
var _isShowingTip := false


func _init() -> void:
	super()
	syncAllChild(Res.QstLayer)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup(BGR_ALPHA_QUEST)
	_initTableView()
	initQuickFinishCostText()
	initState()
	localize()
	alignTitle()
	alignShowGift()
	checkAndMemberShipPanel()
	checkAndVipPanel()
	# the layout root (a cc.Node in the CCS, no mouse_filter in the scene: Godot's STOP) covers the black layer and
	# ate the "tap outside" closes
	_rootNode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(ui("imagePannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	ui("labelHint").visible = false
	updateQuestProgress()
	if not SystemModule.isOn("QUEST_WEEKLY"):
		ui("nodeProgressGift").visible = false


func ovr_rootNode() -> Control:
	return ui("imagePannel")


var _couponHint: ItemHintDelegate = null


## showCouponHint(couponWidget): the magic wand reward's hint (5 s) at it, on imagePannel (_getHintParent)
func showCouponHint(couponWidget: Control) -> void:
	if _couponHint == null:
		_couponHint = ItemHintDelegate.new(ui("imagePannel"))
	_couponHint.showItemHintAtNode(couponWidget.getItemId(), 5, couponWidget, 20)


func _ready() -> void:
	super()
	QuestModule.getInstance().setQuestLayer(self)
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.QUEST, false)
	# LobbyScene.refreshRedDotQuest: LobbyLayer listens to QUEST_UPDATE_REDDOT
	EventBus.dispatchCustomEvent(QuestConstants.EVENT_UPDATE_REDDOT)


func _exit_tree() -> void:
	if QuestModule.getInstance().getQuestLayer() == self:
		QuestModule.getInstance().setQuestLayer(null)


func _initTableView() -> void:
	var area: Control = ui("listViewItems")
	_tableViewItems = ScrollList.new()
	_tableViewItems.position = Vector2.ZERO
	_tableViewItems.size = area.size
	_tableViewItems.separation = 0
	area.add_child(_tableViewItems)
	_tableViewItems.item_clicked.connect(func(item: Control):
		var w := item.get_child(0) as QuestItemWidget
		if w and (w.ui("pnlRoot") as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			w.onPressed())


func initQuickFinishCostText() -> void:
	var data := QuestModuleData.getInstance()
	var cost := data.getQuickFinishCost()
	var btn: Control = ui("btnQuickFinish")
	_txtQuickFinishCost = TextWithIcon.create(MeowUtils.formatNumber(cost, 6, true), Utility.getDefaultFont(), 42,
		ItemUtils.getItemImage(data.getQuickFinishUnit()))
	_txtQuickFinishCost.setIconScale(0.45)
	_txtQuickFinishCost.enableOutline(Color("#008000"), 2)
	var ls := _txtQuickFinishCost._text.label_settings
	ls.shadow_color = Color("#008000")
	ls.shadow_offset = Vector2(1, 1)
	btn.add_child(_txtQuickFinishCost)
	_txtQuickFinishCost.position = Vector2(btn.size.x * 0.5, btn.size.y * (1 - 0.6))
	btn.visible = cost > 0
	ui("labelQuickFinish").visible = cost > 0


func localize() -> void:
	(ui("labelHint") as Label).text = Localization.text("quest_info_text")
	(ui("labelFinishAll") as Label).text = Localization.text("txt_finish_all_quest")
	(ui("labelBtnRenew") as Label).text = Localization.text("txt_quest_btn_renew")
	(ui("labelLevelReward") as Label).text = Localization.text("txt_higher_reborn_more_reward")
	(ui("labelHintGift") as Label).text = Localization.text("txt_reward_random")
	(ui("labelQuickFinish") as Label).text = Localization.text("room_quest_action_id_15")
	Utility._settings(ui("labelLevelReward")).font_size = 20
	TextUtils.fitTextWidth(ui("labelLevelReward"), 433)
	TextUtils.fitTextWidth(ui("labelBtnRenew"), 97)
	if GC.MARKET == LangsConfig.CONFIG[LangsConfig.BR]:
		Utility._settings(ui("labelFinishAll")).font_size = 22
	elif GC.MARKET == LangsConfig.CONFIG[LangsConfig.TW]:
		Utility._settings(ui("labelFinishAll")).font_size = 17
	var imageTitle: Control = ui("imageTitle")
	if GC.MARKET == LangsConfig.CONFIG[LangsConfig.MM]:
		imageTitle.scale = Vector2(0.8, 0.8)
	elif GC.MARKET == LangsConfig.CONFIG[LangsConfig.TH]:
		imageTitle.scale = Vector2(0.9, 0.9)
	elif GC.DEFAULT_LANGUAGE == LangsConfig.RU:
		Utility._settings(ui("labelHintGift")).font_size = 15


func initState() -> void:
	setEmpty(true)
	ui("nodeHintGift").visible = false
	# Utility.reloadImageTexture(imageTitle, "title_nhiem_vu.png", SIZE.WIDTH, imagePannel.width * 0.7): fit the width
	var imageTitle: Control = ui("imageTitle")
	Utility.reloadImageTexture(imageTitle, "title_nhiem_vu.png")
	var maxW: float = (ui("imagePannel") as Control).size.x * 0.7
	if imageTitle.size.x > maxW:
		var h := imageTitle.size.y * maxW / imageTitle.size.x
		UIUtils.setCocosWidth(imageTitle, maxW)
		UIUtils.setCocosHeight(imageTitle, h)


## imageTitle.x/y = imageTitleBase.x/y (anchor points)
func alignTitle() -> void:
	var title: Control = ui("imageTitle")
	var base: Control = ui("imageTitleBase")
	title.position = base.position + base.pivot_offset - title.pivot_offset


func alignShowGift() -> void:
	var label: Control = ui("labelProgress2")
	UIUtils.setCocosX(label, (label.get_parent() as Control).size.x * 0.5)


# ──────────────────────── Refresh ────────────────────────

func refresh() -> void:
	removeAllItems()
	var data := QuestModuleData.getInstance()
	_quests = data.getShownQuests()
	setEmpty(_quests.size() == 0)
	reloadData()
	updatePrice(data.getTicketForRenew())
	var cost := data.getQuickFinishCost()
	_txtQuickFinishCost.setString(MeowUtils.formatNumber(cost, 6, true))
	_txtQuickFinishCost._icon.texture = ResMgr.getTexture(ItemUtils.getItemImage(data.getQuickFinishUnit()))
	ui("btnQuickFinish").visible = cost > 0
	ui("labelQuickFinish").visible = cost > 0
	(ui("labelRemain") as Label).text = Localization.text("txt_remain") + ": " + str(data.remainOfRefresh) + "/" + str(data.numOfRefresh)
	updateQuestProgress()


func reloadData() -> void:
	if not _tableViewItems.is_inside_tree():  # ScrollList builds its content in _ready
		reloadData.call_deferred()
		return
	_tableViewItems.clear_items()
	for quest in _quests:
		var cell := Control.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.custom_minimum_size = QuestItemWidget.SIZE
		cell.size = QuestItemWidget.SIZE
		var widget := QuestItemWidget.new()
		cell.add_child(widget)
		widget.position = QuestItemWidget.SIZE * 0.5
		widget.setData(quest)
		widget.runActionAppear()
		_tableViewItems.add_item(cell)


func removeAllItems() -> void:
	_tableViewItems.clear_items()
	_quests = []
	setEmpty(true)


func checkAndMemberShipPanel() -> void:
	var imagePannel: Control = ui("imagePannel")
	_pnlMemberShip = MemberShipBenefitContainer.create()
	_pnlMemberShip.visible = false
	_pnlMemberShip.scale = Vector2(0.8, 0.8)
	_pnlMemberShip.setBenefitID(MemberShipConstants.BENEFIT.REFRESH_QUEST)
	_pnlMemberShip.position = Vector2(imagePannel.size.x * 0.5, imagePannel.size.y * (1 - 0.78))  # cocos y up
	imagePannel.add_child(_pnlMemberShip)


## checkAndVipPanel: VipFeatureBox (QUEST_BONUS) at 77 % of the panel; the list (top-anchored) shrinks to 530 and
## the "all done" texts move down
func checkAndVipPanel() -> void:
	if not VipData.getInstance().isAvailable():
		return
	var imagePannel: Control = ui("imagePannel")
	_pnlVip = VipFeatureBox.create()
	_pnlVip.setType(VipConstants.BENEFIT_QUEST_BONUS)
	_pnlVip.position = Vector2(imagePannel.size.x * 0.5, imagePannel.size.y * (1 - 0.77))  # cocos y up
	imagePannel.add_child(_pnlVip)
	# adjust list view (cocos y -= dy with the top anchor: the top moves down, the bottom stays)
	var height := 530.0
	var area: Control = ui("listViewItems")
	var dy := area.size.y - height
	area.position.y += dy
	area.size.y = height
	_tableViewItems.size.y = height
	# adjust no quest (cocos y -= n: down)
	(ui("btnRenew") as Control).position.y += 20
	(ui("labelFinishAll") as Control).position.y += 120
	(ui("imageEmoFinishAll") as Control).position.y += 125
	(ui("labelRemain") as Control).position.y += 20


func setEmpty(empty: bool) -> void:
	ui("imageFinishAll").visible = empty
	_tableViewItems.visible = not empty
	updateMemberShip(empty)


func updateMemberShip(empty: bool) -> void:
	if _pnlMemberShip:
		_pnlMemberShip.visible = empty
	if _pnlVip:
		_pnlVip.position.y = (ui("imagePannel") as Control).size.y * (1 - (0.68 if empty else 0.77))


func updatePrice(price: int) -> void:
	var labelFinishAll: Label = ui("labelFinishAll")
	if price > 0:
		ui("btnRenew").visible = true
		ui("labelRemain").visible = true
		(ui("labelBtnRenewGem") as Label).text = str(price)
	else:
		labelFinishAll.text = Localization.text("txt_finish_all_quest_not_renew" if price == 0 else "txt_finish_all_quest")
		ui("btnRenew").visible = false
		ui("labelRemain").visible = false


# ──────────────────────── Buttons ────────────────────────

func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnRenew"):
		onBtnRenew()
	elif sender == ui("btnGift2"):
		showHintGift()
		hideTips()
	elif sender == ui("btnTips"):
		hideTips()
	elif sender == ui("btnQuickFinish"):
		onQuickFinishQuest()
	elif sender == ui("btnLevelReward"):
		if _isShowingTip:
			hideTips()
		else:
			var pos := GameUtils.getWorldPosition(ui("btnLevelReward"))
			pos.x -= 250
			pos.y += 45
			showTips(pos)


## showTips(worldPos): the TipUI (z 1000) on imagePannel
func showTips(pos: Vector2) -> void:
	var imagePannel: Control = ui("imagePannel")
	if Tips == null:
		Tips = TipUI.new()
		Tips.z_index = 1000
		imagePannel.add_child(Tips)
	Tips.position = GameUtils.toLocal(imagePannel, pos)
	Tips.runActionShow()
	_isShowingTip = true


func hideTips() -> void:
	_isShowingTip = false
	if Tips:
		Tips.runActionHide()


func onBtnCloseClicked() -> void:
	_onBtnCloseClicked()


func onBtnRenew() -> void:
	var info := LobbyModule.getInstance().getMyUserInfo()
	if info["ticket"] >= QuestModuleData.getInstance().getTicketForRenew():
		QuestModule.getInstance().sendQuestRenewRequest()
		ui("btnRenew").visible = false
		ui("labelRemain").visible = false
	else:
		showSuggestChargeDiamon()


func onQuickFinishQuest() -> void:
	var data := QuestModuleData.getInstance()
	QuestModule.getInstance().sendQuestQuickFinishRequest(data.getQuickFinishCost(), data.getQuickFinishUnit())


## out of gems: shoot fish (join a room) or buy more (the gem shop)
func showSuggestChargeDiamon() -> void:
	# TODO(GĐ3): SystemModule.showSystemAlertConfirm button texts TXT_SHOOT_FISH / TXT_BUY_MORE
	PopupManager.showPopupConfirm("quest_out_of_ticket", Localization.text("txt_bc_out_of_tickets"),
		"emo_9.png", func(): QuestUtils.checkAndJoinRoom(), func(): ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_DIAMOND))


## showHintGift: the 3 random weekly gifts pop up above the chest for 3.5 s
func showHintGift() -> void:
	if _isShowingHintGift:
		return
	_isShowingHintGift = true
	var node: Control = ui("nodeHintGift")
	node.visible = true
	node.scale = Vector2(0.1, 0.1)
	var t := node.create_tween()
	t.tween_property(node, "scale", Vector2(1.3, 1.3), 0.2)
	t.tween_property(node, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_hintTimer = get_tree().create_timer(3.5)
	var timer := _hintTimer
	timer.timeout.connect(func():
		if timer == _hintTimer and is_instance_valid(self):
			hideHintGift())
	var listGift := QuestModuleData.getInstance().getListGift()
	for i in 3:
		if i < listGift.size() and listGift[i]:
			(ui("labelAmountGift%d" % (i + 1)) as Label).text = MeowUtils.formatNumber(listGift[i]["amount"], 7, true)
			Utility.reloadImageTexture(ui("imageGift%d" % (i + 1)), getItemHintGift(listGift[i]["id"]))


func hideHintGift() -> void:
	var node: Control = ui("nodeHintGift")
	var t := node.create_tween()
	t.tween_property(node, "scale", Vector2.ZERO, 0.2)
	t.tween_callback(func(): _isShowingHintGift = false)


# ──────────────────────── Items ────────────────────────

func getItemIndex(id: int) -> int:
	for i in _quests.size():
		if _quests[i].getId() == id:
			return i
	return -1


func getItem(id: int) -> QuestItemWidget:
	for cell in _tableViewItems.get_items():
		var w := cell.get_child(0) as QuestItemWidget
		if w and w.getId() == id:
			return w
	return null


## removeItem(id): gift box flies to the weekly chest, the row fades, then the list closes the gap
func removeItem(id: int) -> void:
	var item := getItem(id)
	if item == null:
		return
	createAnimGift(item.getPosGift())
	var index := getItemIndex(id)
	if index >= 0:
		_quests.remove_at(index)
	var duration := item.runActionDisappearItem()
	var cell := item.get_parent() as Control
	get_tree().create_timer(duration).timeout.connect(func():
		if is_instance_valid(self):
			_reloadQuestsAfterClaim(cell))


func _reloadQuestsAfterClaim(cell: Control) -> void:
	if is_instance_valid(cell):
		_tableViewItems.remove_item(cell)
	setEmpty(_quests.size() <= 0)


# ──────────────────────── Weekly progress ────────────────────────

func updateQuestProgress() -> void:
	var data := QuestModuleData.getInstance()
	var cur := data.weekly
	var max1 := data.max1
	var max2 := data.max2
	var node: Control = ui("nodeProgressGift")
	if max1 == max2 and max1 == 0:
		node.visible = false
		return
	(ui("LoadingBarProgress") as Range).value = cur * 100.0 / max1
	(ui("labelProgress2") as Label).text = str(cur) + "/" + str(max1)
	curSpriteButton = getSpriteBtn(max1 + max2 / 10.0)
	UIUtils.loadButtonTextures(ui("btnGift2"), curSpriteButton, curSpriteButton, curSpriteButton)
	var parentW: float = (node.get_parent() as Control).size.x
	if cur >= max1 and cur >= max2:
		UIUtils.setCocosX(node, parentW * 0.5)
		ui("btnGift2").visible = false
	else:
		UIUtils.setCocosX(node, parentW * 0.4643)


func getdPer() -> float:
	return ((ui("btnGift2") as Control).size.x * 0.41) / ((ui("imageBGProgress") as Control).size.x * 0.9)


static func getSpriteBtn(value: float) -> String:
	if value >= 190:
		return "QuestChest_03.png"
	elif value >= 70:
		return "QuestChest_02.png"
	return "QuestChest_01.png"


func updateTextProgress() -> void:
	(ui("labelProgress2") as Label).text = str(oldValue) + "/" + str(oldMax2)
	var per := float(oldValue) / oldMax1 if oldMax1 > 0 else 0.0
	var bar: Range = ui("LoadingBarProgress")
	if oldMax1 == oldMax2:
		bar.value = per * (1.0 - getdPer()) * 100
	else:
		bar.value = per * (0.5 - getdPer()) * 100


## receiveGift(gifts) (QUEST_WEEKLY): played when the claimed quest's gift box reaches the chest
func receiveGift(p_gifts: Array) -> void:
	if p_gifts.is_empty():
		return
	gifts = p_gifts
	var data := QuestModuleData.getInstance()
	oldValue = data.weekly + 1
	oldMax1 = data.max1
	oldMax2 = data.max2


## createAnimGift(posFrom): green gift box (world point) moves to the chest in 0.35 s
func createAnimGift(posFrom: Vector2) -> void:
	if not ui("nodeProgressGift").visible:
		return
	var gift := _sprite("giftbox_green.png")
	add_child(gift)
	gift.scale = Vector2(1.2, 1.2)
	gift.position = _worldToLocal(posFrom) - gift.pivot_offset
	var to := _worldToLocal(GameUtils.getWorldPosition(ui("btnGift2"))) - gift.pivot_offset
	var t := gift.create_tween()
	t.tween_property(gift, "position", to, 0.35)
	t.tween_callback(func():
		if gifts.is_empty():
			updateQuestProgress()
		else:
			updateTextProgress()
		effectReceiveGift())
	t.tween_callback(gift.queue_free)


## effectReceiveGift: dark layer + the chest bounces, then the gifts pop out (createEffectGift)
func effectReceiveGift() -> void:
	if gifts.is_empty() or get_node_or_null("backGroundGift"):
		return
	var bg := _blackLayer(180)
	bg.name = "backGroundGift"
	bg.z_index = 90
	add_child(bg)
	var btn: Control = ui("btnGift2")
	btn.visible = true
	var pos := GameUtils.getWorldPosition(btn)
	var anim := createAnimChest(pos)
	anim.name = "effectChest"
	anim.z_index = 100
	add_child(anim)


## createAnimChest(pos): squash / stretch / jump of the chest frame (30 fps timeline), fades after 13 frames
func createAnimChest(pos: Vector2) -> Control:
	var gift := _sprite(curSpriteButton)
	# anchor (0.5, 0) at (pos.x, pos.y - 35.5)
	gift.pivot_offset = Vector2(gift.size.x * 0.5, gift.size.y)
	var place := func(p: Vector2) -> Vector2: return _worldToLocal(p) - gift.pivot_offset
	gift.position = place.call(Vector2(pos.x, pos.y - 35.5))
	var f := 1 / 30.0
	var t := gift.create_tween().set_parallel(true)
	t.tween_property(gift, "modulate:a", 0.0, 12 * f).set_delay(13 * f)
	var ts := gift.create_tween()
	ts.tween_property(gift, "scale", Vector2(1.3, 0.8), 10 * f)
	ts.tween_property(gift, "scale", Vector2(0.8, 1.3), 5 * f)
	ts.tween_property(gift, "scale", Vector2(0.95, 1.05), 5 * f)
	var tp := gift.create_tween()
	tp.tween_property(gift, "position", place.call(Vector2(pos.x, pos.y - 40.5)), 10 * f)
	tp.tween_property(gift, "position", place.call(Vector2(pos.x, pos.y + 29.5)), 10 * f)
	tp.tween_interval(5 * f)
	tp.tween_callback(effectChestCallback)
	return gift


func effectChestCallback() -> void:
	var chest := get_node_or_null("effectChest")
	if chest:
		chest.queue_free()
	createEffectGift()


## inverseOriginal(result, bonus): the amount before round(orig * (1 + bonus / 100)) (search around the rounding)
static func inverseOriginal(result: float, bonus: float) -> float:
	var factor := 1 + bonus / 100.0
	var lower := floori((result - 0.5) / factor)
	var upper := ceili((result + 0.5) / factor)
	for orig in range(lower, upper + 1):
		if roundf(orig * factor) == result:
			return orig
	return roundf(result / factor)


## createEffectGift: QuestGift per weekly gift jumping to a row at 65 % height; tap (after 0.5 s) or 5 s ends it
## amounts split into basic / VIP (QUEST_BONUS) / reborn (rebornRewardBuff, QUEST_REBORN_BONUS_ITEM only)
func createEffectGift() -> void:
	var vipBonus := VipData.getInstance().getVipBenefitBonusValue(VipConstants.BENEFIT_QUEST_BONUS)
	var rebornRewardBonus := float(LobbyModule.getInstance().getMyUserInfo().get("rebornRewardBuff", 0))
	var win := GameUtils.getWinSize(self)
	var w := 0.0
	var glowTex := ResMgr.getTexture("wheel_eff_congrate2.png")
	if glowTex:
		w = glowTex.get_size().x  # glow.width: content size, the 1.7 scale is not counted
	var bgPos := GameUtils.getWorldPosition(ui("imageBGProgress"))
	bgPos.y += 100
	var bx := win.x * 0.5
	nodeGifts = []
	for i in gifts.size():
		var id: int = gifts[i]["itemID"]
		var amount: int = gifts[i]["itemAmount"]
		var item := QuestGift.create(id, amount, Vector2(bgPos.x, win.y * 0.65 + 20), Vector2(bx + w * i, win.y * 0.65 - 30))
		item.z_index = 100
		add_child(item)
		item.startAt(bgPos)
		var bonus := vipBonus
		var hasRebornBonus := false
		if QuestConstants.QUEST_REBORN_BONUS_ITEM.has(id):
			bonus += rebornRewardBonus
			hasRebornBonus = true
		var originalAmount := float(amount)
		var vipBonusAmount := 0.0
		if bonus > 0:
			originalAmount = inverseOriginal(amount, bonus)
			vipBonusAmount = roundf(originalAmount * vipBonus * 0.01)
			if not hasRebornBonus:
				vipBonusAmount = amount - originalAmount
			item.setMainAmount(amount)
		item.setBasicAmount(originalAmount)
		if originalAmount != amount:
			if vipBonusAmount > 0:
				item.setVIPAmount(vipBonusAmount)
			if rebornRewardBonus > 0:
				item.setRebornAmount(amount - originalAmount - vipBonusAmount)
		nodeGifts.append(item)
	gifts = []
	var old := get_node_or_null("backGroundGift")
	if old:
		old.queue_free()
	var blackLayer := _blackLayer(180)
	blackLayer.name = "backGroundGift2"
	blackLayer.z_index = 90
	add_child(blackLayer)
	var label := Utility.createText(Localization.text("wheel_text_congrate"), 45)
	Utility.setOutline(label, Color8(111, 72, 0), 2)
	label.z_index = 101
	add_child(label)
	label.position = Vector2(win.x * 0.5, win.y * (1 - 0.78)) - label.get_minimum_size() * 0.5
	_effectWeeklyGiftFinished = false
	var functionFinish := func():
		if _effectWeeklyGiftFinished:
			return
		_effectWeeklyGiftFinished = true
		curSpriteButton = ""
		blackLayer.queue_free()
		label.queue_free()
		for g in nodeGifts:
			if is_instance_valid(g):
				g.queue_free()
		nodeGifts = []
		updateQuestProgress()
	get_tree().create_timer(5).timeout.connect(func():
		if is_instance_valid(self):
			functionFinish.call())
	allowSkip = false
	get_tree().create_timer(0.5).timeout.connect(func(): allowSkip = true)
	blackLayer.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and allowSkip:
			functionFinish.call())


static func getItemHintGift(itemID: int) -> String:
	match itemID:
		ItemConstants.ITEM_ID.GOLD:
			return "common_small_gold.png"
		ItemConstants.ITEM_ID.GEM:
			return "common_small_diamond.png"
		ItemConstants.ITEM_ID.MEDAL:
			return "icon_medal_small.png"
	return "common_small_gold.png"


# ──────────────────────── Helpers ────────────────────────

func _worldToLocal(world: Vector2) -> Vector2:
	return GameUtils.toLocal(self, world)


func _sprite(frame: String) -> TextureRect:
	var s := TextureRect.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.texture = ResMgr.getTexture(frame)
	s.size = s.texture.get_size() if s.texture else Vector2.ZERO
	s.pivot_offset = s.size * 0.5
	return s


func _blackLayer(alpha: int) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, alpha / 255.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	return bg

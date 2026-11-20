## QuestItemWidget — ported from src/game/quest/view/QuestItemWidget.js (layout Ccs.QuestItemWidget, 496×139)
## One quest row: icon, progress, description, up to 3 rewards (right aligned), status arrow / gift box.
## Tap: claim when finished, else go to where the quest is done (QuestUtils.goToByQuestAction) and close the layer.
## The node's origin is the row centre (the layout root has no size); QuestLayer puts it at SIZE / 2 of its row.
## Offer coupon rewards: OfferCouponRewardItem (tap: QuestLayer.showCouponHint).
class_name QuestItemWidget
extends BaseNode

const SIZE := Vector2(496, 139)

var id := -111
var type: int = QuestConstants.QUEST_TYPE.NORMAL
var status: int = QuestConstants.QUEST_STATUS.PROCESSING
var actionId := -111
var itemId := -111
var rewardRightPosition := 0.0  # Cocos x of imageReward02
var listImageReward: Array = []
var listImageRewardIcon: Array = []
var listImageRewardBase: Array = []
var listLabelReward: Array = []
var _daily_pearl_reward: Label


func _init() -> void:
	super()
	syncAllChild(Ccs.QuestItemWidget)
	custom_minimum_size = SIZE
	initState()
	localize()
	var labelDescription: Label = ui("labelDescription")
	if GC.MARKET == LangsConfig.CONFIG[LangsConfig.MM]:
		Utility._settings(labelDescription).font_size = 17
	elif GC.MARKET == LangsConfig.CONFIG[LangsConfig.TH]:
		Utility._settings(labelDescription).font_size = 16
	elif GC.DEFAULT_LANGUAGE == LangsConfig.RU or GC.DEFAULT_LANGUAGE == LangsConfig.SA:
		Utility._settings(labelDescription).font_size = 18
	# initPressableWidget(pnlRoot, onPressed): pass so the list still drags (the tap is the list's item_clicked);
	# its press feedback is played here
	var pnl: Control = ui("pnlRoot")
	pnl.mouse_filter = Control.MOUSE_FILTER_PASS
	pnl.gui_input.connect(_onRootInput)


func localize() -> void:
	if GC.DEFAULT_LANGUAGE == LangsConfig.SA:
		(ui("labelDescription") as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for n in ["labelReward00", "labelReward01", "labelReward02", "labelProcess"]:
		Utility.setOutline(ui(n), Color8(176, 89, 6), 2)
	Utility._settings(ui("labelProcess")).font = Utility.getNumberFont()


func initState() -> void:
	for i in 3:
		listImageReward.append(ui("imageReward0%d" % i))
		listImageRewardIcon.append(ui("imageRewardIcon0%d" % i))
		listImageRewardBase.append(ui("imageRewardBase0%d" % i))
		listLabelReward.append(ui("labelReward0%d" % i))
	setProcess(0, 0)
	setDescription("")
	setListItems([])
	setStatus(QuestConstants.QUEST_STATUS.PROCESSING)
	rewardRightPosition = _anchorX(ui("imageReward02"))


## setData(quest)
func setData(quest: Quest) -> void:
	setId(quest.getId())
	setIcon(quest.getIcon())
	setProcess(quest.getCurrentProcess(), quest.getTotalProcess())
	setDescription(quest.getDescription())
	setListItems(quest.getListItems())
	setType(quest.getType())
	setStatus(quest.getStatus())
	setActionId(quest.getActionId())
	setItemId(quest.getItemId())
	_update_daily_pearl_reward(QuestModule.getInstance().daily_pearl_reward(quest))


func _update_daily_pearl_reward(amount: int) -> void:
	var description := ui("labelDescription") as Label
	if amount > 0 and not is_instance_valid(_daily_pearl_reward):
		_daily_pearl_reward = Utility.createText("", 15)
		_daily_pearl_reward.name = "DailyBlackPearlReward"
		_daily_pearl_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_daily_pearl_reward.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_daily_pearl_reward.position = Vector2(80, 94)
		_daily_pearl_reward.size = Vector2(150, 24)
		Utility.setTextColor(_daily_pearl_reward, Color("#fff3a5"))
		Utility.setOutline(_daily_pearl_reward, Color("#391746"), 1)
		(ui("pnlRoot") as Control).add_child(_daily_pearl_reward)
	description.offset_bottom = 28.0 if amount > 0 else 55.0
	if is_instance_valid(_daily_pearl_reward):
		_daily_pearl_reward.text = "+%d Ngọc Trai Đen" % amount
		_daily_pearl_reward.visible = amount > 0


func refresh() -> void:
	var quest := QuestModuleData.getInstance().getQuest(id)
	if quest:
		setData(quest)


## the row tap (ScrollList item_clicked -> QuestLayer)
func onPressed() -> void:
	if status == QuestConstants.QUEST_STATUS.FINISHED:
		QuestModule.getInstance().sendQuestClaimResquest(id)
		return
	QuestUtils.goToByQuestAction(actionId, itemId)
	var questLayer = QuestModule.getInstance().getQuestLayer()
	if questLayer:
		questLayer.onBtnCloseClicked()


var _pressTween: Tween = null


## AnimationUtils.addPressAnimation (initPressableWidget): on TOUCH_BEGAN the row scales to 0.9 and back (0.1 s + 0.1 s)
## with the click sound, before any answer of the server. One finger = one press: the emulated mouse press when the
## touch is emulated as mouse (ScrollList._isOwnPointer), else the first finger's touch.
func _onRootInput(e: InputEvent) -> void:
	var pressed := false
	if e is InputEventMouseButton:
		pressed = e.pressed and e.button_index == MOUSE_BUTTON_LEFT
	elif e is InputEventScreenTouch:
		pressed = e.pressed and e.index == 0 and not Input.is_emulating_mouse_from_touch()
	if pressed:
		playPressAnimation()


func playPressAnimation() -> void:
	var pnl: Control = ui("pnlRoot")
	if pnl.mouse_filter == Control.MOUSE_FILTER_IGNORE:  # disappearing (claimed)
		return
	if _pressTween and _pressTween.is_valid():
		_pressTween.kill()
	_pressTween = pnl.create_tween()
	_pressTween.tween_property(pnl, "scale", Vector2(0.9, 0.9), 0.1)
	_pressTween.tween_property(pnl, "scale", Vector2.ONE, 0.1)
	Sound.playSoundEffect(SoundEffects.button_click)


func getId() -> int:
	return id


## 10 / 550 of the row (550: design width of the button)
func getItemMargin() -> float:
	return 10.0 / 550.0 * (ui("pnlRoot") as Control).size.x


func hasItemVisible() -> bool:
	for item in listImageReward:
		if item and item.visible:
			return true
	return false


func setId(v: int) -> void:
	id = v


## setIcon(icon): texture size, scaled to fit the icon base (5 px margin), centred on it
func setIcon(icon: String) -> void:
	if icon == "":
		return
	var img: TextureRect = ui("imageIcon")
	var tex := ResMgr.getTexture(icon)
	if tex == null:
		return
	img.texture = tex
	_resizeKeepAnchor(img, tex.get_size())
	var base: Control = ui("imageIconBase")
	img.scale = Vector2.ONE * minf((base.size.x - 5) / tex.get_size().x, (base.size.y - 5) / tex.get_size().y)


func setProcess(current: int, total: int) -> void:
	(ui("labelProcess") as Label).text = MeowUtils.formatNumber(current, 4, true) + "/" + MeowUtils.formatNumber(total, 4, true)


func setDescription(description: String) -> void:
	(ui("labelDescription") as Label).text = description


## setItemImage(index, image): texture size, width = 80 % of the (scaled) reward base
func setItemImage(index: int, image: String) -> void:
	if index >= listImageRewardIcon.size():
		return
	var itemImage: TextureRect = listImageRewardIcon[index]
	var tex := ResMgr.getTexture(image)
	if tex == null:
		return
	itemImage.texture = tex
	_resizeKeepAnchor(itemImage, tex.get_size())
	var base: Control = ui("imageRewardBase00")
	var targetWidth := base.size.x * base.scale.x * 0.8
	itemImage.scale = Vector2.ONE * (targetWidth / tex.get_size().x)


## + VIP quest bonus + reborn reward buff (UserInfo.getRebornRewardBuff, QUEST_REBORN_BONUS_ITEM only)
func setItemAmount(index: int, amount: float, itemId: int) -> void:
	if index >= listLabelReward.size():
		return
	var label: Label = listLabelReward[index]
	amount = applyRewardBonus(amount, itemId)
	label.text = MeowUtils.formatNumber(amount, 5, true)
	Utility._settings(label).font = Utility.getNumberFont() if GC.DEFAULT_LANGUAGE == LangsConfig.VN else Utility.getDefaultFont()


## JS setItemAmount's bonus: round(amount * (1 + bonus / 100))
static func applyRewardBonus(amount: float, itemId: int) -> float:
	var bonus := VipData.getInstance().getVipBenefitBonusValue(VipConstants.BENEFIT_QUEST_BONUS)
	if QuestConstants.QUEST_REBORN_BONUS_ITEM.has(itemId):
		bonus += float(LobbyModule.getInstance().getMyUserInfo().get("rebornRewardBuff", 0))
	if bonus > 0:
		amount = roundf(amount * (1 + bonus / 100.0))
	return amount


func setListItems(items: Array) -> void:
	hideAllItems()
	for i in maxi(items.size(), QuestConstants.MAX_REWARD_ITEMS):
		if i < items.size() and items[i]:
			setItemRewardAtIndex(i, items[i])
	relayoutItems()


func setItemRewardAtIndex(index: int, item: Dictionary) -> void:
	if index >= listImageReward.size():
		return
	var itemSlot: Control = listImageReward[index]
	itemSlot.visible = true
	var itemId: int = item["id"]
	var couponReward := itemSlot.get_node_or_null("couponReward") as OfferCouponRewardItem
	if couponReward:
		couponReward.visible = false
	if ItemsManager.getInstance().getItemCategory(itemId) == ItemConstants.CATEGORY.OFFER_COUPON:
		# the magic wand reward (OfferCouponRewardItem, centred, the reward base's size), its duration as the amount
		if couponReward == null:
			couponReward = OfferCouponRewardItem.create()
			couponReward.name = "couponReward"
			itemSlot.add_child(couponReward)
			var base: Control = ui("imageRewardBase00")
			var w := base.size.x * base.scale.x
			couponReward.setDesignSize(Vector2(w, w))
			couponReward.hideTxtAmount()
			couponReward.setPressedCallback(func(widget):
				var questLayer = QuestModule.getInstance().getQuestLayer()
				if is_instance_valid(questLayer) and questLayer.has_method(&"showCouponHint"):
					questLayer.showCouponHint(widget))
			couponReward.position = itemSlot.size * 0.5  # alignCenter
		couponReward.setCoupon(itemId, item["amount"])
		couponReward.visible = true
		listImageRewardBase[index].visible = false
		(listLabelReward[index] as Label).text = OfferManager.getInstance().formatCouponDuration(item["amount"])
	else:
		listImageRewardBase[index].visible = true
		setItemImage(index, ItemUtils.getItemImage(itemId))
		setItemAmount(index, item["amount"], itemId)
	TextUtils.fitTextWidth(listLabelReward[index], 70)


func setType(t: int) -> void:
	type = t


func setStatus(s: int) -> void:
	status = s
	var itemTexture := QuestConstants.getQuestItemTexture(type, s)
	if itemTexture != "":
		UIUtils.loadTexture(ui("_imgBg"), itemTexture)
	var statusTexture := QuestConstants.getStatusTexture(type, s)
	if statusTexture != "":
		var img: TextureRect = ui("imageStatus")
		var tex := ResMgr.getTexture(statusTexture)
		if tex:
			img.texture = tex
			_resizeKeepAnchor(img, tex.get_size())
	Utility.setTextColor(ui("labelDescription"), QuestConstants.getTextColor(type, s))


func setActionId(a: int) -> void:
	actionId = a
	(ui("imageIcon") as Control).rotation_degrees = -45.0 if a == QuestConstants.QUEST_ACTION.GUN_CATCH else 0.0


func setItemId(v: int) -> void:
	itemId = v


## runActionAppear(delay): visible, full size (BaseNode signature)
func runActionAppear(_node = null, _callback: Callable = Callable()) -> void:
	var pnl: Control = ui("pnlRoot")
	pnl.modulate.a = 1.0
	pnl.scale = Vector2.ONE


## runActionDisappear (QuestActions.getActionQuestItemDisappear): fade out 0.1 s, wait 0.2 s; returns the duration
func runActionDisappearItem() -> float:
	var pnl: Control = ui("pnlRoot")
	pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := pnl.create_tween()
	t.tween_property(pnl, "modulate:a", 0.0, 0.1)
	t.tween_interval(0.2)
	return 0.3


func hideAllItems() -> void:
	for item in listImageReward:
		if item:
			item.visible = false


## rewards right aligned on imageReward02
func relayoutItems() -> void:
	var base: Control = ui("imageRewardBase00")
	var itemWidth := base.size.x * base.scale.x
	var margin := getItemMargin()
	var count := 0
	for item in listImageReward:
		if item and item.visible:
			count += 1
	if count == 0:
		return
	var x := rewardRightPosition - (count - 1) * itemWidth - (count - 1) * margin
	for item in listImageReward:
		if item and item.visible:
			var c := item as Control
			var wd := c.offset_right - c.offset_left
			c.anchor_left = 0
			c.anchor_right = 0
			c.offset_left = x - c.pivot_offset.x
			c.offset_right = c.offset_left + wd
			x += itemWidth + margin


## getPosGift: world (Cocos) position of the status icon
func getPosGift() -> Vector2:
	return GameUtils.getWorldPosition(ui("imageStatus"))


func getPosSpecialGift() -> Vector2:
	return GameUtils.getWorldPosition(ui("imageReward02"))


func isSpecial() -> bool:
	return type == QuestConstants.QUEST_TYPE.SPECIAL


## Cocos x of a node placed on a single horizontal anchor (valid before the layout is in the tree)
func _anchorX(n: Control) -> float:
	return n.anchor_left * (ui("pnlRoot") as Control).size.x + n.offset_left + n.pivot_offset.x


## content size change of an image (ImageView autosize) keeping its anchor point (pivot) in place
static func _resizeKeepAnchor(node: Control, sz: Vector2) -> void:
	var anchorPos := node.position + node.pivot_offset
	var ratio := node.pivot_offset / node.size if node.size.x > 0 and node.size.y > 0 else Vector2(0.5, 0.5)
	node.size = sz
	node.pivot_offset = sz * ratio
	node.position = anchorPos - node.pivot_offset

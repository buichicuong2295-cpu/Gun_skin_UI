## GuildQuestPopup — ported from src/game/guild/view/guild-quest/GuildQuestPopup.js (GuildQuestPopup, layout
## Ccs.GuildQuestPopup; + ck.CountdownTimer, ItemHintDelegate): the quests to choose from (ccui.ListView -> ScrollList),
## the refresh countdown, quests left today, the offer coupon a quest gives (while some are left today).
## Choosing a quest asks the server (GUILD_QUEST_SELECT); the popup closes on the SELECT_QUEST update (BUY_ITEM quests
## in free mode open the quick buy). Hiding flies into the guild quest icon when there is one.
## GuildQuestContributePopup.gd (the guild lobby's quest + contribute screen) extends it with its own layout.
class_name GuildQuestPopup
extends PopupBehavior

const QT := GuildConstants.QUEST_TYPE

var _questWidgets: Array = []  # GuildQuestItemWidget
var _questData: GuildQuestData = null
var _listQuestTop := 0.0  # the list's offset_top (the layout's; its bottom stays where it is)
var _scroll: ScrollList = null
var _countdown: GuildQuestUi.Countdown = null
var _hint: ItemHintDelegate = null
var _couponRewardItem = null  # GuildQuestUi.CouponRewardItem
var _hasCouponInfo := false


static func create() -> GuildQuestPopup:
	return GuildQuestPopup.new()


## showLayer(parent): the popup over `parent` (default: the running scene) with my guild's quests
static func showLayer(parent: Node = null) -> GuildQuestPopup:
	var questData := GuildManager.getInstance().getQuestData()
	var popup := PopupManager.showLayerClass(GuildQuestPopup, "", false, parent) as GuildQuestPopup
	GuildQuestPopup.sendClientLog("GuildQuestListPopup")
	if popup:
		popup.setData(questData)
	return popup


static func sendClientLog(popupName: String) -> void:
	var sm := SystemModule.getInstance()
	if sm.has_method(&"sendClientLogRequest"):
		sm.call(&"sendClientLogRequest", popupName)


## the converted layout of this popup (GuildQuestContributePopup has its own)
func _layoutName() -> String:
	return "GuildQuestPopup"


func _layoutPath() -> String:
	return Ccs.GuildQuestPopup


func _init() -> void:
	super()
	syncAllChild(_layoutPath())
	GuildQuestUi.applyTextures(self, _layoutName())
	_initUI()


func _ready() -> void:
	super()
	_initEvents()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


func _initEvents() -> void:
	EventBus.addListenerToNode(self, CustomEvent.GUILD_QUEST_UPDATE, _onQuestUpdated)


func _initUI() -> void:
	_initPopup()
	if hasUi("_imgPopup"):
		(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	var list: Control = ui("_listViewQuest")
	_listQuestTop = list.offset_top
	_scroll = ScrollList.new()
	_scroll.size = list.size
	_scroll.separation = 5
	_scroll.item_align = ScrollList.ItemAlign.CENTER
	list.add_child(_scroll)
	list.resized.connect(func(): _scroll.size = list.size)
	_countdown = GuildQuestUi.Countdown.new(self, ui("_txtTimeLeft"))
	_hint = ItemHintDelegate.new(ui("_layoutPopup"), 10)
	# the coupon info is built on demand in JS (createLayoutCouponInfo)
	ui("_layoutCouponInfo").visible = false
	_couponRewardItem = GuildQuestUi.CouponRewardItem.create(ui("_couponRewardItem"))


func setData(questData: GuildQuestData) -> void:
	_questData = questData
	setQuests(questData.getQuests())
	setExpireTime(questData.getRefreshTime())
	setLimitData(questData.getDailyCount(), questData.getLimitPerDay())
	refreshOfferCouponInfo()


## ck.CountdownTimer.setExpireTime (seconds)
func setExpireTime(seconds: float) -> void:
	_countdown.setExpireTime(seconds)


func _checkExtraRewards(extraRewards: Array) -> void:
	var coupon = GuildManager.getInstance().getCouponFromRewards(extraRewards)
	if coupon != null:
		_initOfferCouponInfo(coupon)


func refreshOfferCouponInfo() -> void:
	if _questData == null:
		return
	var remainCoupon := _questData.getRemainAvailableOfferCoupon()
	if remainCoupon > 0:
		_checkExtraRewards(_questData.getExtraRewards())
	elif _hasCouponInfo:
		_hasCouponInfo = false
		ui("_layoutCouponInfo").visible = false
		(ui("_listViewQuest") as Control).offset_top = _listQuestTop


func createLayoutCouponInfo() -> void:
	ui("_layoutCouponInfo").visible = true


func _initOfferCouponInfo(coupon: Dictionary) -> void:
	createLayoutCouponInfo()
	var amount := float(coupon.get("amount", 0))
	var amountStrHtml := "<font size=25 color=#FBEF3E>%s</font>" % StrUtils._str(amount)
	var couponNameHtml := "<font size=25 color=#FBEF3E>%s</font>" % Localization.text("txt_offer_coupon")
	var s := Localization.text("txt_offer_coupon_guild_description").replace("{amount}", amountStrHtml) \
		.replace("{coupon}", couponNameHtml)
	var desc = ui("_txtDescription")
	if desc is HtmlText:
		(desc as HtmlText).setString(s)
	elif desc is Label:
		(desc as Label).text = s
	var couponH: float = (ui("_layoutCouponInfo") as Control).size.y
	if not _hasCouponInfo:
		# Cocos (anchor at the top): y -= couponH - 5, height -= couponH - 5: the top moves down, the bottom stays
		(ui("_listViewQuest") as Control).offset_top = _listQuestTop + couponH - 5
	_hasCouponInfo = true
	var itemId := int(coupon.get("itemId", 0))
	_couponRewardItem.setCoupon(itemId, amount, true)
	_couponRewardItem.setPressedCallback(func(rewardItem): _hint.showItemHintAtNode(itemId, 3, rewardItem, 10))


func setQuests(quests: Array) -> void:
	_scroll.clear_items()
	_questWidgets = []
	var nQuest := quests.size()
	ui("_layoutEmptyQuest").visible = nQuest <= 0
	ui("_listViewQuest").visible = nQuest > 0
	if nQuest <= 0:
		return
	for quest in quests:
		var widget := GuildQuestItemWidget.create()
		_scroll.add_item(widget)
		widget.setData(quest)
		widget.setPressAcceptCallback(onSelectQuest)
		widget.setPressItemCallback(onPressItem)
		_questWidgets.append(widget)


func getQuestWidgets() -> Array:
	return _questWidgets


func onPressItem(itemWidget: GuildItemReward) -> void:
	var itemData := itemWidget.getData()
	_hint.showItemHintAtNode(itemData.getID(), 4, itemWidget, 10)


func setLimitData(dailyCount: int, limitPerDay: int) -> void:
	var remain := limitPerDay - dailyCount
	(ui("_txtLimit") as Label).text = Localization.text("txt_guild_quest_remain_time").replace("{x}", str(remain))


func onSelectQuest(questWidget: GuildQuestItemWidget) -> void:
	var questData := GuildManager.getInstance().getQuestData()
	if questData.getDailyCount() >= questData.getLimitPerDay():
		PopupManager.popupInform(Localization.text("txt_guild_quest_reach_limit"), "emo_2.png")
		return
	var questItemData := questWidget.getData()
	GuildManager.getInstance().requestDoQuest(questItemData.getQuestId())
	questWidget.disableSelectForSeconds(2)


## playAnimHide: shrink into the guild quest icon when there is one
func playHideAnimation(callback: Callable) -> void:
	var questIcon = GuildManager.getInstance().getQuestIcon()
	if questIcon == null or not is_instance_valid(questIcon) or not (questIcon as CanvasItem).is_visible_in_tree():
		super(callback)
		return
	var rootNode := ovr_rootNode()
	var parent := rootNode.get_parent() as CanvasItem
	var iconCenter: Vector2 = (questIcon as CanvasItem).get_global_transform() * \
		((questIcon as Control).pivot_offset if questIcon is Control else Vector2.ZERO)
	var target: Vector2 = parent.get_global_transform().affine_inverse() * iconCenter - rootNode.pivot_offset
	var t := rootNode.create_tween()
	t.tween_property(rootNode, "scale", Vector2.ZERO, 0.3)
	t.parallel().tween_property(rootNode, "position", target, 0.3)
	t.tween_callback(func():
		if is_instance_valid(questIcon):
			_scaleUpDown(questIcon)
		callback.call())
	if _bgr:
		_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)


## AnimationUtils.scaleUpDown(node, ..., 1.1)
static func _scaleUpDown(node: Control) -> void:
	var base := node.scale
	var t := node.create_tween()
	t.tween_property(node, "scale", base * 1.1, 0.1)
	t.tween_property(node, "scale", base, 0.1)


func _onQuestUpdated(data) -> void:
	var updateType := int(data.get("updateType", 0)) if data is Dictionary else 0
	if updateType == GuildConstants.QUEST_UPDATE_TYPE.SELECT_QUEST:
		_openQuickBuyIfNeeded(data.get("quest"))
		hide_popup()


func _openQuickBuyIfNeeded(quest) -> void:
	if quest == null or not ScreenMgr.isInFreemodeScreen():
		return
	var questAction: int = quest.questTypeToAction(quest.getType())
	if questAction != QuestConstants.QUEST_ACTION["BUY_ITEM"]:
		return
	QuestUtils.goToByQuestAction(questAction, quest.getExtraId())

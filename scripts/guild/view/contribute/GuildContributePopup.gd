## GuildContributePopup — ported from src/game/guild/view/guild-contribute/GuildContributePopup.js
## (GuildContributePopup, layout Ccs.GuildContributePopup; + ItemHintDelegate): contribute to my guild: its level and
## exp bar, the contributions (ccui.ListView -> ScrollList of GuildContributeWidget), "x/y times left today"; the
## guild's weekly exp goal widget at the window top while it is not reached. A contribution checks today's limit and
## gold / gem, then GUILD_CONTRIBUTE; on success the points fly from the button to the xp icon and the bar animates.
## Registered as GuildManager's contribute popup while in the tree. GuildContributeIcon (same JS file) is
## GuildContributeIcon.gd.
class_name GuildContributePopup
extends PopupBehavior

var _contributeWidgets: Array = []  # GuildContributeWidget
var _contributeData: GuildContributeConfigData = null
var _lastPressedContributeWidget: GuildContributeWidget = null
var _scroll: ScrollList = null
var _hint: ItemHintDelegate = null
var _nodeWeeklyContribute: Control = null
var _level := -1
var _currentExp := 0.0
var _nextExp := 0.0


static func create() -> GuildContributePopup:
	return GuildContributePopup.new()


static func showPopup() -> GuildContributePopup:
	var popup := PopupManager.showLayerClass(GuildContributePopup) as GuildContributePopup
	GuildQuestPopup.sendClientLog("GuildContributePopup")
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildContributePopup)
	GuildQuestUi.applyTextures(self, "GuildContributePopup")
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_hint = ItemHintDelegate.new(ui("_layoutPopup"), 10)
	var list: Control = ui("_listView")
	_scroll = ScrollList.new()
	_scroll.size = list.size
	_scroll.separation = 6
	_scroll.item_align = ScrollList.ItemAlign.CENTER
	list.add_child(_scroll)
	_initWeeklyContribute()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


## onEnter
func _ready() -> void:
	super()
	# the weekly widget sits 10 px under the window top
	if _nodeWeeklyContribute:
		var h := _weeklyHeight()
		var parent := _nodeWeeklyContribute.get_parent() as Control
		var center := parent.get_global_transform().affine_inverse() * Vector2(GameUtils.getWinSize(self).x * 0.5, 10 + h * 0.5)
		_nodeWeeklyContribute.position.y = center.y - _nodeWeeklyContribute.pivot_offset.y
	syncData()
	GuildManager.getInstance().setContributePopup(self)
	_initEvents()


func _exit_tree() -> void:
	if GuildManager.getInstance().getContributePopup() == self:
		GuildManager.getInstance().setContributePopup(null)


func _initWeeklyContribute() -> void:
	var placeholder: Control = ui("_nodeWeeklyContribute")
	_nodeWeeklyContribute = placeholder
	var cls := GuildQuestUi.globalClass("GuildWeeklyContributeWidgetBig")
	if cls and cls.has_method(&"adoptFrom"):  # the guild-lobby group's widget takes the layout's instance over
		var widget = cls.call(&"adoptFrom", placeholder)
		if widget is Control:
			_nodeWeeklyContribute = widget
	_nodeWeeklyContribute.visible = false


func _weeklyHeight() -> float:
	if _nodeWeeklyContribute.size.y > 0:
		return _nodeWeeklyContribute.size.y
	for c in _nodeWeeklyContribute.get_children():  # the placeholder: the nested layout's root
		for cc in c.get_children() if c.get_child_count() > 0 else []:
			if cc is Control and (cc as Control).size.y > 0:
				return (cc as Control).size.y
	return 0.0


func _initEvents() -> void:
	EventBus.addListenerToNode(self, CustomEvent.GUILD_CONTRIBUTE_SUCCESS, _onContributeChanged)


func syncData() -> void:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return
	var contribData := GuildManager.getInstance().getContributeConfigData()
	_contributeData = contribData
	setCommonInfo(myGuild)
	if contribData == null:
		return
	_setContributeItems(contribData.getContributeItems())
	_setLimitInfo(contribData.getDailyCount(), contribData.getLimitPerDay())
	var weekly = contribData.getGuildWeeklyContrib()
	_nodeWeeklyContribute.visible = weekly != null and not weekly.hasReachMaxExp()


func setCommonInfo(guildData: GuildData, hasAnim: bool = false) -> void:
	var currentLevel := guildData.getLevel()
	var expInfo := guildData.getGuildExpInfo()
	var newCurrentExp := float(expInfo.get("currentExp", 0))
	var newNextExp := float(expInfo.get("nextExp", 0))
	if not hasAnim:
		_setLevel(currentLevel)
		_setExpTxt(newCurrentExp, newNextExp)
		return
	var txt: Node = ui("_txtProgress")
	var onUpdate := func(e: float): _setExpTxt(e, _nextExp)
	var onFinish := func(): _setExpTxt(newCurrentExp, newNextExp)
	if currentLevel == _level:
		LevelBarMG.updateValueInTime(txt, onUpdate, _currentExp, newCurrentExp, onFinish)
	else:
		var onFinishAnimTo100 := func():
			_setLevel(currentLevel)
			LevelBarMG.updateValueInTime(txt, onUpdate, _nextExp, newCurrentExp, onFinish)
			_nextExp = newNextExp
		LevelBarMG.updateValueInTime(txt, onUpdate, _currentExp, _nextExp, onFinishAnimTo100)


func _setLevel(level: int) -> void:
	_level = level
	(ui("_txtLevel") as Label).text = "Lv." + str(level)


func _setProgress(expInfo: Dictionary) -> void:
	_setExpTxt(float(expInfo.get("currentExp", 0)), float(expInfo.get("nextExp", 0)))


func _setExpTxt(currentExp: float, nextExp: float) -> void:
	var currentExpStr := GuildUtils.formatNumber(currentExp)
	var progressStr := ""
	var percent := 0.0
	if nextExp > 0:
		progressStr = currentExpStr + "/" + GuildUtils.formatNumber(nextExp)
		percent = currentExp / nextExp
	else:
		progressStr = currentExpStr + " (MAX)"
		percent = 1.0
	(ui("_txtProgress") as Label).text = progressStr
	percent = clampf(percent, 0, 1)
	var img := ui("_imgProgress") as Control
	GuildQuestUi.setBarWidth(img, (ui("_layoutProgress") as Control).size.x * percent)
	img.visible = percent > 0
	_currentExp = currentExp
	_nextExp = nextExp


func _setContributeItems(items: Array) -> void:
	_contributeWidgets = []
	_scroll.clear_items()
	for index in items.size():
		var widget := GuildContributeWidget.create()
		_scroll.add_item(widget)
		widget.setData(items[index])
		widget.setIndex(index)
		widget.setPressCallback(_onPressContribute)
		widget.setPressItemCallback(_onPressItem)
		_contributeWidgets.append(widget)


func getContributeWidgets() -> Array:
	return _contributeWidgets


func _onPressItem(itemWidget: GuildItemReward) -> void:
	_hint.showItemHintAtNode(itemWidget.getData().getID(), 4, itemWidget, 10)


func _onPressContribute(widget: GuildContributeWidget) -> void:
	if _contributeData.hasReachLimit():
		PopupManager.showPopupInform("txt_guild_contribute_reach_limit", "emo_2.png")
		return
	var data := widget.getData()
	var itemId := data.getItemId()
	var requiredAmount := data.getCost()
	if not data.isFree():
		var info := LobbyModule.getInstance().getMyUserInfo()
		match itemId:
			ItemConstants.ITEM_ID.GOLD:
				if float(info.get("gold", 0)) < requiredAmount:
					PopupManager.showPopupOutOfGold(func(): hide_popup())
					return
			ItemConstants.ITEM_ID.GEM:
				if float(info.get("ticket", 0)) < requiredAmount:  # UserInfo.getGem = ticket
					PopupManager.showPopupOutOfGem(func(): hide_popup())
					return
	_lastPressedContributeWidget = widget
	GuildManager.getInstance().requestContribute(data.getId())


func _setLimitInfo(dailyCount: int, limitPerDay: int) -> void:
	var remainCount := limitPerDay - dailyCount
	var progressStr := "<font color=#F9FF44> %d/%d</font>" % [remainCount, limitPerDay]
	var s := Localization.text("txt_guild_contribute_times_today").replace("{progress}", progressStr)
	var t = ui("_txtContributeAmountToday")
	if t is HtmlText:
		(t as HtmlText).setString(s)
	elif t is Label:
		(t as Label).text = s
	if dailyCount >= limitPerDay:
		for w in _contributeWidgets:
			w.grayScaleBtnAction()


## GUILD_CONTRIBUTE_SUCCESS: response = ica.proto.guild.ResponseGuildContribute
func _onContributeChanged(response) -> void:
	_contributeData = GuildManager.getInstance().getContributeConfigData()
	if _contributeData == null:
		return
	_setLimitInfo(_contributeData.getDailyCount(), _contributeData.getLimitPerDay())
	var id := int(response.get("id", 0)) if response is Dictionary else 0
	var widget: GuildContributeWidget = null
	for w in _contributeWidgets:
		if w.getData().getId() == id:
			widget = w
	var data = null
	for x in _contributeData.getContributeItems():
		if x.getId() == id:
			data = x
	if widget and data:
		widget.updateData(data)
	_collectContributeReward(response, widget if widget else _lastPressedContributeWidget)
	_lastPressedContributeWidget = null


func _collectContributeReward(response, widget: GuildContributeWidget) -> void:
	if not response is Dictionary or widget == null or not is_instance_valid(widget):
		syncGuildData(true)
		return
	var fromNode := widget.getContributeActionNode()
	var toNode := getXpIcon()
	var fromPos := GameUtils.getWorldPosition(fromNode)
	var rewards := GuildUtils.createPointRewards(float(response.get("rewardPoint", 0)))
	for index in rewards.size():
		var reward: ItemGiftData = rewards[index]
		var callback := (func(): syncGuildData(true)) if index == rewards.size() - 1 else Callable()
		GameUtils.collectItem(reward.getID(), reward.getAmount(), fromPos, toNode, self, index * 0.1, callback)


func _onMyGuildInfoUpdated(guildInfo) -> void:
	if guildInfo is GuildData:
		setCommonInfo(guildInfo)


func syncGuildData(hasAnim: bool) -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return
	setCommonInfo(myGuild, hasAnim)


func getXpIcon() -> Control:
	return ui("_imgXpIcon")

## GuildQuestItemWidget — ported from src/game/guild/view/guild-quest/GuildQuestItemWidget.js
## (layout Ccs.GuildQuestItemWidget): one quest of the list: type icon, description, rewards (contribute points + guild
## xp), "choose" button. UIUtils.setContainer: the node is the item's size (531 x 145).
class_name GuildQuestItemWidget
extends BaseNode

var _data: GuildQuestItemData = null
var _questIcon: GuildQuestTypeIcon = null
var _rewardWidgets: Array = []
var _pressedCallback: Callable = Callable()
var _pressedItemCallback: Callable = Callable()
var _selectDisabled := false


static func create() -> GuildQuestItemWidget:
	var w := GuildQuestItemWidget.new()
	w.syncAllChild(Ccs.GuildQuestItemWidget)
	GuildQuestUi.applyTextures(w, "GuildQuestItemWidget")
	GuildQuestUi.setContainer(w, w.ui("_root"))
	w._questIcon = GuildQuestTypeIcon.adoptFrom(w.ui("_questIcon"))
	w._initEvents()
	return w


func setData(quest: GuildQuestItemData) -> void:
	_data = quest
	_questIcon.setData(quest)
	_setRewardPoint(quest.getRewardPoints())
	_setDescription(quest.getDescription())
	_setDuration(quest.getDuration())


func _setDescription(description: String) -> void:
	var t = ui("_txtDescription")
	if t is HtmlText:
		(t as HtmlText).setString(description)
	elif t is Label:
		(t as Label).text = description


func _setRewardPoint(points: float) -> void:
	for w in _rewardWidgets:
		w.queue_free()
	_rewardWidgets = []
	var box: Control = ui("_layoutReward")
	for item in [ItemGiftData.create(ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT, points),
			ItemGiftData.create(ItemConstants.ITEM_ID.GUILD_XP, points)]:
		var widget := GuildItemReward.create(2)
		box.add_child(widget)
		widget.setData(item)
		GuildQuestUi.initPressableInList(widget.ui("_layoutRoot"), _onPressItem.bind(widget))
		_rewardWidgets.append(widget)
	GuildQuestUi.flexRow(box, _rewardWidgets, "flex-end")


func _setDuration(value: float) -> void:
	(ui("_txtDuration") as Label).text = TimeUtil.formatDurationTime(value)


func _initEvents() -> void:
	GuildQuestUi.initPressableInList(ui("_btnAccep"), _onPressedAccept)


func _onPressedAccept() -> void:
	if _selectDisabled:
		return
	if _pressedCallback.is_valid():
		_pressedCallback.call(self)


func _onPressItem(itemWidget: GuildItemReward) -> void:
	if _pressedItemCallback.is_valid():
		_pressedItemCallback.call(itemWidget)


func getData() -> GuildQuestItemData:
	return _data


func setPressAcceptCallback(callback: Callable) -> void:
	_pressedCallback = callback


func setPressItemCallback(callback: Callable) -> void:
	_pressedItemCallback = callback


func disableSelectForSeconds(seconds: float) -> void:
	_selectDisabled = true
	get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_valid(self):
			_selectDisabled = false)


func getRewardWidgets() -> Array:
	return _rewardWidgets

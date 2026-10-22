## GuildQuestProgressPopup — ported from src/game/guild/view/guild-quest/GuildQuestProgressPopup.js
## (layout Ccs.GuildQuestProgressPopup; + ck.CountdownTimer, ItemHintDelegate): the quest I'm doing: description, type
## icon, progress bar, time left (closes when it runs out), the rewards (tap = hint); "cancel" (confirm) and "go"
## (closes the guild screens and goes where the quest is done). Closes on CANCEL_QUEST or when the progress is done.
## Hiding flies into the guild quest icon when there is one.
## TODO(GĐ4): PopupConfirmWithEmo.swapBtnNoAndYes is not ported (the confirm keeps its button order).
class_name GuildQuestProgressPopup
extends PopupBehavior

var _data: GuildQuestItemData = null
var _questIcon: GuildQuestTypeIcon = null
var _countdown: GuildQuestUi.Countdown = null
var _hint: ItemHintDelegate = null
var _rewardWidgets: Array = []


static func create() -> GuildQuestProgressPopup:
	return GuildQuestProgressPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildQuestProgressPopup)
	GuildQuestUi.applyTextures(self, "GuildQuestProgressPopup")
	_questIcon = GuildQuestTypeIcon.adoptFrom(ui("_questIcon"))
	_initUI()


func _ready() -> void:
	super()
	_initEvents()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


func _initUI() -> void:
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_countdown = GuildQuestUi.Countdown.new(self, ui("_txtTimeLeft"))
	_countdown.onExpired = onTimeExpired
	_hint = ItemHintDelegate.new(ui("_layoutPopup"), 10)
	GameUtils.initPressableWidget(ui("_layoutCancel"), _onBtnCancelClicked)
	GameUtils.initPressableWidget(ui("_layoutGo"), _onBtnGoClicked)


func _initEvents() -> void:
	EventBus.addListenerToNode(self, CustomEvent.GUILD_QUEST_UPDATE, _onQuestUpdated)


func _onBtnCancelClicked() -> void:
	PopupManager.showPopupConfirm("popup_confirm_cancel_guild_quest",
		Localization.text("txt_confirm_cancel_guild_quest"), "emo_6.png",
		func(): GuildManager.getInstance().requestCancelQuest())


func _onBtnGoClicked() -> void:
	var questAction := _data.questTypeToAction(_data.getType())
	hide_popup()
	GuildManager.getInstance().hideMainLayer()
	QuestUtils.goToByQuestAction(questAction, _data.getExtraId())


func setData(quest: GuildQuestItemData) -> void:
	_data = quest
	var desc = ui("_txtQuestDesc")
	if desc is HtmlText:
		(desc as HtmlText).setString(quest.getDescription())
	elif desc is Label:
		(desc as Label).text = quest.getDescription()
	_questIcon.setData(quest)
	setProgress(quest.getCurrentProgress(), quest.getTargetValue())
	setExpireTime(quest.getExpiredTime())
	setRewardPoints(quest.getRewardPoints())


func setExpireTime(seconds: float) -> void:
	_countdown.setExpireTime(seconds)


func setProgress(current: float, target: float) -> void:
	if current > target:
		current = target
	var percent := current / target if target > 0 else 0.0
	(ui("_txtProgress") as Label).text = GuildUtils.formatNumber(current) + "/" + GuildUtils.formatNumber(target)
	GuildQuestUi.setBarWidth(ui("_imgProgress"), percent * (ui("_layoutProgress") as Control).size.x)
	ui("_imgProgress").visible = percent > 0


func setRewardPoints(points: float) -> void:
	for w in _rewardWidgets:
		w.queue_free()
	_rewardWidgets = []
	var node: Control = ui("_nodeReward")
	for item in [ItemGiftData.create(ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT, points),
			ItemGiftData.create(ItemConstants.ITEM_ID.GUILD_XP, points)]:
		var widget := GuildItemReward.create(1)
		node.add_child(widget)
		widget.setData(item)
		widget.setPressedCallback(_onPressReward)
		_rewardWidgets.append(widget)
	EventUiUtils.layoutHorizontal(_rewardWidgets, Vector2.ZERO, 90)


func getRewardWidgets() -> Array:
	return _rewardWidgets


## ck.CountdownTimer.onTimeExpired
func onTimeExpired() -> void:
	hide_popup()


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
			GuildQuestPopup._scaleUpDown(questIcon)
		callback.call())
	if _bgr:
		_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.2)


func _onPressReward(rewardWidget: GuildItemReward) -> void:
	_hint.showItemHintAtNode(rewardWidget.getData().getID(), -1, rewardWidget, 30)


func _onQuestUpdated(data) -> void:
	if not data is Dictionary:
		return
	var quest = data.get("quest")
	match int(data.get("updateType", 0)):
		GuildConstants.QUEST_UPDATE_TYPE.CANCEL_QUEST:
			hide_popup()
		GuildConstants.QUEST_UPDATE_TYPE.UPDATE_PROGRESS:
			if quest == null:
				return
			var current: float = quest.getCurrentProgress()
			var target: float = quest.getTargetValue()
			setProgress(current, target)
			if current >= target:
				hide_popup()

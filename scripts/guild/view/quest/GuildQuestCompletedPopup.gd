## GuildQuestCompletedPopup — ported from src/game/guild/view/guild-quest/GuildQuestCompletedPopup.js
## (layout Ccs.GuildQuestCompletedPopup; + ItemHintDelegate): "quest completed": the rewards (contribute points, guild
## xp + extra rewards; tap = hint) under a pulsing light; claim closes it. On hide the guild level-up check runs and,
## in the guild lobby, the rewards fly to the quest screen's level / exp bar / my points.
class_name GuildQuestCompletedPopup
extends PopupBehavior

var _rewards: Array = []  # ItemGiftData
var _rewardWidgets: Array = []  # GuildItemReward (1)
var _hint: ItemHintDelegate = null


static func create() -> GuildQuestCompletedPopup:
	return GuildQuestCompletedPopup.new()


static func showLayer() -> GuildQuestCompletedPopup:
	var popup := GuildQuestCompletedPopup.create()
	PopupManager.showLayer(popup)
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildQuestCompletedPopup)
	GuildQuestUi.applyTextures(self, "GuildQuestCompletedPopup")
	_initPopup()
	(ui("_layoutTouch") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_hint = ItemHintDelegate.new(ui("_layoutPopup"), 10)
	GameUtils.initPressableWidget(ui("_layoutClaim"), _onClaim)


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


## show()
func show_popup() -> void:
	super()
	EventUiUtils.playTimeline(self, "Light", 0)


func setData(points: float, extraRewards: Array) -> void:
	_rewards = GuildUtils.createPointRewards(points)
	for reward in extraRewards:
		_rewards.append(ItemGiftData.create(int(reward.get("itemId", 0)), float(reward.get("amount", 0))))
	var node: Control = ui("_nodeReward")
	for item in _rewards:
		var widget := GuildItemReward.create(1)
		node.add_child(widget)
		widget.setData(item)
		widget.setPressedCallback(_onPressReward)
		_rewardWidgets.append(widget)
	EventUiUtils.layoutHorizontal(_rewardWidgets, Vector2.ZERO, 90)


func getRewardWidgets() -> Array:
	return _rewardWidgets


func _onHide() -> void:
	super()
	GuildManager.getInstance().scheduleCheckGuildLevelUp()
	var guildMainLayer = GuildManager.getInstance().getGuildMainPopup()
	if guildMainLayer == null or not guildMainLayer.has_method(&"getGuildQuestPopup"):
		return
	var popup = guildMainLayer.getGuildQuestPopup()
	if popup == null or not is_instance_valid(popup) or not popup.has_method(&"getTxtLevel"):
		return
	var txtLevel: CanvasItem = popup.getTxtLevel()
	var txtPoint: CanvasItem = popup.getTxtPoint()
	var layoutProgress: CanvasItem = popup.getLayoutProgress()
	for widget in _rewardWidgets:
		var itemData: ItemGiftData = widget.getData()
		var desNode := txtLevel
		if itemData.getID() == ItemConstants.ITEM_ID.GUILD_XP:
			desNode = layoutProgress
		elif itemData.getID() == ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT:
			desNode = txtPoint
		GameUtils.collectItem(itemData.getID(), itemData.getAmount(), GameUtils.getWorldPosition(widget), desNode, popup)


func _onPressReward(rewardWidget: GuildItemReward) -> void:
	_hint.showItemHintAtNode(rewardWidget.getData().getID(), -1, rewardWidget, 30)


func _onClaim() -> void:
	hide_popup()

## GuildContributeSuccessPopup — ported from src/game/guild/view/guild-contribute/GuildContributeSuccessPopup.js
## (layout Ccs.GuildContributeSuccessPopup): "contributed!": the points received (contribute points + guild xp);
## claim closes it, the guild xp flies to the contribute popup's xp icon (its exp bar animates) and the guild
## level-up check runs. (Not shown by the current JS client.)
class_name GuildContributeSuccessPopup
extends PopupBehavior

var _rewards: Array = []  # ItemGiftData
var _rewardWidgets: Array = []  # GuildItemReward (1)


static func create() -> GuildContributeSuccessPopup:
	return GuildContributeSuccessPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildContributeSuccessPopup)
	GuildQuestUi.applyTextures(self, "GuildContributeSuccessPopup")
	_initPopup()
	GameUtils.initPressableWidget(ui("_layoutClaim"), _onClaimPressed)


func ovr_rootNode() -> Control:
	return ui("_layoutRoot")


func setPoint(points: float) -> void:
	_rewards = GuildUtils.createPointRewards(points)
	var node: Control = ui("_nodeReward")
	for item in _rewards:
		var widget := GuildItemReward.create(1)
		node.add_child(widget)
		widget.setData(item)
		_rewardWidgets.append(widget)
	EventUiUtils.layoutHorizontal(_rewardWidgets, Vector2.ZERO, 90)


func getRewardWidgets() -> Array:
	return _rewardWidgets


func _onHide() -> void:
	super()
	GuildManager.getInstance().scheduleCheckGuildLevelUp(1)
	var contributePopup = GuildManager.getInstance().getContributePopup()
	if contributePopup == null or not is_instance_valid(contributePopup):
		return
	var xpIcon: CanvasItem = contributePopup.getXpIcon()
	var guildXpWidgets := _rewardWidgets.filter(func(w): return w.getData().getID() == ItemConstants.ITEM_ID.GUILD_XP)
	var widgetCnt := guildXpWidgets.size()
	for index in widgetCnt:
		var widget: GuildItemReward = guildXpWidgets[index]
		var itemData := widget.getData()
		var cb := (func(): contributePopup.syncGuildData(true)) if index == widgetCnt - 1 else Callable()
		GameUtils.collectItem(itemData.getID(), itemData.getAmount(), GameUtils.getWorldPosition(widget), xpIcon,
			contributePopup, 0.0, cb)


func _onClaimPressed() -> void:
	hide_popup()

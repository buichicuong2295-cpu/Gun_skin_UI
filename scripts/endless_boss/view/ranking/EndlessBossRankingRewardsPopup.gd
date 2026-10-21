## EndlessBossRankingRewardsPopup — ported from src/game/endless-boss/view/ranking/EndlessBossRankingRewardsPopup.js
## The ended ranking's reward: my avatar (frame by rank), name, "TOP n", the reward items (tap = hint); claim flies
## them to the boss mode layer (EndlessBossLayer.effectClaimItem) one by one.
class_name EndlessBossRankingRewardsPopup
extends PopupBehavior

var _rewards: Array = []
var _avatar: Avatar = null
var _hint: ItemHintDelegate = null


static func showPopup(parent: Node = null) -> EndlessBossRankingRewardsPopup:
	var p := EndlessBossRankingRewardsPopup.new()
	p.syncAllChild(Ccs.EndlessBossRankingRewardsPopup)
	EndlessBossUi.preferOwnNodes(p)
	p._initBgr()
	p._initPopup()
	p._hint = ItemHintDelegate.new(p)
	UIUtils.loadTexture(p.ui("_imgTitle"), "endless_boss_ChucMung.png")
	GameUtils.initPressableWidget(p.ui("_layoutClaim"), p._onBtnClaimClicked)
	var holder: Control = p.ui("_avatar")
	p._avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	holder.add_child(p._avatar)
	p._avatar.position = holder.size * 0.5
	p._avatar.adaptWithSize(holder.size.x, holder.size.y)
	PopupManager.showLayer(p, "ranking_rewards", parent)
	return p


func _onBtnClaimClicked() -> void:
	var layerClaim = EndlessBossManager.getInstance().getLayer()
	if not is_instance_valid(layerClaim):
		_close()
		return
	var dtime := 0.5
	for item in _rewards:
		if not is_instance_valid(item):
			continue
		var it: ItemCell = item
		var g := it.get_global_transform()
		it.get_parent().remove_child(it)
		layerClaim.add_child(it)
		it.global_position = g.origin
		it.scale = g.get_scale()
		var t := it.create_tween()
		t.tween_interval(dtime)
		t.tween_property(it, "scale", Vector2.ZERO, 0.25)
		t.tween_callback(func():
			if is_instance_valid(layerClaim):
				layerClaim.effectClaimItem(GameUtils.getWorldPosition(it), it.getID(), it.getAmount(), 0, Callable())
			it.queue_free())
		dtime += 0.5
	_rewards = []
	_close()


func setUserInfo(user: UserRankingData) -> void:
	setRewards(user.getRewards())
	(ui("_txtUserName") as Label).text = user.getUserName()
	_avatar.setUserID(user.getUserID())
	_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(user.getUserID()))
	var rank := user.getRank()
	Utility.reloadImageTexture(ui("_imgAvatarFrame"), EndlessBossRankingMilestone.getAvatarFrame(rank))
	(ui("_txtTop") as Label).text = "TOP " + str(rank)


func setRewards(rewards: Array) -> void:
	_rewards = []
	for r in rewards:
		var item := ItemCell.createWithData(r, Color("#FFFA64"), {"color": Color("#69380F"), "size": 3})
		item.setItemSize(Vector2(60, 80))
		LabelStyle.setFontSize(item._txtAmount, 40)
		item._refitAmount()
		if ItemsManager.getInstance().checkItemCategory(item.getID(), ItemConstants.CATEGORY.GUILD_MEDAL):
			item._txtAmount.visible = false
		item.setItemTouched(true)
		item.setItemClickedCallback(func(c: ItemCell): _hint.showItemHintAtNode(c.getID(), 5, c.getImgItem(), 30))
		_rewards.append(item)
		(ui("_nodeRewards") as Control).add_child(item)
	EventUiUtils.layoutHorizontal(_rewards, Vector2.ZERO, 90)

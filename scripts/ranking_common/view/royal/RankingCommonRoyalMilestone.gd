## RankingCommonRoyalMilestone — ported from src/game/ranking-common/view/royal/RankingCommonRoyalMilestone.js
## (RankingCommonRoyalMilestoneBehavior + its Mine / Other / Top1..3 classes: one script, `variant` picks the layout)
## A royal ranking row: avatar (circle for the top 3), rank, name (18 chars), title by rank ("-Hoàng Đế-" ...),
## score (gold), the rewards of the rank range (tap = hint in the ranking popup). Mine: "not eligible yet" state
## (score box hidden, rank "?", an info button with the explanation call-out).
## Zero-size node, origin = the layout's origin (the row centre), like the Cocos node.
class_name RankingCommonRoyalMilestone
extends BaseNode

const VARIANT_OTHER := 0
const VARIANT_MINE := -1
const SIZE := Vector2(620, 105)
const SCORE_MAX_CHAR := 20
const RANK_TEXT_MAX_WIDTH := 70.0
const NAME_MAX_CHAR := 18
const REWARD_DX := 85.0
const LAYOUTS := {
	0: Ccs.RankingRoyalMilestone,
	-1: Ccs.RankingRoyalMilestoneMine,
	1: Ccs.RankingRoyalMilestoneTop1,
	2: Ccs.RankingRoyalMilestoneTop2,
	3: Ccs.RankingRoyalMilestoneTop3,
}

## 0 = a list row, -1 = mine, 1..3 = the top 3
var _variant := VARIANT_OTHER
## common.RankingUser {userID, userName, score, lastUpdated}
var _info = null
var _rewards: Array = []
var _avatar: Avatar = null
var _infoCallOut: GuiCallOut = null


static func create(variant: int = VARIANT_OTHER) -> RankingCommonRoyalMilestone:
	var m := RankingCommonRoyalMilestone.new()
	m._variant = variant if LAYOUTS.has(variant) else VARIANT_OTHER
	m.syncAllChild(LAYOUTS[m._variant])
	m._initBehavior()
	return m


func getVariant() -> int:
	return _variant


func getAvatarType() -> int:
	return Avatar.AVATAR_TYPE_CIRCLE if _variant >= 1 else Avatar.AVATAR_TYPE_SQUARE


func _initBehavior() -> void:
	_initAvatar()
	if _variant == VARIANT_MINE:
		_initInfoCallOut()


## the avatar picture behind the _imgAvatar frame (JS addChild(avatar, -1))
func _initAvatar() -> void:
	if not hasUi("_imgAvatar"):
		return
	var holder: Control = ui("_imgAvatar")
	_avatar = Avatar.create("", getAvatarType())
	_avatar.show_behind_parent = true
	holder.add_child(_avatar)
	_avatar.position = holder.size * 0.5
	_avatar.adaptWithSize(holder.size.x, holder.size.y)
	_avatar.setBorderVisible(false)


func _initInfoCallOut() -> void:
	if not hasUi("_btnInfo") or not hasUi("_layoutNone"):
		return
	_infoCallOut = GuiCallOut.create("", GuiCallOut.TYPE_TOP_RIGHT)
	LabelStyle.setFontSize(_infoCallOut.text, 20)
	_infoCallOut.visible = false
	_infoCallOut.z_index = 10
	ui("_layoutNone").add_child(_infoCallOut)
	(ui("_btnInfo") as BaseButton).pressed.connect(_onInfoClicked)


## the explanation above the info button (UIUtils.showGuiCallOut: the side by the half of the parent)
func _onInfoClicked() -> void:
	if not _infoCallOut:
		return
	var btn: Control = ui("_btnInfo")
	var parent: Control = ui("_layoutNone")
	var p := Vector2(btn.position.x + btn.pivot_offset.x, btn.position.y + btn.pivot_offset.y - btn.size.y * 0.5)
	_infoCallOut.setString(Localization.text("txt_ranking_royal_none_1"))
	_infoCallOut.position = p
	_infoCallOut.setType(GuiCallOut.TYPE_TOP_RIGHT if p.x <= parent.size.x * 0.5 else GuiCallOut.TYPE_TOP_LEFT)
	_infoCallOut.show_callout()


func isInfoCallOutShown() -> bool:
	return _infoCallOut != null and _infoCallOut.visible


## mine: not in the table but already richer than its last place (the server adds me at the next update)
func setNoneVisible(v: bool) -> void:
	if hasUi("_imgScoreBox"):
		ui("_imgScoreBox").visible = not v
	if hasUi("_layoutNone"):
		ui("_layoutNone").visible = v
	if v:
		_setRankText("?")


func isNoneVisible() -> bool:
	return hasUi("_layoutNone") and ui("_layoutNone").visible


## info: common.RankingUser, rank: int (or "1000+"), rankingRewards: common.RankingReward list
func setInfo(info, rank, rankingRewards: Array = []) -> void:
	if not info is Dictionary:
		return
	_info = info
	var userId := int(info.get("userID", 0))
	var userName := getDisplayName(str(info.get("userName", "")), userId)
	if _avatar:
		_avatar.setUserID(userId)
		_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(userId))
	_setRankText(rank)
	if hasUi("_txtUserName"):
		(ui("_txtUserName") as Label).text = shortName(userName, NAME_MAX_CHAR)
	_syncUserTitle(rank)
	if hasUi("_txtScore"):
		(ui("_txtScore") as Label).text = MeowUtils.formatNumber(float(info.get("score", 0)), SCORE_MAX_CHAR, true)
	_addReward(getRewardsByRank(rank, rankingRewards))


func getInfo():
	return _info


func _setRankText(rank) -> void:
	if hasUi("_labelRank"):
		TextUtils.fitTextWidth(ui("_labelRank"), RANK_TEXT_MAX_WIDTH)
	if hasUi("_txtRank"):
		var t := ui("_txtRank") as Label
		t.text = str(rank)
		TextUtils.fitTextWidth(t, RANK_TEXT_MAX_WIDTH)


func _syncUserTitle(rank) -> void:
	if not hasUi("_txtUserTitle"):
		return
	var t := ui("_txtUserTitle") as Label
	LabelStyle.setFontSize(t, 24)
	t.text = "-" + Localization.text(getTitleKeyByRank(rank)) + "-"


func _addReward(rewards: Array) -> void:
	for r in _rewards:
		if is_instance_valid(r):
			r.queue_free()
	_rewards = []
	if not hasUi("_nodeGift") or rewards.is_empty():
		return
	var node: Control = ui("_nodeGift")
	for reward in rewards:
		var item := ItemCell.create()
		item.setID(int(reward.get("itemId", 0)))
		item.setAmount(float(reward.get("amount", 0)))
		item.scale = Vector2.ONE * 0.6
		item.setItemTouched(true)
		LabelStyle.setFontSize(item._txtAmount, 34)
		item._refitAmount()
		LabelStyle.setTextColor(item._txtAmount, Color8(255, 249, 197))
		LabelStyle.enableOutline(item._txtAmount, Color.BLACK, 3)
		item.setItemClickedCallback(func(c: ItemCell):
			var popup = RankingCommonModule.getInstance().getPopup()
			if popup and popup.has_method(&"showItemHintAtNode"):
				popup.showItemHintAtNode(c.getID(), c.getImgItem(), 30))
		_rewards.append(item)
		node.add_child(item)
	# meow.utils.layoutHorizontal(rewards, (0, 0), 85): centred on the node
	var x0 := -REWARD_DX * (_rewards.size() - 1) * 0.5
	for i in _rewards.size():
		(_rewards[i] as Control).position = Vector2(x0 + REWARD_DX * i, node.size.y)


func getRewardNodes() -> Array:
	return _rewards


func reset() -> void:
	if hasUi("_imgMilestone"):
		(ui("_imgMilestone") as Control).scale = Vector2.ONE


func hasReward() -> bool:
	return not _rewards.is_empty()


## the rewards of the range holding the rank (none for "1000+" / "?")
static func getRewardsByRank(rank, rankingRewards: Array) -> Array:
	if typeof(rank) != TYPE_INT:
		return []
	for config in rankingRewards:
		if config is Dictionary and rank >= int(config.get("rankFrom", 0)) and rank <= int(config.get("rankTo", 0)):
			return config.get("rewards", [])
	return []


static func getTitleKeyByRank(rank) -> String:
	if typeof(rank) == TYPE_INT:
		if rank == 1:
			return "txt_ranking_royal_title_top_1"
		if rank == 2:
			return "txt_ranking_royal_title_top_2"
		if rank == 3:
			return "txt_ranking_royal_title_top_3"
		if rank >= 4 and rank <= 1000:
			return "txt_ranking_royal_title_top_4"
	return "txt_ranking_royal_title_top_5"


static func getDisplayName(userName: String, userId: int) -> String:
	return userName if userName != "" else str(userId)


## Utility.shortName
static func shortName(s: String, num: int = 8) -> String:
	return s.substr(0, num) + "..." if s.length() > num else s

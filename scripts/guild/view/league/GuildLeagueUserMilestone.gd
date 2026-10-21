## GuildLeagueUserMilestone — ported from src/game/guild/view/guild-league/GuildLeagueUserMilestone.js
## A member of my guild in the league ranking: rank (gold / silver / bronze box + frame for the top 3), avatar, name,
## league score, the rank's top rewards (shown when my guild is in the promotion zone). Zero-size node, origin = the
## row centre. My row (GuildLeagueUserMilestoneMine) has a touch callback: scroll the list to me.
## TODO: avatar.enableBigAvatarPopup (the Avatar port has no big avatar popup hook for GuildMemberData)
class_name GuildLeagueUserMilestone
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const SIZE := Vector2(500, 75)
const SCORE_ICON := "icon_guild_league_score.png"

var _info: GuildMemberData = null
var _rewards: Array = []  # ItemCell
var _touchCb: Callable = Callable()
var _avatar: Avatar = null
var _txtScore: TextWithIcon = null
var _username := ""
var _imgMilestone: Control = null
var _imgAvatar: Control = null
var _imgRankBox: Control = null
var _txtRank: Label = null
var _txtUserName: Label = null


static func create() -> GuildLeagueUserMilestone:
	var m := GuildLeagueUserMilestone.new()
	m.syncAllChild(Ccs.GuildLeagueUserMilestone)
	m._initRow()
	return m


func _initRow() -> void:
	LayoutUtils.freezeAnchors(getRootNode())  # laid out before entering the tree
	GuildLeagueUi.loadMissingTextures(self, {"_imgRankBox": "guild-league/Box_Rank_1.png"})
	_imgMilestone = ui("_imgMilestone")
	_imgAvatar = ui("_imgAvatar")
	_imgRankBox = ui("_imgRankBox")
	_txtRank = ui("_txtRank")
	_txtUserName = ui("_txtUserName")
	_initData()
	_initAvatar()
	_initTxtScore()
	_initStates()
	_initEvents()
	_localize()


func _localize() -> void:
	pass


func _initData() -> void:
	_info = null
	_rewards = []
	_touchCb = Callable()


func _initAvatar() -> void:
	if is_instance_valid(_avatar):
		_avatar.queue_free()
		_avatar = null
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	_avatar.position = _imgAvatar.size * 0.5
	_avatar.adaptWithSize(_imgAvatar.size.x, _imgAvatar.size.y)
	_imgAvatar.add_child(_avatar)


## under the name (Cocos: name.x, name.y - 35)
func _initTxtScore() -> void:
	_txtScore = TextWithIcon.createIconFirst("0", SCORE_ICON, 35, Utility.getNumberFont())
	_txtScore.name = "_txtScore"
	_txtScore.enableOutline(Color("#886754"), 2)
	_txtScore.setIconScale(0.85)
	_imgMilestone.add_child(_txtScore)
	_txtScore.position = _nameAnchor() + Vector2(0, 35)


## the name label's anchor point (0, 0.5) in _imgMilestone (Godot coords)
func _nameAnchor() -> Vector2:
	return _txtUserName.position + _txtUserName.pivot_offset


## enableTouched(_imgMilestone, true, false)
func _initStates() -> void:
	_imgMilestone.mouse_filter = Control.MOUSE_FILTER_PASS


func _initEvents() -> void:
	_imgMilestone.gui_input.connect(_onMilestoneTouched)


func _onMilestoneTouched(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		return
	_imgMilestone.pivot_offset = _imgMilestone.size * 0.5
	if e.pressed:
		_imgMilestone.scale = Vector2.ONE * 0.98
		return
	_imgMilestone.scale = Vector2.ONE
	if _touchCb.is_valid() and _info and Rect2(Vector2.ZERO, _imgMilestone.size).has_point(e.position):
		_touchCb.call(_info.getUserID())


func getInfo() -> GuildMemberData:
	return _info


func setInfo(info: GuildMemberData, rank: int) -> void:
	if not info:
		return
	_info = info
	var userId := info.getUserID()
	var userName := info.getUserName()
	# avatar
	_avatar.setUserID(userId)
	_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(userId))
	# common info
	_txtRank.text = str(rank)
	_username = userName
	_txtUserName.text = shortName(userName, 40)
	# score: left-aligned under the name
	_txtScore.setString(MeowUtils.formatNumber(info.getLeagueScore(), 4, true))
	_txtScore.position.x = _nameAnchor().x + _txtScore.getWidth() * 0.5
	# adjust
	_adjust(rank)
	# reward
	var league := GuildManager.getInstance().getMyGuildLeagueInfo()
	var rewards: Array = league.getRankUserRewards() if league else []
	if league:
		_addReward(rewards[rank - 1] if rank - 1 >= 0 and rank - 1 < rewards.size() else null)


## Utility.shortName(str, num)
static func shortName(s: String, num: int = 8) -> String:
	return s.substr(0, num) + "..." if s.length() > num else s


## rewards: {rewards: [EventGiftData]} of my rank; shown when my guild is promoted
func _addReward(rewards) -> void:
	for r in _rewards:
		if is_instance_valid(r):
			r.queue_free()
	_rewards = []
	if rewards == null or not (rewards is Dictionary) or rewards.get("rewards") == null:
		return
	var myLeague := GuildManager.getInstance().getMyGuildLeagueInfo()
	var myLeagueType: int = myLeague.getLeagueType() if myLeague else C.LEAGUE_RANK.STAND_STILL
	var rewardVisible := myLeagueType == C.LEAGUE_RANK.PROMOTION
	var config := _getRewardConfig()
	var items: Array = rewards["rewards"]
	var nItem := items.size()
	var scale_ := 3.0 / nItem if nItem > 3 else 1.0
	for i in nItem:
		var id: int = items[i].getID()
		var item := ItemCell.create()
		item.setID(id)
		item.setAmount(items[i].getAmount())
		item.scale = Vector2.ONE * 0.5 * scale_
		item.addBackground(config["backgroundRes"], 2)
		item.setItemTouched(false)
		item.visible = rewardVisible
		LabelStyle.setFontSize(item._txtAmount, 46)
		item._refitAmount()
		LabelStyle.setTextColor(item._txtAmount, Color.WHITE)
		LabelStyle.enableOutline(item._txtAmount, config["textOutline"], 3)
		if ItemsManager.getInstance().checkItemCategory(id, ItemConstants.CATEGORY.GUILD_MEDAL):
			item._txtAmount.visible = false
		_rewards.append(item)
		_imgMilestone.add_child(item)
	_layoutRewards(0.92, scale_)
	_txtUserName.text = shortName(_username, 16 if rewardVisible else 40)


## from the right (x = width * fx) to the left, 75 px apart
func _layoutRewards(fx: float, scale_: float) -> void:
	var bx := _imgMilestone.size.x * fx
	var by := _imgMilestone.size.y * 0.525
	for reward in _rewards:
		if reward:
			EventUiUtils.setPos(reward, Vector2(bx, by))
			bx -= 75 * scale_


func _adjust(rank: int) -> void:
	var box := "guild_rank_normal.png"
	var txtOutline := Color("#785114")
	var milestone := "guild_league_user_milestone.png"
	match rank:
		1:
			txtOutline = Color("#713e07")
			box = "guild_rank_gold.png"
			milestone = "guild_league_user_milestone_1st.png"
		2:
			txtOutline = Color("#155da1")
			box = "guild_rank_silver.png"
			milestone = "guild_league_user_milestone_2nd.png"
		3:
			txtOutline = Color("#722a0c")
			box = "guild_rank_bronze.png"
			milestone = "guild_league_user_milestone_3rd.png"
	Utility.setOutline(_txtRank, txtOutline, 2)
	Utility.reloadImageTexture(_imgRankBox, box)
	EventUiUtils.fitMin(_imgRankBox, 65, 65)
	UIUtils.loadTexture(_imgMilestone, milestone)
	UIUtils.setPositionByPercent(_txtRank, 0.5, 0.5)


func _getRewardConfig() -> Dictionary:
	return {"textOutline": Color("#8B6248"), "backgroundRes": "frame_gift_top10.png"}


func getMilestoneSize() -> Vector2:
	return _imgMilestone.size


func setTouchCallback(cb: Callable) -> void:
	_touchCb = cb


func reset() -> void:
	_imgMilestone.scale = Vector2.ONE


func getRewards() -> Array:
	return _rewards

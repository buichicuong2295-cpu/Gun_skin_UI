## GuildLeagueUserMilestoneTop — ported from src/game/guild/view/guild-league/GuildLeagueUserMilestoneTop.js
## One of the top 3 members on the member ranking board: flag + medal + avatar frame by rank, name, league score,
## the rank's rewards (box shown when my guild is promoted). Zero-size node (layout GuildLeagueUserRankingTop).
## TODO: avatar.enableBigAvatarPopup (no big avatar popup hook for GuildMemberData in the Avatar port)
class_name GuildLeagueUserMilestoneTop
extends BaseNode

var _info: GuildMemberData = null
var _items: Array = []  # ItemCell
var _avatar: Avatar = null
var _imgFlag: Control = null
var _imgAvatar: Control = null
var _txtUserName: Label = null
var _imgRankBox: Control = null
var _imgScoreBox: Control = null
var _txtScore: Label = null
var _imgRewardBox: Control = null


static func create() -> GuildLeagueUserMilestoneTop:
	var m := GuildLeagueUserMilestoneTop.new()
	m._initTop()
	return m


func _initTop() -> void:
	_initData()
	_initCCS()
	_initAvatar()
	_initStates()
	_initEvents()
	_localize()


func _localize() -> void:
	pass


func _initData() -> void:
	_info = null
	_items = []


func _initCCS() -> void:
	syncAllChild(Ccs.GuildLeagueUserRankingTop)
	LayoutUtils.freezeAnchors(getRootNode())
	_imgFlag = ui("_imgFlag")
	_imgAvatar = ui("_imgAvatar")
	_txtUserName = ui("_txtUserName")
	_imgRankBox = ui("_imgRankBox")
	_imgScoreBox = ui("_imgScoreBox")
	_txtScore = ui("_txtScore")
	_imgRewardBox = ui("_imgRewardBox")


## a circle avatar under the frame (zOrder -1)
func _initAvatar() -> void:
	if is_instance_valid(_avatar):
		_avatar.queue_free()
		_avatar = null
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
	_avatar.position = _imgAvatar.size * 0.5
	_avatar.adaptWithSize(_imgAvatar.size.x, _imgAvatar.size.y)
	_avatar.setBorderVisible(false)
	_avatar.show_behind_parent = true
	_imgAvatar.add_child(_avatar)


func _initStates() -> void:
	pass


func _initEvents() -> void:
	pass


func getInfo() -> GuildMemberData:
	return _info


func setInfo(info: GuildMemberData, rank: int) -> void:
	if not info:
		return
	_info = info
	# common info
	_txtUserName.text = info.getUserName()
	TextUtils.fitTextWidth(_txtUserName, 140)
	# score
	_txtScore.text = MeowUtils.formatNumber(info.getLeagueScore(), 9, true)
	# adjust
	_adjust(rank, info.getUserID())


func _adjust(rank: int, userId: int) -> void:
	var flag := ""
	var border := ""
	var rankBox := "medal_1st.png"
	match rank:
		1:
			flag = "guild_flag_1st.png"
			rankBox = "medal_1st.png"
			border = "guild_avatar_1st.png"
		2:
			flag = "guild_flag_2nd.png"
			rankBox = "medal_2nd.png"
			border = "guild_avatar_2nd.png"
		3:
			flag = "guild_flag_3rd.png"
			rankBox = "medal_3rd.png"
			border = "guild_avatar_3rd.png"
	# avatar
	_avatar.setUserID(userId)
	_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(userId))
	Utility.reloadImageTexture(_imgAvatar, border)
	Utility.reloadImageTexture(_imgFlag, flag)
	Utility.reloadImageTexture(_imgRankBox, rankBox)
	_avatar.position = _imgAvatar.size * 0.5
	_avatar.adaptWithSize(_imgAvatar.size.x, _imgAvatar.size.y)
	UIUtils.setCocosY(_imgRankBox, _imgAvatar.size.y * 0.3)


## setRewards(EventGiftData[]): a 3-column grid in the reward box
func setRewards(items: Array) -> void:
	for c in _imgRewardBox.get_children():
		c.queue_free()
	_items = []
	for it in items:
		var id: int = it.getID()
		var item := ItemCell.create()
		item.setID(id)
		item.setAmount(it.getAmount())
		item.scale = Vector2.ONE * 0.5
		LabelStyle.setFontSize(item._txtAmount, 46)
		item._refitAmount()
		LabelStyle.setTextColor(item._txtAmount, Color("#FCCE00"))
		LabelStyle.enableOutline(item._txtAmount, Color("#562F1F"), 4)
		if ItemsManager.getInstance().checkItemCategory(id, ItemConstants.CATEGORY.GUILD_MEDAL):
			item._txtAmount.visible = false
		_items.append(item)
		_imgRewardBox.add_child(item)
	EventUiUtils.layoutGrid(_items, _imgRewardBox.size * 0.5, 55, 30, 3)


func getRewardItems() -> Array:
	return _items


func setRewardVisible(visible_: bool) -> void:
	_imgRewardBox.visible = visible_
	UIUtils.setCocosY(_imgScoreBox, _imgFlag.size.y * (0.44 if visible_ else 0.3))
	UIUtils.setCocosY(_txtUserName, _imgFlag.size.y * (0.58 if visible_ else 0.5))


func reset() -> void:
	pass

## EventRankingMilestone — ported from src/game/event/event30/view/ranking/Event30RankingMilestone.js
## (Event30RankingMilestoneBehavior; the same row behaviour is used by the other event rankings): avatar, rank,
## name, score, reward cells. Zero-size node, origin = the Cocos position of the row.
## Build with create(layout, avatarType, slotFrame) or adopt(placeholder, ...) for the nested top-3 rows.
## TODO: AvatarModule.checkAndSendAvatarReq(userId) (avatar URLs by user id) — the default avatar is shown.
class_name EventRankingMilestone
extends BaseNode

var _info: EventUserRankingData = null
var _rewards: Array = []  # ItemCell[]
var _avatar: Avatar = null
var _avatarType := Avatar.AVATAR_TYPE_SQUARE
var _slotFrame := ""  # formatItem: item.addBackground(frame, 2)
var _username := ""
## the ranking popup that shows the reward hints (showItemHintAtNode)
var hintHost: Object = null


static func create(layout: String, avatarType: int, slotFrame: String = "") -> EventRankingMilestone:
	var m := EventRankingMilestone.new()
	m.syncAllChild(layout)
	m.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(m._rootNode)
	m._setup(avatarType, slotFrame)
	return m


static func adoptFrom(placeholder: Control, avatarType: int, slotFrame: String = "") -> EventRankingMilestone:
	var m := EventRankingMilestone.new()
	EventUiUtils.adopt(m, placeholder)
	m._setup(avatarType, slotFrame)
	return m


func _setup(avatarType: int, slotFrame: String) -> void:
	_avatarType = avatarType
	_slotFrame = slotFrame
	_initAvatar()


func _initAvatar() -> void:
	if is_instance_valid(_avatar):
		_avatar.queue_free()
	var img: Control = ui("_imgAvatar")
	_avatar = Avatar.create("", _avatarType)
	img.add_child(_avatar)
	img.move_child(_avatar, 0)  # z -1
	_avatar.show_behind_parent = true
	_avatar.position = img.size * 0.5
	_avatar.adaptWithSize(img.size.x, img.size.y)
	_avatar.setBorderVisible(false)


func setInfo(info: EventUserRankingData, rank: int) -> void:
	if not info:
		return
	_info = info
	_avatar.setUserID(info.getUserID())
	var txtRank: Label = _nodes.get("_txtRank")
	if txtRank:
		txtRank.text = str(rank)
	_username = info.getUserName()
	(ui("_txtUserName") as Label).text = _username
	(ui("_txtScore") as Label).text = MeowUtils.formatNumber(info.getUserScore(), 4, true)
	_addReward(info.getRewards())


func _addReward(rewards: Array) -> void:
	for r in _rewards:
		if is_instance_valid(r):
			r.queue_free()
	_rewards = []
	var line: Control = _nodes.get("_imgLine")
	if rewards.is_empty():
		if line:
			line.visible = false
		return
	if line:
		line.visible = true
	var node: Control = ui("_nodeGift")
	for reward in rewards:
		var item := ItemCell.create()
		item.setID(reward.getID())
		item.setAmount(reward.getAmount())
		item.scale = Vector2(0.575, 0.575)
		LabelStyle.setFontSize(item._txtAmount, 40)
		item._refitAmount()
		LabelStyle.setTextColor(item._txtAmount, Color("#fff9c5"))
		LabelStyle.enableOutline(item._txtAmount, Color("#000000"), 3)
		item.setItemClickedCallback(func(c: ItemCell):
			if hintHost and is_instance_valid(hintHost):
				hintHost.showHintAtNode(c.getID(), c.getImgItem(), 30))
		if _slotFrame != "":
			item.addBackground(_slotFrame, 2)
		_rewards.append(item)
		node.add_child(item)
	EventUiUtils.layoutHorizontal(_rewards, Vector2.ZERO, 85)


func getMilestoneSize() -> Vector2:
	return (ui("_imgMilestone") as Control).size


func reset() -> void:
	(ui("_imgMilestone") as Control).scale = Vector2.ONE


func hasReward() -> bool:
	return _rewards.size() > 0

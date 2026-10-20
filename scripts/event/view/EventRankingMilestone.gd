## EventRankingMilestone — ported from src/game/event/event30/view/ranking/Event30RankingMilestone.js
## (Event30RankingMilestoneBehavior; the same row behaviour is used by the other event rankings): avatar, rank,
## name, score, reward cells. Zero-size node, origin = the Cocos position of the row.
## Build with create(layout, avatarType, slotFrame) or adopt(placeholder, ...) for the nested top-3 rows.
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
## per-event differences: "rewards" Callable(info, rank) -> gifts (default info.getRewards()), "fontSize",
## "color", "outline" [Color, size], "dx", "fit3" (shrink when more than 3 rewards), "hideGuildMedal",
## "itemSize" (item.setItemSize instead of the 0.575 scale), "bgScale" (addBackground scale, default 2), "maxCol",
## "anchorX" (layoutHorizontal), "shortName" (Utility.shortName: 12 chars with rewards, else 25),
## "avatarHolder" (the layout node the Avatar replaces, sized like it),
## "shrinkAt" n: with n+ rewards each cell takes "shrinkScale" and the row "shrinkDx" (Event28 mine row)
var style := {}


static func create(layout: String, avatarType: int, slotFrame: String = "", st: Dictionary = {}) -> EventRankingMilestone:
	var m := EventRankingMilestone.new()
	m.style = st
	m.syncAllChild(layout)
	m.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(m._rootNode)
	m._setup(avatarType, slotFrame)
	return m


static func adoptFrom(placeholder: Control, avatarType: int, slotFrame: String = "", st: Dictionary = {}) -> EventRankingMilestone:
	var m := EventRankingMilestone.new()
	m.style = st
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
	if style.has("avatarHolder"):  # Event28 layouts: the _ccs ctor builds the Avatar in place of this node
		var holder: Control = ui(style["avatarHolder"])
		_avatar = Avatar.create("", _avatarType)
		holder.add_child(_avatar)
		_avatar.position = holder.size * 0.5
		_avatar.adaptWithSize(holder.size.x, holder.size.y)
		return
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
	_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(info.getUserID()))
	var txtRank: Label = _nodes.get("_txtRank")
	if txtRank:
		txtRank.text = str(rank)
	_username = info.getUserName()
	(ui("_txtUserName") as Label).text = _username
	(ui("_txtScore") as Label).text = MeowUtils.formatNumber(info.getUserScore(), 4, true)
	var rewardsFn: Callable = style.get("rewards", Callable())
	var rewards: Array = rewardsFn.call(info, rank) if rewardsFn.is_valid() else info.getRewards()
	_addReward(rewards)
	if style.get("shortName", false):
		var n := 12 if rewards.size() > 0 else 25
		(ui("_txtUserName") as Label).text = _username.substr(0, n) + "..." if _username.length() > n else _username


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
	var k: float = 3.0 / rewards.size() if style.get("fit3", false) and rewards.size() > 3 else 1.0
	var outline: Array = style.get("outline", [Color("#000000"), 3])
	for reward in rewards:
		var item := ItemCell.create()
		item.setID(reward.getID())
		item.setAmount(reward.getAmount())
		if style.has("itemSize"):
			item.setItemSize(style["itemSize"])
		else:
			item.scale = Vector2.ONE * 0.575 * k
		LabelStyle.setFontSize(item._txtAmount, style.get("fontSize", 40))
		item._refitAmount()
		LabelStyle.setTextColor(item._txtAmount, style.get("color", Color("#fff9c5")))
		LabelStyle.enableOutline(item._txtAmount, outline[0], outline[1])
		if style.get("hideGuildMedal", false) and ItemsManager.getInstance().checkItemCategory(reward.getID(),
				ItemConstants.CATEGORY.GUILD_MEDAL):
			item._txtAmount.visible = false
		item.setItemClickedCallback(func(c: ItemCell):
			if hintHost and is_instance_valid(hintHost):
				hintHost.showHintAtNode(c.getID(), c.getImgItem(), style.get("hintOffset", 30)))
		if _slotFrame != "":
			item.addBackground(_slotFrame, style.get("bgScale", 2))
		_rewards.append(item)
		node.add_child(item)
	var dx: float = style.get("dx", 85)
	if style.has("shrinkAt") and _rewards.size() >= int(style["shrinkAt"]):
		for r in _rewards:
			r.scale = Vector2.ONE * float(style.get("shrinkScale", 0.5))
		dx = style.get("shrinkDx", dx)
	EventUiUtils.layoutHorizontal(_rewards, Vector2.ZERO, dx, 0, -1, style.get("maxCol", 0), style.get("anchorX", 0.5))


func getMilestoneSize() -> Vector2:
	return (ui("_imgMilestone") as Control).size


func reset() -> void:
	(ui("_imgMilestone") as Control).scale = Vector2.ONE


func hasReward() -> bool:
	return _rewards.size() > 0

## EndlessBossRankingMilestone — ported from src/game/endless-boss/view/ranking/EndlessBossRankingMilestone.js
## (+ EndlessBossRankingMilestoneTop1/2/3 and EndlessBossRankingMilestoneBehavior) A ranking row: avatar (frame by
## rank), name, rank, score with the ranking token, the rewards (tap = hint); mine has the other frame; a tap (not a
## drag) opens the player popup, or the touch callback (my row).
## The row (create) takes its _imgMilestone as container (origin = its centre); the top 3 are adopted placeholders.
class_name EndlessBossRankingMilestone
extends BaseNode

const SIZE := Vector2(566, 107)

## 0 = a row, 1..3 = the top 3 (circle avatar)
var _variant := 0
var _info: UserRankingData = null
var _rewards: Array = []
var _touchCallback: Callable = Callable()
var _avatar: Avatar = null
var _iconSize := Vector2.ZERO
var _touchY := 0.0
var _touchDown := false


static func create() -> EndlessBossRankingMilestone:
	var m := EndlessBossRankingMilestone.new()
	m.syncAllChild(Ccs.EndlessBossRankingMilestone)
	EndlessBossUi.setContainer(m, m.ui("_imgMilestone"))
	m._initBehavior()
	return m


static func adoptFrom(placeholder: Control, variant: int) -> EndlessBossRankingMilestone:
	var m := EndlessBossRankingMilestone.new()
	m._variant = variant
	EventUiUtils.adopt(m, placeholder)
	m._initBehavior()
	return m


static func getAvatarFrame(rank: int) -> String:
	if rank >= 1 and rank <= 3:
		return "endless_boss_ranking_frame_ava_%d.png" % rank
	return "endless_boss_ranking_frame_ava_4.png"


func getAvatarType() -> int:
	return Avatar.AVATAR_TYPE_SQUARE if _variant == 0 else Avatar.AVATAR_TYPE_CIRCLE


## the _ccs ctor builds an Avatar in place of the _avatar image
func _initBehavior() -> void:
	_iconSize = (ui("_imgToken") as Control).size
	var holder: Control = ui("_avatar")
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	holder.add_child(_avatar)
	_avatar.position = holder.size * 0.5
	_avatar.adaptWithSize(holder.size.x, holder.size.y)
	var widget: Control = _touchWidget()
	widget.mouse_filter = Control.MOUSE_FILTER_PASS
	widget.gui_input.connect(_onWidgetInput)


func _touchWidget() -> Control:
	return ui("_imgMilestone") if hasUi("_imgMilestone") else ui("_layoutRoot")


func getInfo() -> UserRankingData: return _info


func setInfo(info: UserRankingData, rank: int) -> void:
	if not info:
		return
	_info = info
	var userId := info.getUserID()
	_avatar.setUserID(userId)
	_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(userId))
	(ui("_txtUserName") as Label).text = info.getUserName()
	if hasUi("_txtRank"):
		(ui("_txtRank") as Label).text = str(rank)
	(ui("_txtScore") as Label).text = MeowUtils.formatNumber(info.getUserScore(), 4, true)
	_addReward(info.getRewards())
	setIsMe(userId == UserData.currentUserId)
	var frame: Control = ui("_imgAvatar") if hasUi("_imgAvatar") else ui("_imgAvatarFrame")
	_reloadWithOldSize(frame, getAvatarFrame(rank))
	var token: Control = ui("_imgToken")
	Utility.reloadImageTexture(token, EndlessBossUtils.getImgTokenRanking(EndlessBossManager.getInstance().getCurrentRankingType()))
	_fitIcon.call_deferred(token)


func _fitIcon(token: Control) -> void:
	if is_instance_valid(token) and token.size.x > 0 and token.size.y > 0:
		var tex: Texture2D = (token as TextureRect).texture if token is TextureRect else null
		var ts := tex.get_size() if tex else token.size
		token.scale = Vector2.ONE * minf(_iconSize.x / ts.x, _iconSize.y / ts.y)


## Utility.reloadImageTextureWithOldSize
static func _reloadWithOldSize(n: Control, frame: String) -> void:
	var s := n.size
	var p := n.position
	var pv := n.pivot_offset
	Utility.reloadImageTexture(n, frame)
	n.size = s
	n.pivot_offset = pv
	n.position = p


## a tap: the touch moved 10 px at most
func _onWidgetInput(e: InputEvent) -> void:
	var pressed := false
	var released := false
	var y := 0.0
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pressed = e.pressed
		released = not e.pressed
		y = (e as InputEventMouseButton).global_position.y
	elif e is InputEventScreenTouch:
		pressed = e.pressed
		released = not e.pressed
		y = (e as InputEventScreenTouch).position.y
	if pressed:
		_touchY = y
		_touchDown = true
	elif released and _touchDown:
		_touchDown = false
		if absf(y - _touchY) <= 10 and _info:
			if _touchCallback.is_valid():
				_touchCallback.call()
			else:
				var popup = EndlessBossManager.getInstance().getRankingPopup()
				if not is_instance_valid(popup) or not popup.isShowingHint():
					EndlessBossRankingPopupPlayer.showPopup(null, _info)


func setIsMe(isMe: bool) -> void:
	if not hasUi("_imgMilestone"):
		return
	_reloadWithOldSize(ui("_imgMilestone"), "endless_boss_ranking_frame_ranking_2.png" if isMe else "endless_boss_ranking_frame_ranking_1.png")


func _addReward(rewards: Array) -> void:
	for r in _rewards:
		if is_instance_valid(r):
			r.queue_free()
	_rewards = []
	var line: Control = _nodes.get("_imgLine")
	if not rewards or rewards.is_empty():
		if line:
			line.visible = false
		return
	if line:
		line.visible = true
	var node: Control = ui("_nodeGift")
	for reward in rewards:
		var id: int = reward.getID()
		var item := ItemCell.create()
		item.setID(id)
		item.setAmount(reward.getAmount())
		item.setItemTouched(false)
		item.setItemSize(Vector2(40, 50))
		LabelStyle.setFontSize(item._txtAmount, 30)
		item._refitAmount()
		LabelStyle.setTextColor(item._txtAmount, Color("#FFFA64"))
		LabelStyle.enableOutline(item._txtAmount, Color("#69380F"), 3)
		if ItemsManager.getInstance().checkItemCategory(id, ItemConstants.CATEGORY.GUILD_MEDAL):
			item._txtAmount.visible = false
		item.setItemClickedCallback(func(c: ItemCell):
			var popup = EndlessBossManager.getInstance().getRankingPopup()
			if is_instance_valid(popup):
				popup.showHintAtNode(c.getID(), c.getImgItem(), 30))
		_rewards.append(item)
		node.add_child(item)
	EventUiUtils.layoutHorizontal(_rewards, Vector2.ZERO, 76)


func getMilestoneSize() -> Vector2:
	return (ui("_imgMilestone") as Control).size


func reset() -> void:
	if hasUi("_imgMilestone"):
		(ui("_imgMilestone") as Control).scale = Vector2.ONE


func hasReward() -> bool:
	return _rewards.size() > 0


## setSwallowTouchesBG: my row stops the touch (the list under it does not scroll)
func setSwallowTouchesBG(swallow: bool) -> void:
	_touchWidget().mouse_filter = Control.MOUSE_FILTER_STOP if swallow else Control.MOUSE_FILTER_PASS


func setTouchCallback(callback: Callable) -> void:
	_touchCallback = callback


## AnimationUtils.pop(this, 0.5): +0.2, -0.1, back (ease back out)
func zoom_pop() -> void:
	EndlessBossUi._killTween(self, &"_ebPop")
	scale = Vector2.ONE
	var d := 0.5
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	set_meta(&"_ebPop", t)
	t.tween_property(self, "scale", Vector2.ONE * 1.2, d * 0.5)
	t.tween_property(self, "scale", Vector2.ONE * 0.9, d * 0.35)
	t.tween_property(self, "scale", Vector2.ONE, d * 0.15)

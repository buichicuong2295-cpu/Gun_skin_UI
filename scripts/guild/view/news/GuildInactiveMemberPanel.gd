## GuildInactiveMemberPanel — ported from src/game/guild/view/guild-news/GuildNewsComponentWidget.js
## (GuildInactiveMemberPanel) Daily news: the members of my guild inactive for a while; grows with the list.
class_name GuildInactiveMemberPanel
extends GuildMessageMilestone

var _root: Control = null
var _layoutUsers: Control = null
var _layoutTitle: Control = null
var _height := 0.0


func _initCCS() -> void:
	syncAllChild(Ccs.GuildInactiveMemberPanel)
	_root = ui("_root")
	_layoutUsers = ui("_layoutUsers")
	_layoutTitle = ui("_layoutTitle")
	GuildMessageMilestone.restoreCcsTexture(ui("_imgTitleBg"), "guild-quest/frame_loose_glow.png")
	_height = _root.size.y


func getMilestoneSize() -> Vector2:
	return Vector2(_root.size.x, _height)


## info: GuildMessage, extra data = Array[int] (user ids)
func setInfo(info) -> void:
	if info == null:
		return
	_info = info
	var userIds: Array = info.getExtraData() if info.getExtraData() is Array else []
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return
	var inactiveMembers := myGuild.getMembersByUserIDs(userIds)
	for c in _layoutUsers.get_children():
		c.queue_free()
	var widgetHeight := 0.0
	var memberWidgets := []
	for memberData in inactiveMembers:
		var widget := GuildInactiveMemberWidget.create()
		widget.setMemberData(memberData)
		widgetHeight = widget.getHeight() + 10
		_layoutUsers.add_child(widget)
		memberWidgets.append(widget)
	# _layoutUsers (anchor bottom) height = n * row; bottom from the anchors (not in the tree yet)
	var rootH0 := _root.size.y
	var usersBottom := rootH0 - (_layoutUsers.anchor_bottom * rootH0 + _layoutUsers.offset_bottom)  # Cocos y
	var usersH := memberWidgets.size() * widgetHeight
	var n := memberWidgets.size()
	for i in n:
		(memberWidgets[i] as Control).position = Vector2(_layoutUsers.size.x * 0.5,
			usersH * 0.5 - (n - 1) * 0.5 * widgetHeight + i * widgetHeight)
	var margin := 20.0
	var rootH := usersH + usersBottom + 43
	_height = rootH + margin
	GuildMessageMilestone.resizeCentered(_root, rootH)
	_layoutUsers.anchor_top = 1
	_layoutUsers.anchor_bottom = 1
	_layoutUsers.offset_bottom = -usersBottom
	_layoutUsers.offset_top = -usersBottom - usersH
	# _layoutTitle (anchor centre) at Cocos y = this.height - 38 in the root: 18 px under the root's top
	var th := _layoutTitle.size.y
	var titleCenter := rootH - (_height - 38)
	_layoutTitle.anchor_top = 0
	_layoutTitle.anchor_bottom = 0
	_layoutTitle.offset_top = titleCenter - th * 0.5
	_layoutTitle.offset_bottom = titleCenter + th * 0.5

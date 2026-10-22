## GuildTopMemberPanel — ported from src/game/guild/view/guild-news/GuildNewsComponentWidget.js (GuildTopMemberPanel)
## Daily news: the guild's top members of the day ("updated at {hour}") or of the week; the panel grows with the
## number of members.
class_name GuildTopMemberPanel
extends GuildMessageMilestone

const PADDING_Y := 5.0

var _memberWidgetHeight := 0.0
var _topMemberWidgets: Array = []
var _root: Control = null
var _layoutUsers: Control = null
var _txtTitle: Label = null
var _txtNote: Label = null


func _initCCS() -> void:
	syncAllChild(Ccs.GuildTopMemberPanel)
	name = "GuildTopMemberPanel"
	_root = ui("_root")
	_layoutUsers = ui("_layoutUsers")
	_txtTitle = ui("_txtTitle")
	_txtNote = ui("_txtNote")
	GuildMessageMilestone.restoreCcsTexture(ui("_imgMilestone"), "guild-news/popup.png")


func _initData() -> void:
	super()
	_topMemberWidgets = []


## info: GuildMessage, extra data = Array[GuildNotificationData.TopMemberInfo]
func setInfo(info) -> void:
	_info = info
	var members: Array = info.getExtraData() if info and info.getExtraData() is Array else []
	setMembers(members)
	_updateSize()
	if info == null:
		return
	# JS: new Date(time).getHours() on a time in seconds; the hour of the news time (local) here
	var hour := _localHour(info.getTime())
	_txtNote.text = Localization.text("txt_guild_top_members_note").replace("{hour}", "%dh00" % hour)
	var titleKey := ""
	match info.getType():
		C.MESSAGE_TYPE.TOP_MEMBERS_WEEKLY:
			titleKey = "txt_guild_top_members_weekly"
			_txtNote.visible = false
		C.MESSAGE_TYPE.TOP_MEMBERS_DAILY:
			titleKey = "txt_guild_top_members_today"
			_txtNote.visible = true
	_txtTitle.text = Localization.text(titleKey).replace("{x}", str(members.size()))


static func _localHour(unixSeconds: float) -> int:
	var bias := int(Time.get_time_zone_from_system()["bias"])
	return int(Time.get_datetime_dict_from_unix_time(int(unixSeconds) + bias * 60)["hour"])


func setMembers(members: Array) -> void:
	for w in _topMemberWidgets:
		if is_instance_valid(w):
			w.queue_free()
	_topMemberWidgets = []
	for memberInfo in members:
		var widget := GuildTopMemberWidget.create()
		_memberWidgetHeight = widget.getHeight() + PADDING_Y
		widget.setInfo(memberInfo)
		_layoutUsers.add_child(widget)
		_topMemberWidgets.append(widget)
	# _layoutUsers.height = n * rowHeight (anchor bottom: its bottom stays)
	var h := _topMemberWidgets.size() * _memberWidgetHeight
	_layoutUsers.offset_top = _layoutUsers.offset_bottom - h
	# layoutGrid(widgets, centerPoint(_layoutUsers), 0, rowHeight, 1): one column, centred, top to bottom
	var n := _topMemberWidgets.size()
	for i in n:
		(_topMemberWidgets[i] as Control).position = Vector2(_layoutUsers.size.x * 0.5,
			h * 0.5 - (n - 1) * 0.5 * _memberWidgetHeight + i * _memberWidgetHeight)


func getMilestoneSize() -> Vector2:
	return Vector2(_root.size.x, _root.size.y + 40)


## root height = users + 170, the title 30 px from the top, the note keeps its distance to the bottom
func _updateSize() -> void:
	# from anchors / offsets: the row is not in the tree yet (no parent rect)
	var noteBottom := _root.size.y - (_txtNote.anchor_bottom * _root.size.y + _txtNote.offset_bottom)
	var usersBottom := _layoutUsers.offset_bottom
	var usersH := _layoutUsers.size.y
	var h := usersH + 170
	GuildMessageMilestone.resizeCentered(_root, h)
	_layoutUsers.offset_bottom = usersBottom
	_layoutUsers.offset_top = usersBottom - usersH
	# title (anchor centre) at Cocos y = h - 30
	var th := _txtTitle.size.y
	_txtTitle.anchor_top = 0
	_txtTitle.anchor_bottom = 0
	_txtTitle.offset_top = 30 - th * 0.5
	_txtTitle.offset_bottom = 30 + th * 0.5
	var nh := _txtNote.size.y
	_txtNote.anchor_top = 1
	_txtNote.anchor_bottom = 1
	_txtNote.offset_bottom = -noteBottom
	_txtNote.offset_top = -noteBottom - nh

## GuildMessageMilestone — ported from src/game/guild/view/guild-message/GuildMessageMilestone.js
## Base of every row of the guild messages list (chat text / emo, requests, notifies, league, daily news):
## info, avatar + online / leader icons of the sender, time string, fade in / out; create(type, userId) picks the row.
## The row's layout is centred on this node's origin (JS anchor 0.5, the list slot puts it at the slot centre);
## getMilestoneSize() is the slot size. JS pools by type (GuildChatTextMessagePool ...): the popup keeps rows by message.
class_name GuildMessageMilestone
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const FACTORY_PATH := "res://scripts/guild/view/news/guild_message_factory.gd"

var _info = null  # GuildMessage (or a subclass)
var _avatar: Avatar = null
var _imgAvatar: Control = null
var _imgOnline: Control = null
var _imgPosition: Control = null
var _txtTime: Label = null


## JS GuildMessageMilestone.create(type, userId): the row class of a message type (guild_message_factory.gd, loaded
## at run time: this base naming its subclasses would be a script reference cycle)
static func create(type: int, userId: int) -> GuildMessageMilestone:
	return load(FACTORY_PATH).create(type, userId)


## JS ctor: _init (layout, data, events, states) + _localize
func _build() -> GuildMessageMilestone:
	_initCCS()
	_initData()
	_initEvents()
	_initStates()
	_localize()
	return self


func _localize() -> void:
	pass


func _initCCS() -> void:
	pass


func _initData() -> void:
	_info = null


func _initEvents() -> void:
	pass


func _initStates() -> void:
	pass


## the layout's common nodes (chat / request rows)
func _bindCommon() -> void:
	_imgAvatar = _nodes.get("_imgAvatar")
	_imgOnline = _nodes.get("_imgOnline")
	_imgPosition = _nodes.get("_imgPosition")
	_txtTime = _nodes.get("_txtTime")


## a square avatar filling _imgAvatar, under the online / leader icons
func _initAvatar() -> void:
	if _imgAvatar == null:
		return
	var s := _imgAvatar.size
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	_avatar.position = s * 0.5
	_avatar.adaptWithSize(s.x, s.y)
	_imgAvatar.add_child(_avatar)
	_imgAvatar.move_child(_avatar, 0)


func setInfo(_p_info) -> void:
	pass


func getInfo():
	return _info


func getMilestoneSize() -> Vector2:
	return Vector2.ZERO


func getMessageID() -> String:
	return _info.getMessageID() if _info else "-1"


func getMessageType() -> int:
	return _info.getType() if _info else C.MESSAGE_TYPE.NONE


func _setBtnHelpEnabled(_enable: bool) -> void:
	pass


## help on a request row (GuildRequestMessageMine overrides)
func addHelper(_userId: int) -> void:
	pass


func _setUserInfo(userId: int) -> void:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	var info: GuildMemberData = myGuild.getMemberByUserID(userId) if myGuild else null
	if info == null:
		if _avatar:
			_avatar.updateAvatar("")
		if _imgPosition:
			_imgPosition.visible = false
		return
	var isOnline := true if GuildUtils.isMe(userId) else info.isOnline()
	var imgPosition := ""
	if info.getPosition() == C.MEMBER_POSITION.LEADER:
		imgPosition = "gui_icon_leader.png"
		if _imgPosition:
			_imgPosition.visible = true
	elif _imgPosition:
		_imgPosition.visible = false
	if imgPosition != "" and _imgPosition:
		Utility.reloadImageTexture(_imgPosition, imgPosition)
	if _imgOnline:
		Utility.reloadImageTexture(_imgOnline, "icon_online.png" if isOnline else "icon_offline.png")
	if _avatar:
		_avatar.setUserID(userId)
		_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(userId))


## show(): fade in
func show_row() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func updateTime() -> void:
	if _info == null or _txtTime == null:
		return
	_txtTime.text = _info.getTimeMessageString()


## fade out (the list removes the slot after)
func runActionDisappear() -> void:
	create_tween().tween_property(self, "modulate:a", 0.0, 0.2)


## JS isMe() (chat / request rows)
func isMe() -> bool:
	return _info != null and GuildUtils.isMe(_info.getUserID())


# ──────────────────────── schedule helpers (cc schedule / scheduleOnce) ────────────────────────

## node.schedule(cb, interval) / scheduleOnce(cb, delay) under a key; again with the same key replaces it
static func scheduleOn(node: Node, key: String, cb: Callable, interval: float, once: bool = false) -> void:
	unscheduleOn(node, key)
	if not is_instance_valid(node):
		return
	var t := Timer.new()
	t.name = "_sch_" + key
	t.wait_time = maxf(interval, 0.01)
	t.one_shot = once
	t.timeout.connect(func():
		if once:
			unscheduleOn(node, key)
		cb.call())
	if node.is_inside_tree():
		node.add_child(t)
		t.start()
	else:
		t.autostart = true  # starts when the node enters the tree
		node.add_child(t)
	node.set_meta(StringName("_sch_" + key), t)


static func unscheduleOn(node: Node, key: String) -> void:
	if not is_instance_valid(node):
		return
	var m := StringName("_sch_" + key)
	if node.has_meta(m):
		var t = node.get_meta(m)
		node.remove_meta(m)
		if is_instance_valid(t):
			t.stop()
			t.queue_free()


static func isScheduledOn(node: Node, key: String) -> bool:
	return is_instance_valid(node) and node.has_meta(StringName("_sch_" + key))


## Cocos Text default look (ccui.Text white, default font)
static func makeText(text: String, fontSize: int) -> Label:
	return Utility.createText(text, fontSize)


## UIUtils.setImageTexture(node, frame) of the _ccs layout code: the converted scene lost this texture (the
## converter hid the textureless NinePatchRect with self_modulate alpha 0)
static func restoreCcsTexture(node: Control, frame: String) -> void:
	if not is_instance_valid(node) or ResMgr.getTexture(frame) == null:
		return
	UIUtils.loadTexture(node, frame)
	node.self_modulate = Color.WHITE


## the centred-at-origin root of a news widget is resized around its centre
static func resizeCentered(root: Control, h: float) -> void:
	var w := root.offset_right - root.offset_left
	var cx := (root.offset_left + root.offset_right) * 0.5
	root.offset_left = cx - w * 0.5
	root.offset_right = cx + w * 0.5
	root.offset_top = -h * 0.5
	root.offset_bottom = h * 0.5
	root.pivot_offset = Vector2(w * 0.5, h * 0.5)

## GuildDetailPopup — ported from src/game/guild/view/guild-detail/GuildDetailPopup.js (GuildDetailPopup behaviour;
## GuildMineDetailPopup / GuildOtherDetailPopup are the two layouts, in their own files)
## A guild's detail: badge, name, ID (copy), level + exp progress, members count, creation date, description,
## location, and the members list (a tap opens the member card; the leader's card when I lead the guild).
## Registered as GuildManager's detail popup while open (member list / kick / join answers update it).
## showPopup(parent, info, fromMainLayer): my guild -> GuildMineDetailPopup, another guild -> GuildOtherDetailPopup.
class_name GuildDetailPopup
extends PopupBehavior

const C := preload("res://scripts/guild/guild_constants.gd")
const ITEM_MARGIN := 5.0

var _info: GuildData = null
var _members: Array = []  # GuildMemberData
var _showGoldMode := false
var _isFromMainLayer := false
var _scrollList: ScrollList = null
var _memberDetailPopup = null  # GuildMemberDetail
var _levelProgress = null  # GuildLevelProgressWidget when that class is ported (else the layout nodes are used)
var _locationWidget = null  # GuildLocationWidget
var _locationSelectWidget = null  # GuildLocationSelectWidget


## my guild -> GuildMineDetailPopup, else GuildOtherDetailPopup
static func create(info: GuildData) -> GuildDetailPopup:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild and info and myGuild.getGuildID() == info.getGuildID():
		return GuildMineDetailPopup.new()
	return GuildOtherDetailPopup.new()


## parent: null = the running scene
static func showPopup(parent: Node, info: GuildData, fromMainLayer: bool = true) -> GuildDetailPopup:
	var onScene := parent == null
	if onScene:
		parent = PopupManager.getParentForPopup()
	if parent == null or info == null:
		return null
	if parent.has_node("GuildDetailPopup"):
		return null
	var popup := GuildDetailPopup.create(info)
	popup.name = "GuildDetailPopup"
	if onScene:
		popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	popup.show_popup()
	popup.setGuildInfo(info)
	popup.setIsFromMainLayer(fromMainLayer)
	return popup


func _init() -> void:
	super()
	syncAllChild(_getCCSFile())
	GuildLobbyUtils.applyTextures(self, _getCCSFile().get_file().get_basename())
	_initBgr(180)
	_initEventListeners()
	_btnClose = ui("_btnClose") as BaseButton
	_init_()


## the subclass layout
func _getCCSFile() -> String:
	return ""


func _init_() -> void:
	_initEvents()
	_initStates()
	_initLevelProgress()
	_localize()


func _localize() -> void:
	GuildLobbyUtils.setText(ui("_txtTotalXP"), Localization.text("txt_guild_total_xp"))


func _initEvents() -> void:
	_btnClose.pressed.connect(_onBtnCloseClicked)
	(ui("_btnCopyGuildID") as BaseButton).pressed.connect(_onBtnCopyIDClicked)


func _initStates() -> void:
	_initTableView()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


func _initTableView() -> void:
	var tableView := ui("_tableView") as Control
	_scrollList = ScrollList.new()
	_scrollList.position = Vector2.ZERO
	_scrollList.size = tableView.size
	_scrollList.custom_minimum_size = tableView.size
	_scrollList.separation = ITEM_MARGIN
	_scrollList.item_align = ScrollList.ItemAlign.CENTER
	tableView.add_child(_scrollList)
	_scrollList.item_clicked.connect(_onItemClicked)


## the list area grew / shrank (GuildMineDetailPopup._layout)
func _resizeTableView() -> void:
	var tableView := ui("_tableView") as Control
	_scrollList.size = tableView.size
	_scrollList.custom_minimum_size = tableView.size


## _ccs builds `new GuildLevelProgressWidget()` at _nodeLevelProgress
func _initLevelProgress() -> void:
	var placeholder := ui("_nodeLevelProgress") as Control
	var cls := GuildLobbyUtils.viewClass("GuildLevelProgressWidget")
	if placeholder and cls and cls.get_script_method_list().any(func(m): return m.get("name") == "adoptFrom"):
		_levelProgress = cls.call(&"adoptFrom", placeholder)


func _initLocation() -> void:
	_locationWidget = GuildLobbyUtils.callStatic("GuildLocationWidget", "create")
	if _locationWidget is Node:
		(ui("_nodeLocationWidget") as Node).add_child(_locationWidget)
	# TODO(location group): GuildLocationWidget not ported yet -> no location shown
	updateLocationWidget(_info)


func updateLocationWidget(info: GuildData) -> void:
	if info == null:
		return
	var locationCode := info.getLocationCode()
	if GuildLobbyUtils.isValid(_locationSelectWidget):
		GuildLobbyUtils.callIf(_locationSelectWidget, &"selectOptionId", [locationCode])
	if GuildLobbyUtils.isValid(_locationWidget):
		GuildLobbyUtils.callIf(_locationWidget, &"setLocationCode", [locationCode])


func _onBtnCopyIDClicked() -> void:
	if _info == null:
		return
	var guildId := _info.getGuildID()
	if guildId:
		DisplayServer.clipboard_set(str(guildId))
		GuildManager.notifyBot(Localization.text("txt_copy_successfully"))


func setGuildInfo(info: GuildData) -> void:
	if info == null:
		return
	_info = info
	setCommonInfo(info)
	var guildMembers := info.getGuildMembers()
	if guildMembers.size() > 0:
		setMembers(guildMembers)
	else:
		GuildNetworkHandler.getInstance().sendGuildMembersInfoRequest(info.getGuildID())
	_initLocation()


func setCommonInfo(info: GuildData) -> void:
	if info == null:
		return
	GuildLobbyUtils.setText(ui("_txtGuildID"), str(info.getGuildID()))
	GuildLobbyUtils.setText(ui("_txtGuildName"), MeowUtils.sortenString(info.getGuildName(), 20, "..."))
	GuildLobbyUtils.setText(ui("_txtGuildDescription"), info.getGuildDescription())
	GuildLobbyUtils.setText(ui("_txtCreationDate"), info.getCreateDateString())
	GuildLobbyUtils.setText(ui("_txtGuildLevel"), "Lv." + str(info.getLevel()))
	var guildNumMember := info.getGuildNumMember()
	if not guildNumMember.is_empty() and hasUi("_txtMember"):
		GuildLobbyUtils.setText(ui("_txtMember"), "%d/%d" % [int(guildNumMember.get("current", 0)), int(guildNumMember.get("max", 0))])
	Utility.reloadImageTexture(ui("_imgBadge") as Control, GuildUtils.getGuildBadgeFile(info.getGuildAvatar()))
	setExpInfo(info.getLevel(), info.getGuildExpInfo())


## expInfo: {currentExp, nextExp}
func setExpInfo(level: int, expInfo) -> void:
	var node := ui("_nodeLevelProgress") as Control
	node.visible = expInfo != null
	if expInfo == null:
		return
	var currentExp := float(expInfo.get("currentExp", 0))
	var nextExp := float(expInfo.get("nextExp", 0))
	if _levelProgress != null and is_instance_valid(_levelProgress) and _levelProgress.has_method(&"setData"):
		_levelProgress.setData(level, currentExp, nextExp)
	else:
		_setLevelProgress(currentExp, nextExp)


## GuildLevelProgressWidget.setData on the instanced layout (until that widget is ported)
func _setLevelProgress(currentExp: float, nextExp: float) -> void:
	var progressStr := ""
	var percent := 0.0
	if nextExp > 0:
		progressStr = GuildUtils.formatNumber(currentExp) + "/" + GuildUtils.formatNumber(nextExp)
		percent = currentExp / nextExp * 100
	else:
		progressStr = GuildUtils.formatNumber(currentExp) + " (MAX)"
		percent = 100
	percent = clampf(percent, 0, 100)
	GuildLobbyUtils.setText(ui("_txtProgressLevel"), progressStr)
	var bar := ui("_imgProgressBar") as Control
	var layout := ui("_layoutLevelProgress") as Control
	if bar and layout:
		UIUtils.setCocosWidth(bar, (layout.size.x - 4) * percent / 100)


func setMembers(members: Array) -> void:
	if members == null or members.is_empty():
		_members = []
		reloadData()
		return
	GuildUtils.sortMembers(members)
	_members = members
	reloadData()
	_scrollList.scroll_to_top()


func reloadData() -> void:
	_scrollList.clear_items()
	for i in _members.size():
		var item := GuildMemberMilestone.create()
		_scrollList.add_item(item)
		updateItemWhenViewable(item, i)


func updateItemWhenViewable(item: GuildMemberMilestone, idx: int) -> void:
	var info: GuildMemberData = _members[idx]
	if info == null:
		return
	item.setInfo(info, idx + 1)
	if _showGoldMode:
		item.setGoldMode()


func getItems() -> Array:
	return _scrollList.get_items()


func _onItemClicked(item: Control) -> void:
	if item is GuildMemberMilestone:
		onShowUserDetail((item as GuildMemberMilestone).getInfo(), GuildLobbyUtils.centerIn(item, self))


func getGuildID() -> int:
	return _info.getGuildID() if _info else -1


func getGuildId() -> int:
	return getGuildID()


## position: in this popup's coordinates
func onShowUserDetail(info: GuildMemberData, position: Vector2) -> void:
	if _info == null or info == null:
		return
	var meInGuild := _info.getMe()
	if not GuildLobbyUtils.isValid(_memberDetailPopup):
		_memberDetailPopup = GuildMemberDetailLeader.create() if meInGuild and meInGuild.checkPosition(C.MEMBER_POSITION.LEADER) \
			else GuildMemberDetail.create()
		_memberDetailPopup.setInfo(info)
		add_child(_memberDetailPopup)
		_memberDetailPopup.showAt(position)


func hideUserDetail() -> void:
	if GuildLobbyUtils.isValid(_memberDetailPopup):
		_memberDetailPopup.hide_popup()
		_memberDetailPopup = null


func getMemberDetailPopup():
	return _memberDetailPopup


func removeMember(userId: int) -> void:
	var index := getItemIndex(userId)
	if index >= 0:
		_members.remove_at(index)
		reloadData()


func getItemIndex(userId: int) -> int:
	for i in _members.size():
		var member: GuildMemberData = _members[i]
		if member and member.getUserID() == userId:
			return i
	return -100


func _enter_tree() -> void:
	GuildManager.getInstance().setGuildDetailPopup(self)


func _exit_tree() -> void:
	if GuildManager.getInstance().getGuildDetailPopup() == self:
		GuildManager.getInstance().setGuildDetailPopup(null)


func setIsFromMainLayer(isFromMainLayer: bool) -> void:
	_isFromMainLayer = isFromMainLayer


## a pop-in (ActionUtils.scaleIn): visible, from 85 % to full size
static func _scaleIn(node: Control, duration: float = 0.2, delay: float = 0.0) -> void:
	node.visible = true
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * 0.85
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## ActionUtils.scaleOut: shrink then hide
static func _scaleOut(node: Control, duration: float = 0.2) -> void:
	node.pivot_offset = node.size * 0.5
	var t := node.create_tween()
	t.tween_property(node, "scale", Vector2.ONE * 0.85, duration)
	t.tween_callback(func(): node.visible = false)

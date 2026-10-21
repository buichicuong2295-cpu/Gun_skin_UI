## GuildMailPopup — ported from src/game/guild/view/guild-mail/GuildMailPopup.js (layout Ccs.GuildMailPopup)
## My guild's mailbox (leader / deputy), 2 tabs: the applications to join (accept / decline, a handled one fades out)
## and inviting: my friends who are not in the guild nor invited yet, or the users found by name (search box).
class_name GuildMailPopup
extends PopupBehavior

const C := preload("res://scripts/guild/guild_constants.gd")
const TAB := {NONE = 0, MAIL = 1, INVITE = 2}
const TAG_CELL_ITEM := 123

var _guildId := 0
var _forms: Array = []  # GuildUserApplicationForm
var _formMilestones: Array = []  # GuildApplicationFormMilestone
var _invites: Array = []  # GuildMemberData (search results)
var _searchMilestones: Array = []  # GuildInviteMilestone
var _inviteMilestones: Array = []  # GuildInviteMilestone (friends)
var _listFriends: Array = []  # GuildMemberData
var _index: int = TAB.NONE
var _strBeforeSearching := ""
var _btnActiveY := 0.0
var _btnDeActiveY := 0.0
var _listMail: ScrollList = null
var _listInvite: ScrollList = null
var tableViewFriend: ScrollList = null
var _editBox: LineEdit = null


static func create() -> GuildMailPopup:
	return GuildMailPopup.new()


## parent: null = the running scene
static func showPopup(parent: Node, guildId: int, tab: int) -> GuildMailPopup:
	var onScene := parent == null
	if onScene:
		parent = PopupManager.getParentForPopup()
	if parent == null or parent.has_node("GuildMailPopup"):
		return null
	var popup := GuildMailPopup.create()
	popup.name = "GuildMailPopup"
	if onScene:
		popup.z_index = PopupManager.POPUP_ZORDER
	parent.add_child(popup)
	popup.show_popup()
	popup.setGuildID(guildId)
	popup.setTab(tab)
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildMailPopup)
	_initPopup()
	_initComponents()
	_initData()
	_initEvents()
	_initStates()
	_localize()


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _localize() -> void:
	var txtMail := ui("_txtMail") as Label
	var txtInvite := ui("_txtInvite") as Label
	txtMail.text = Localization.text("txt_guild_application")
	txtInvite.text = Localization.text("txt_invite_friend")
	GuildLobbyUtils.setText(ui("_txtSearch"), Localization.text("txt_find") + "...")
	GuildLobbyUtils.setText(ui("_txtNoneInvite"), Localization.text("txt_player_not_found"))
	TextUtils.fitTextWidth(txtMail, (ui("_btnMail") as Control).size.x * 0.85)
	TextUtils.fitTextWidth(txtInvite, (ui("_btnInvite") as Control).size.x * 0.85)


func _initData() -> void:
	var imgPopup := ui("_imgPopup") as Control
	_btnActiveY = imgPopup.size.y * 0.96
	_btnDeActiveY = imgPopup.size.y * 0.945


func _initEvents() -> void:
	(ui("_btnMail") as BaseButton).pressed.connect(_activeTab.bind(TAB.MAIL))
	(ui("_btnInvite") as BaseButton).pressed.connect(_activeTab.bind(TAB.INVITE))


func _initStates() -> void:
	for n in ["_btnMail", "_btnInvite"]:
		(ui(n) as Control).show_behind_parent = true  # setLocalZOrder(-1)
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_listViewInvite") as Control).visible = false


func _initComponents() -> void:
	_initSearchBox()
	_listMail = _newList(ui("_listViewMail") as Control)
	_listInvite = _newList(ui("_listViewInvite") as Control)
	_initTableViewFriend()


func _newList(host: Control) -> ScrollList:
	var l := ScrollList.new()
	l.position = Vector2.ZERO
	l.size = host.size
	l.custom_minimum_size = host.size
	l.separation = 0
	l.item_align = ScrollList.ItemAlign.CENTER
	host.add_child(l)
	return l


## the cc.EditBox (opacity 0) over _imgEditBoxTouch; the labels show the keyword
func _initSearchBox() -> void:
	var touch := ui("_imgEditBoxTouch") as Control
	touch.mouse_filter = Control.MOUSE_FILTER_PASS
	_editBox = LineEdit.new()
	_editBox.set_anchors_preset(Control.PRESET_FULL_RECT)
	_editBox.flat = true
	_editBox.text = ""
	_editBox.focus_entered.connect(editBoxEditingDidBegin.bind(_editBox))
	_editBox.text_submitted.connect(func(_t): editBoxReturn(_editBox); _editBox.release_focus())
	_editBox.focus_exited.connect(func(): editBoxEditingDidEnd(_editBox))
	touch.add_child(_editBox)


## the friends list (cc.TableView) at the place of _listViewInvite
func _initTableViewFriend() -> void:
	var listViewInvite := ui("_listViewInvite") as Control
	tableViewFriend = ScrollList.new()
	tableViewFriend.size = listViewInvite.size
	tableViewFriend.custom_minimum_size = listViewInvite.size
	tableViewFriend.separation = 0
	tableViewFriend.item_align = ScrollList.ItemAlign.CENTER
	(ui("_imgInviteBox") as Control).add_child(tableViewFriend)
	tableViewFriend.position = listViewInvite.position


func adjustSearchBox() -> void:
	var keyword := _editBox.text if _editBox else ""
	var hasKeyword := keyword != ""
	(ui("_txtSearch") as Control).visible = not hasKeyword
	(ui("_txtSearchName") as Control).visible = hasKeyword


func editBoxReturn(_editBox_: LineEdit = null) -> void:
	var txtSearchName := ui("_txtSearchName") as Label
	txtSearchName.text = _editBox.text
	adjustSearchBox()
	TextUtils.fitTextWidth(txtSearchName, (ui("_imgSearchInvite") as Control).size.x - 20)


func editBoxEditingDidBegin(editBox: LineEdit = null) -> void:
	if editBox:
		editBox.text = ""
	(ui("_txtSearch") as Control).visible = false
	(ui("_txtSearchName") as Control).visible = false
	_strBeforeSearching = _editBox.text


func editBoxEditingDidEnd(_editBox_: LineEdit = null) -> void:
	editBoxReturn()
	var keyword := _editBox.text
	if keyword != "" and keyword != _strBeforeSearching:
		GuildNetworkHandler.getInstance().sendGuildSearchUserRequest(keyword)


func setGuildID(guildId: int) -> void:
	_guildId = guildId
	_syncData(GuildManager.getInstance().getGuildInfo(guildId))


func _syncData(info: GuildData) -> void:
	if info == null:
		return
	setForms(info.getGuildApplicationForms())


func setForms(forms: Array) -> void:
	_forms = forms
	_formMilestones = []
	_listMail.clear_items()
	for info in forms:
		var ui_ := GuildApplicationFormMilestone.create()
		_listMail.add_item(ui_)
		ui_.setInfo(info)
		_formMilestones.append(ui_)


func setInvites(users: Array) -> void:
	_invites = users
	_searchMilestones = []
	_listInvite.clear_items()
	(ui("_listViewInvite") as Control).visible = true
	tableViewFriend.visible = false
	for info in users:
		var ui_ := GuildInviteMilestone.create()
		_listInvite.add_item(ui_)
		ui_.setInfo(info)
		if GuildManager.INVITED_USER.has(info.getUserID()):
			ui_.onInviteSuccessfully()
		_searchMilestones.append(ui_)
	(ui("_pnlNoneInvite") as Control).visible = users.size() <= 0


func _activeTab(index: int) -> void:
	if _index == index:
		return
	_index = index
	var isMailTab: bool = index == TAB.MAIL
	var isInviteTab: bool = index == TAB.INVITE
	var btnMail := ui("_btnMail") as BaseButton
	var btnInvite := ui("_btnInvite") as BaseButton
	btnMail.disabled = isMailTab
	(ui("_pnlMail") as Control).visible = isMailTab
	UIUtils.setCocosY(btnMail, _btnActiveY if isMailTab else _btnDeActiveY)
	UIUtils.setCocosY(btnInvite, _btnActiveY if isInviteTab else _btnDeActiveY)
	btnMail.show_behind_parent = not isMailTab
	btnInvite.show_behind_parent = not isInviteTab
	btnInvite.disabled = isInviteTab
	(ui("_pnlInvite") as Control).visible = isInviteTab
	if isInviteTab:
		reloadTableViewFriend()


func setTab(index: int) -> void:
	_activeTab(index)


func getTab() -> int:
	return _index


func onBrowseForm(data) -> void:
	if not (data is Dictionary):
		return
	var action := int(data.get("action", 0))
	var formId := int(data.get("formID", 0))
	if _guildId != int(data.get("guildID", 0)):
		return
	if action in [C.APPLICATION_PROCESS.ACCEPT, C.APPLICATION_PROCESS.DECLINE, C.APPLICATION_PROCESS.USER_JOINED_OTHER_GUILD]:
		removeForm(formId)


func removeForm(formId: int) -> void:
	var index := getFormIndex(formId)
	if index < 0:
		return
	var form: GuildApplicationFormMilestone = _formMilestones[index]
	if form:
		form.runActionDisappear()
	get_tree().create_timer(0.2).timeout.connect(func():
		if not is_instance_valid(self) or not is_instance_valid(form):
			return
		_listMail.remove_item(form)
		form.queue_free()
		_formMilestones.erase(form))


func getFormIndex(formId: int) -> int:
	for i in _formMilestones.size():
		var form: GuildApplicationFormMilestone = _formMilestones[i]
		if form and form.getFormID() == formId:
			return i
	return -100


func onInviteUser(data) -> void:
	if not (data is Dictionary):
		return
	var user := GuildMemberData.createFromFlatBuffer(data.get("user"))
	var invitation := getInviteMilestone(user.getUserID() if user else -1)
	if invitation:
		invitation.onInviteSuccessfully()


func getInviteMilestone(userId: int) -> GuildInviteMilestone:
	for invitation in _searchMilestones:
		if is_instance_valid(invitation) and invitation.getUserID() == userId:
			return invitation
	for invitation in _inviteMilestones:
		if is_instance_valid(invitation) and invitation.getUserID() == userId:
			return invitation
	return null


## data: {users: Array of ica.protocol.guild.GuildMemberInfo dicts}
func onSearchUserResponse(data) -> void:
	if not (data is Dictionary):
		return
	var users: Array = (data.get("users", []) as Array).map(func(u): return GuildMemberData.createFromFlatBuffer(u))
	setInvites(users)


## data: {guildID, forms: Array of flat dicts}
func onGetForms(data) -> void:
	if not (data is Dictionary):
		return
	var guildId := int(data.get("guildID", 0))
	var forms: Array = (data.get("forms", []) as Array).map(func(f): return GuildUserApplicationForm.createFromFlatBuffer(f))
	if _guildId == guildId and forms.size() > 0:
		setForms(forms)


func _enter_tree() -> void:
	EventBus.addListenerToNode(self, CustomEvent.ON_GUILD_GET_FORMS, onGetForms)
	EventBus.addListenerToNode(self, CustomEvent.ON_GUILD_BROWSE_FORM, onBrowseForm)
	EventBus.addListenerToNode(self, CustomEvent.ON_GUILD_INVITE_USER, onInviteUser)
	EventBus.addListenerToNode(self, CustomEvent.ON_GUILD_SEARCH_USER, onSearchUserResponse)


## my friends who are not in my guild and not invited yet
func reloadTableViewFriend() -> void:
	_inviteMilestones = []
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	var listFriends: Array = FriendModule.getInstance().getData().getListFriendsSortedByConditions().duplicate()
	listFriends = listFriends.filter(func(item): return item != null and myGuild != null \
		and myGuild.getMemberByUserID(item.getId()) == null and not GuildManager.INVITED_USER.has(item.getId()))
	_listFriends = listFriends.map(func(item): return GuildMemberData.createFromFriendData(item))
	tableViewFriend.clear_items()
	for friend in _listFriends:
		var item := GuildInviteMilestone.create()
		tableViewFriend.add_item(item)
		item.setInfo(friend)
		_inviteMilestones.append(item)


func numberOfCellsInTableView(_table = null) -> int:
	return _listFriends.size()


func getFormMilestones() -> Array: return _formMilestones
func getSearchMilestones() -> Array: return _searchMilestones
func getInviteMilestones() -> Array: return _inviteMilestones

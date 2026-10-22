## GuildSearchPopup — ported from src/game/guild/view/GuildSearchPopup.js (GuildSearchPopup, layout
## Ccs.GuildSearchPopup): the lobby guild button's screen when I have no guild: GuildSearchInfoPopup's list with the
## guilds that invited me on top (join / decline), "create a guild", "quick join", the cheat button (not live);
## the header shows a callout and opens the "you were removed" notices when I was kicked.
class_name GuildSearchPopup
extends GuildSearchInfoPopup

const POPUP_NAME := "GuildSearchPopup"

var _invitationTitleSlot: Control = null


## GuildSearchPopup.showPopupSearch
static func showPopupSearch() -> GuildSearchPopup:
	# TODO(GĐ4): SystemModule.sendClientLogRequest("GuildSearchPopup") (client log not ported)
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var popup := GuildSearchPopup.new()
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.show_popup()
	return popup


func _getCCSFile() -> String:
	return Ccs.GuildSearchPopup


func _localize() -> void:
	super()
	var txtCreate: Label = ui("_txtCreateGuild")
	txtCreate.text = Localization.text("txt_create_guild")
	(ui("_txtInvitation") as Label).text = Localization.text("txt_have_guild_invitation")
	_txtNote.text = Localization.text("txt_guild_search_note")
	Utility.reloadImageTexture(ui("_imgTitle"), "guild_title.png")
	TextUtils.fitTextWidth(txtCreate, (ui("_btnCreateGuild") as Control).size.x * 0.9)
	var txtQuickJoin: Label = ui("_txtQuickJoin")
	txtQuickJoin.text = Localization.text("txt_guild_quick_join")
	TextUtils.fitTextWidth(txtQuickJoin, (ui("_btnQuickJoin") as Control).size.x * 0.9)


func _initCCS() -> void:
	super()
	(ui("_btnCheat") as Control).visible = not GC.isLive()


func _initEvents() -> void:
	super()
	(ui("_btnCreateGuild") as BaseButton).pressed.connect(_onBtnCreateGuildClicked)
	(ui("_btnQuickJoin") as BaseButton).pressed.connect(_onBtnQuickJoinClicked)
	_imgHeader.gui_input.connect(_onImgHeaderTouched)
	(ui("_btnCheat") as BaseButton).pressed.connect(_onBtnCheatClicked)


func _getBtnQuickJoin() -> Control:
	return ui("_btnQuickJoin")


## an invitation answered: its row (and the invitations title when it was the last) leaves the list
func onBrowseGuildInvitation(response) -> void:
	if response == null:
		return
	var guildId := int(response.get("guildID", 0))
	var invitationMilestones := _milestones.filter(func(m): return m is GuildInvitationToJoinMilestone)
	if invitationMilestones.is_empty():
		return
	var index := -1
	for i in invitationMilestones.size():
		if invitationMilestones[i].getGuildId() == guildId:
			index = i
			break
	if index < 0:
		return
	var milestone = _milestones[index]
	if not is_instance_valid(milestone):
		return
	var slot: Control = milestone.get_parent()
	if not is_instance_valid(slot):
		return
	_scrollList.remove_item(slot)
	_milestones.remove_at(index)
	if invitationMilestones.size() == 1 and is_instance_valid(_invitationTitleSlot):
		_scrollList.remove_item(_invitationTitleSlot)
		_invitationTitleSlot = null


func _onBtnCreateGuildClicked() -> void:
	GuildInfoPopup.showPopup(GuildInfoPopup.TYPE.CREATION)


func _onBtnQuickJoinClicked() -> void:
	GuildManager.getInstance().requestQuickJoin()


func _onImgHeaderTouched(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed):
		return
	if _hasNotify():
		GuildInvitationJoinPopup.showPopup(self)


func _checkInvitations() -> void:
	if not _hasNotify():
		return
	var callout: Control = ui("_imgCalloutInvitation")
	callout.visible = true
	callout.modulate.a = 0
	var t := callout.create_tween()
	t.tween_interval(0.5)
	t.tween_property(callout, "modulate:a", 1.0, 0.3)


## the kick notices (JS leaves the invitations out: they are in the list)
func _hasNotify() -> bool:
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	var notifies: Array = commonInfo.getKickedNotifies() if commonInfo else []
	return notifies.size() > 0


## (no column layout here)
func setMilestoneState() -> void:
	pass


## onEnter: as the base (the JS calls checkAndInitFuncQueue / sendGetInviteGuildsRequest again, once is enough)
func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, CustomEvent.ON_BROWSE_INVITATION_TO_JOIN_GUILD, onBrowseGuildInvitation)


func _onEnterTransitionDidFinish() -> void:
	super()
	if is_instance_valid(self) and is_inside_tree():
		_checkInvitations()


## the guilds that invited me (of the selected province), under their title, before the list
func _addInvitationGuild(_page_: int) -> void:
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	var guilds: Array = commonInfo.getGuildsInvitation() if commonInfo else []
	var selectedProvince := _locationSelectWidget.getSelectedId()
	if selectedProvince.to_int() > 0:
		guilds = guilds.filter(func(g): return g.getLocationCode() == selectedProvince)
	if guilds.is_empty():
		return
	_invitationTitleSlot = createTitleSlot(Localization.text("txt_guild_invitation_list"), 50)
	_scrollList.add_item(_invitationTitleSlot)
	for info in guilds:
		var r := GuildInvitationToJoinMilestone.createSlot(info)
		_milestones.append(r["milestone"])
		_scrollList.add_item(r["slot"])


func _onBtnCheatClicked() -> void:
	GuildManager.getInstance().showCheatMenu(self)

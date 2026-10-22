## GuildInvitationJoinPopup — ported from src/game/guild/view/invitation-to-join/GuildInvitationToJoinPopup.js
## (layout Ccs.GuildInvitationToJoinPopup): the guilds that invited me + "you were removed from ..." notices
## (the search popup's header opens it when I was kicked). Invitations answered elsewhere fade out of the list.
class_name GuildInvitationJoinPopup
extends PopupBehavior

const POPUP_NAME := "GuildInvitationJoinPopup"

var _milestones: Array = []  # GuildInvitationToJoinMilestone / GuildKickNotifyMilestone
var _scrollList: ScrollList = null


static func create() -> GuildInvitationJoinPopup:
	return GuildInvitationJoinPopup.new()


## parent: default the running scene
static func showPopup(parent: Node = null) -> GuildInvitationJoinPopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null(POPUP_NAME):
		return null
	var popup := GuildInvitationJoinPopup.create()
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildInvitationToJoinPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched
	(ui("_txtInvite") as Label).text = Localization.text("txt_invite_me")
	TextUtils.fitTextWidth(ui("_txtInvite"), (ui("_imgTab") as Control).size.x * 0.95)
	var list: Control = ui("_listView")
	_scrollList = ScrollList.new()
	_scrollList.size = list.size
	_scrollList.custom_minimum_size = list.size
	_scrollList.item_align = ScrollList.ItemAlign.CENTER
	_scrollList.clip_contents = true
	list.add_child(_scrollList)
	_scrollList.item_clicked.connect(func(item: Control):
		var m = item.get_child(0) if item.get_child_count() > 0 else null
		if m and m.has_method(&"onMilestonePressed"):
			m.onMilestonePressed())


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _ready() -> void:
	super()
	_syncData()
	EventBus.addListenerToNode(self, CustomEvent.ON_GET_INVITATION_TO_JOIN_GUILD, onGetGuildInvitations)
	EventBus.addListenerToNode(self, CustomEvent.ON_BROWSE_INVITATION_TO_JOIN_GUILD, onBrowseGuildInvitation)


## the kick notices only (JS keeps the invitations out of this popup)
func _syncData() -> void:
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	var notifies: Array = commonInfo.getKickedNotifies() if commonInfo else []
	setMilestones([], notifies)


## guilds: GuildData invitations; notifies: GuildData I was kicked from
func setMilestones(guilds: Array, notifies: Array) -> void:
	_milestones = []
	_scrollList.clear_items()
	for info in guilds:
		var m := GuildInvitationToJoinMilestone.create()
		m.setInfo(info)
		_milestones.append(m)
		_scrollList.add_item(GuildInfoUi.createMileStoneSlot(GuildInvitationToJoinMilestone.SIZE, m))
	for notify in notifies:
		var m := GuildKickNotifyMilestone.create()
		m.setInfo(notify)
		_milestones.append(m)
		_scrollList.add_item(GuildInfoUi.createMileStoneSlot(GuildInvitationToJoinMilestone.SIZE, m))


## data: ica.proto.guild.ResponseGuildInvitationGet {guilds}
func onGetGuildInvitations(response) -> void:
	if not is_instance_valid(self) or response == null:
		return
	var guilds: Array = response.get("guilds", []).map(func(g): return GuildData.createFromProtobufObj(g))
	setMilestones(guilds, [])


## data: GuildBrowseInvitationResponse {guildID, action}
func onBrowseGuildInvitation(response) -> void:
	if not is_instance_valid(self) or response == null:
		return
	removeMilestone(int(response.get("guildID", 0)))


func removeMilestone(guildId: int) -> void:
	var index := getMilestoneIndex(guildId)
	if index < 0:
		return
	var milestone = _milestones[index]
	if milestone:
		milestone.runActionDisappear()
	get_tree().create_timer(0.2).timeout.connect(func():
		if not is_instance_valid(self):
			return
		_milestones.remove_at(index)
		var items := _scrollList.get_items()
		if index < items.size():
			_scrollList.remove_item(items[index]))


func getMilestoneIndex(guildId: int) -> int:
	for i in _milestones.size():
		var m = _milestones[i]
		if m and m.getGuildID() == guildId:
			return i
	return -100


func getMilestones() -> Array:
	return _milestones

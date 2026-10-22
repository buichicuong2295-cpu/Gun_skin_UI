## GuildInvitationToJoinMilestone — ported from src/game/guild/view/invitation-to-join/GuildInvitationToJoinMilestone.js
## (layout Ccs.GuildInvitationToJoinMilestone, nested GuildLocationWidget): a guild that invited me: badge, level,
## name, province; join / decline the invitation; a tap opens the guild's detail. Zero-size node: its origin is the
## milestone's centre (SIZE). createSlot(info) -> {slot, milestone} (the slot is the list item).
class_name GuildInvitationToJoinMilestone
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const SIZE := Vector2(551, 130)

var _info: GuildData = null
var _locationWidget: GuildLocationWidget = null


static func create() -> GuildInvitationToJoinMilestone:
	var m := GuildInvitationToJoinMilestone.new()
	m.syncAllChild(Ccs.GuildInvitationToJoinMilestone)
	m._init_()
	return m


## {slot: Control, milestone: GuildInvitationToJoinMilestone}
static func createSlot(info: GuildData) -> Dictionary:
	var milestone := GuildInvitationToJoinMilestone.create()
	if info:
		milestone.setInfo(info)
	var slot := GuildInfoUi.createMileStoneSlot(SIZE, milestone)
	return {"slot": slot, "milestone": milestone}


func _init_() -> void:
	_locationWidget = GuildLocationWidget.adoptFrom(ui("_locationWidget"))
	(ui("_txtJoin") as Label).text = Localization.text("txt_join")
	(ui("_txtDecline") as Label).text = Localization.text("txt_decline")
	TextUtils.fitTextWidth(ui("_txtJoin"), (ui("_btnJoin") as Control).size.x * 0.9)
	TextUtils.fitTextWidth(ui("_txtDecline"), (ui("_btnDecline") as Control).size.x * 0.9)
	(ui("_btnJoin") as BaseButton).pressed.connect(_onBtnJoinClicked)
	(ui("_btnDecline") as BaseButton).pressed.connect(_onBtnDeclineClicked)
	(ui("_layoutRoot") as Control).mouse_filter = Control.MOUSE_FILTER_PASS  # initPressableWidget: the list routes taps


func _onBtnJoinClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendBrowseGuildInviteRequest(_info.getGuildID(), C.INVITATION_PROCESS.ACCEPT)


func _onBtnDeclineClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendBrowseGuildInviteRequest(_info.getGuildID(), C.INVITATION_PROCESS.DECLINE)


## _onMilestonePressed: the guild's detail over the search popup
func onMilestonePressed() -> void:
	var parent = GuildManager.getInstance().getGuildSearchPopup()
	GuildInfoUi.callView("GuildDetailPopup", "showPopup", [parent, _info])


func setInfo(info: GuildData) -> void:
	if info == null:
		return
	_info = info
	(ui("_txtLevel") as Label).text = "Lv." + str(info.getLevel())
	_locationWidget.setLocationCode(info.getLocationCode())
	(ui("_txtGuildName") as Label).text = info.getGuildName()
	Utility.reloadImageTexture(ui("_imgBadge"), GuildUtils.getGuildBadgeFile(info.getGuildAvatar()))


func getGuildId() -> int:
	return _info.getGuildID() if _info else -1


## GuildInvitationJoinPopup.getMilestoneIndex calls getGuildID (JS)
func getGuildID() -> int:
	return getGuildId()


func runActionDisappear() -> void:
	(ui("_btnJoin") as BaseButton).disabled = true
	(ui("_btnDecline") as BaseButton).disabled = true
	create_tween().tween_property(self, "modulate:a", 0.0, 0.2)

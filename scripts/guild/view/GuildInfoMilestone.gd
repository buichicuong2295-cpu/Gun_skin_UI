## GuildInfoMilestone — ported from src/game/guild/view/GuildInfoMilestone.js (layout Ccs.GuildInfoMilestone, nested
## GuildLocationWidget): a guild of the search list: badge, level, name, members, required level, province; join /
## cancel the join request; a tap opens the guild's detail. Zero-size node: its origin is the milestone's centre
## (GuildInfoMilestone.SIZE). GuildInfoMilestonePool is not kept (Godot frees the list items).
class_name GuildInfoMilestone
extends BaseNode

const C := preload("res://scripts/guild/guild_constants.gd")
const SIZE := Vector2(551, 130)

var _info: GuildData = null
var _rootScale := 1.0
var _locationWidget: GuildLocationWidget = null
var _imgMilestone: Control
var _btnJoin: BaseButton
var _btnCancel: BaseButton


static func create() -> GuildInfoMilestone:
	var m := GuildInfoMilestone.new()
	m.syncAllChild(Ccs.GuildInfoMilestone)
	m._init_()
	m._localize()
	return m


func _init_() -> void:
	_imgMilestone = ui("_imgMilestone")
	_btnJoin = ui("_btnJoin")
	_btnCancel = ui("_btnCancel")
	_locationWidget = GuildLocationWidget.adoptFrom(ui("_locationWidget"))
	_rootScale = _imgMilestone.scale.x
	_imgMilestone.pivot_offset = _imgMilestone.size * 0.5
	_imgMilestone.mouse_filter = Control.MOUSE_FILTER_PASS  # enableTouched (the list routes the tap)
	_btnJoin.pressed.connect(_onBtnJoinClicked)
	_btnCancel.pressed.connect(_onBtnCancelClicked)


func _localize() -> void:
	(ui("_txtJoin") as Label).text = Localization.text("txt_join")
	(ui("_txtCancel") as Label).text = Localization.text("txt_cancel")
	(ui("_txtGuildMemberTitle") as Label).text = Localization.text("txt_guild_member_title")
	(ui("_txtGuildRequireLevelTitle") as Label).text = Localization.text("txt_gift_request")
	TextUtils.fitTextWidth(ui("_txtJoin"), _btnJoin.size.x * 0.9)
	TextUtils.fitTextWidth(ui("_txtCancel"), _btnCancel.size.x * 0.9)


func reset() -> void:
	visible = true
	modulate.a = 1.0


## _onMilestoneTouched (TOUCH_ENDED): the guild's detail over the search popup
func onMilestonePressed() -> void:
	_imgMilestone.scale = Vector2.ONE * _rootScale * 0.985
	create_tween().tween_property(_imgMilestone, "scale", Vector2.ONE * _rootScale, 0.08)
	var parent = GuildManager.getInstance().getGuildSearchPopup()
	GuildInfoUi.callView("GuildDetailPopup", "showPopup", [parent, _info])


func _onBtnJoinClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendGuildJoinRequest(_info.getGuildID(), C.JOIN_ACTION.JOIN)


func _onBtnCancelClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendGuildJoinRequest(_info.getGuildID(), C.JOIN_ACTION.CANCEL_JOIN)


func setInfo(info: GuildData) -> void:
	if info == null:
		return
	_info = info
	var guildNumMember := info.getGuildNumMember()
	var isFullMember := info.isFullMember()
	var meHasGuild := GuildManager.getInstance().hasGuild()
	var txtName: Label = ui("_txtGuildName")
	txtName.text = info.getGuildName()
	(ui("_txtGuildRequireLevel") as Label).text = "Lv." + str(info.getRequireLevel())
	(ui("_txtGuildMember") as Label).text = "%d/%d" % [int(guildNumMember.get("current", 0)), int(guildNumMember.get("max", 0))]
	(ui("_txtLevel") as Label).text = "Lv." + str(info.getLevel())
	_locationWidget.setLocationCode(info.getLocationCode())
	Utility.reloadImageTexture(ui("_imgBadge"), GuildUtils.getGuildBadgeFile(info.getGuildAvatar()))
	_btnJoin.scale = Vector2.ONE * 0.85
	_btnCancel.scale = Vector2.ONE * 0.85
	_btnJoin.visible = info.getStatus() == C.STATUS.CAN_JOIN and not meHasGuild and not isFullMember
	_btnCancel.visible = info.getStatus() == C.STATUS.SENT_JOIN and not meHasGuild
	LabelStyle.setFontSize(txtName, 24)
	txtName.remove_meta(&"_defaultFontSize")
	txtName.clip_text = false
	TextUtils.fitTextWidth(txtName, 165)


func getGuildId() -> int:
	return _info.getGuildID() if _info else -1


func getInfo() -> GuildData:
	return _info


func onJoinRequest() -> void:
	_btnCancel.visible = true
	_btnCancel.scale = Vector2.ONE * 0.85
	RewardActions.scaleOut(_btnJoin)
	RewardActions.scaleIn(_btnCancel, 0.2, 0.1)


func onCancelJoinRequest() -> void:
	_btnJoin.visible = true
	_btnJoin.scale = Vector2.ONE * 0.85
	RewardActions.scaleOut(_btnCancel)
	RewardActions.scaleIn(_btnJoin, 0.2, 0.1)


## GuildSearchInfoPopup: members / required level columns at 65 % / 85 % of the milestone
func setViewState() -> void:
	for n in ["_txtGuildMemberTitle", "_txtGuildMember"]:
		UIUtils.setCocosX(ui(n), _imgMilestone.size.x * 0.65)
	for n in ["_txtGuildRequireLevelTitle", "_txtGuildRequireLevel"]:
		UIUtils.setCocosX(ui(n), _imgMilestone.size.x * 0.85)

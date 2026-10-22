## GuildKickNotifyMilestone — ported from src/game/guild/view/invitation-to-join/GuildInvitationToJoinMilestone.js
## (GuildKickNotifyMilestone, layout Ccs.GuildKickNotifyMilestone): "you were removed from <guild>" with its badge.
## Zero-size node: its origin is the milestone's centre.
class_name GuildKickNotifyMilestone
extends BaseNode

const SIZE := Vector2(551, 130)

var _info: GuildData = null


static func create() -> GuildKickNotifyMilestone:
	var m := GuildKickNotifyMilestone.new()
	m.syncAllChild(Ccs.GuildKickNotifyMilestone)
	(m.ui("_imgMilestone") as Control).mouse_filter = Control.MOUSE_FILTER_PASS  # enableTouched
	return m


func setInfo(info: GuildData) -> void:
	if info == null:
		return
	_info = info
	var txt: Label = ui("_txtMessage")
	txt.text = Localization.text("txt_guild_you_kicked").replace("@guild@", info.getGuildName())
	TextUtils.adjustFontSizeWithArea(txt, Vector2(430, 75))
	Utility.reloadImageTexture(ui("_imgBadge"), GuildUtils.getGuildBadgeFile(info.getGuildAvatar()))


func getGuildId() -> int:
	return _info.getGuildID() if _info else -1


func getGuildID() -> int:
	return getGuildId()


func runActionDisappear() -> void:
	create_tween().tween_property(self, "modulate:a", 0.0, 0.2)

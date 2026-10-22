## GuildLeagueNotifyMilestone — ported from src/game/guild/view/guild-message/GuildLeagueNotifyMilestone.js
## A league result line: the tier medal, up / down arrow, "guild X went up / stayed / went down to tier Y".
class_name GuildLeagueNotifyMilestone
extends GuildMessageMilestone

var _imgPnl: Control = null
var _imgTier: Control = null
var _imgArrow: Control = null
var _txtMessage: Label = null


func _initCCS() -> void:
	syncAllChild(Ccs.GuildLeagueNotifyMessage)
	_imgPnl = ui("_imgPnl")
	_imgTier = ui("_imgTier")
	_imgArrow = ui("_imgArrow")
	_txtMessage = ui("_txtMessage")


func setInfo(info) -> void:
	if info == null:
		return
	_info = info
	var tier: int = info.getTier()
	Utility.reloadImageTexture(_imgTier, GuildUtils.getGuildMedalFile(tier))
	var message := ""
	var arrow := ""
	match info.getRankStatus():
		C.RANK_STATUS.DOWN:
			arrow = "icon_rank_down_1.png"
			message = Localization.text("txt_guild_league_rank_down_notify")
			_imgArrow.visible = true
		C.RANK_STATUS.STAND_BY:
			message = Localization.text("txt_guild_league_rank_standby_notify")
			_imgArrow.visible = false
		C.RANK_STATUS.UP:
			arrow = "icon_rank_up_1.png"
			message = Localization.text("txt_guild_league_rank_up_notify")
			_imgArrow.visible = true
	var guild := GuildManager.getInstance().getMyGuildInfo()
	var guildName := guild.getGuildName() if guild else ""
	var tierName := Localization.text("txt_guild_tier_" + str(tier))
	_txtMessage.text = message.replace("{guildName}", guildName).replace("{tier}", tierName)
	if arrow != "":
		Utility.reloadImageTexture(_imgArrow, arrow)


func getMilestoneSize() -> Vector2:
	var size := _imgPnl.size
	return Vector2(size.x, size.y + 25)

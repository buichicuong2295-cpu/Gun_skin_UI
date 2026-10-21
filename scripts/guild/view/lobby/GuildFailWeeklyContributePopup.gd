## GuildFailWeeklyContributePopup — ported from src/game/guild/view/guild-lobby/GuildFailWeeklyContributePopup.js
## (layout Ccs.GuildFailWeeklyContributePopup) "Last week's goal was missed": last week's progress and the warnings
## left; no warning left = the guild was disbanded, with a quick join button. Showing it marks the warning as seen.
class_name GuildFailWeeklyContributePopup
extends PopupBehavior

var _behavior: GuildWeeklyContributeBehavior = null


static func showPopup() -> GuildFailWeeklyContributePopup:
	return PopupManager.showLayerClass(GuildFailWeeklyContributePopup) as GuildFailWeeklyContributePopup


static func create() -> GuildFailWeeklyContributePopup:
	return GuildFailWeeklyContributePopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildFailWeeklyContributePopup)
	GuildLobbyUtils.applyTextures(self, "GuildFailWeeklyContributePopup")
	_behavior = GuildWeeklyContributeBehavior.new(self)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_initEvents()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


func _ready() -> void:
	super()
	syncData()


func _initEvents() -> void:
	(ui("_btnQuickJoin") as BaseButton).pressed.connect(_onBtnQuickJoinClicked)


func _onBtnQuickJoinClicked() -> void:
	GuildManager.getInstance().requestQuickJoin()
	hide_popup()


func syncData() -> void:
	var guildManager := GuildManager.getInstance()
	var contributeConfigData := guildManager.getContributeConfigData()
	if contributeConfigData == null:
		return
	var guildWeeklyContrib = contributeConfigData.getGuildWeeklyContrib()
	if guildWeeklyContrib == null:
		return
	var remainWarningCnt: int = guildWeeklyContrib.getRemainWarningCnt()
	var note2 := ui("_txtNote2") as Control
	if remainWarningCnt <= 0:
		GuildLobbyUtils.setText(note2, Localization.text("txt_guild_weekly_destroy_note")
			.replace("{}", str(guildWeeklyContrib.getWarningMax())))
		(ui("_btnQuickJoin") as Control).visible = true
		GuildLobbyUtils.setText(ui("_txtNote"), Localization.text("txt_guild_weekly_destroy"))
	else:
		GuildLobbyUtils.setText(note2, GuildWeeklyContributeBehavior.colorNote(
			Localization.text("txt_guild_weekly_fail_note")).replace("{}", str(remainWarningCnt)))
		(ui("_btnQuickJoin") as Control).visible = false
		note2.position.y += 20  # _txtNote2.y -= 20 (Cocos y up)
		GuildLobbyUtils.setText(ui("_txtNote"), Localization.text("txt_guild_weekly_fail"))
	_setWeeklyContributeData(contributeConfigData.getLastGuildWeeklyExpCnt(), contributeConfigData.getLastGuildWeeklyExpMax(), false)
	guildManager.cacheLastWeeklyWarningCount()


func _setWeeklyContributeData(currentExp: float, nextExp: float, hasAnim: bool = false) -> void:
	_behavior._setWeeklyContributeData(currentExp, nextExp, hasAnim)

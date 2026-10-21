## GuildWarningWeeklyContributePopup — ported from src/game/guild/view/guild-lobby/GuildWarningWeeklyContributePopup.js
## (layout Ccs.GuildWarningWeeklyContributePopup) "The weekly goal is not reached yet": progress, time left, the
## warnings left before the guild is disbanded; contribute (red dot = a free contribution) / the members' points.
## Shown once (the last day before the reset) — showing it marks the warning as seen.
class_name GuildWarningWeeklyContributePopup
extends PopupBehavior

var _behavior: GuildWeeklyContributeBehavior = null


static func showPopup() -> GuildWarningWeeklyContributePopup:
	return PopupManager.showLayerClass(GuildWarningWeeklyContributePopup) as GuildWarningWeeklyContributePopup


static func create() -> GuildWarningWeeklyContributePopup:
	return GuildWarningWeeklyContributePopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildWarningWeeklyContributePopup)
	GuildLobbyUtils.applyTextures(self, "GuildWarningWeeklyContributePopup")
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
	GameUtils.initPressableWidget(ui("_layoutBtnContribute"), _onBtnContributeClicked)
	(ui("_btnInfo") as BaseButton).pressed.connect(_onBtnInfoClicked)


func _onBtnContributeClicked() -> void:
	GuildLobbyUtils.callStatic("GuildContributePopup", "showPopup")
	hide_popup()


func _onBtnInfoClicked() -> void:
	GuildWeeklyMemberContributePopup.showPopup()


func syncData() -> void:
	var guildManager := GuildManager.getInstance()
	guildManager.setHasWarningWeeklyLastDay(true)
	var contributeConfigData := guildManager.getContributeConfigData()
	if contributeConfigData == null:
		return
	var guildWeeklyContrib = contributeConfigData.getGuildWeeklyContrib()
	if guildWeeklyContrib == null:
		return
	var remainWarningCnt: int = guildWeeklyContrib.getRemainWarningCnt()
	if remainWarningCnt <= 1:
		GuildLobbyUtils.setText(ui("_txtNote2"), GuildWeeklyContributeBehavior.colorNote(
			Localization.text("txt_guild_weekly_last_warning_note")))
	else:
		GuildLobbyUtils.setText(ui("_txtNote2"), GuildWeeklyContributeBehavior.colorNote(
			Localization.text("txt_guild_weekly_warning_note")).replace("{}", str(remainWarningCnt - 1)))
	_setWeeklyContributeData(guildWeeklyContrib.getCurExp(), guildWeeklyContrib.getMaxExp(), false)
	setExpireTime(guildWeeklyContrib.getResetTimeMs() / 1000.0)
	guildManager.cacheLastWeeklyWarningCount()
	(ui("_imgContributeRedDot") as Control).visible = guildManager.canFreeContribute()


func _setWeeklyContributeData(currentExp: float, nextExp: float, hasAnim: bool = false) -> void:
	_behavior._setWeeklyContributeData(currentExp, nextExp, hasAnim)


func setExpireTime(seconds: float) -> void:
	_behavior.setExpireTime(seconds)

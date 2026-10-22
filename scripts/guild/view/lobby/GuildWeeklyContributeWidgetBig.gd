## GuildWeeklyContributeWidgetBig — ported from src/game/guild/view/guild-lobby/GuildWeeklyContributeWidget.js
## (GuildWeeklyContributeWidgetBig, layout Ccs.GuildWeeklyContributeWidgetBig) The weekly exp goal on the contribute
## popup: progress, time to the weekly reset, the warning note (warnings left before the guild is disbanded); a tap
## (or the info button) opens the members' weekly points.
## GuildContributePopup's layout instances it (_nodeWeeklyContribute): adoptFrom(placeholder) takes it over.
class_name GuildWeeklyContributeWidgetBig
extends BaseNode

var _behavior: GuildWeeklyContributeBehavior = null


static func create() -> GuildWeeklyContributeWidgetBig:
	var w := GuildWeeklyContributeWidgetBig.new()
	w.syncAllChild(Ccs.GuildWeeklyContributeWidgetBig)
	w._init_()
	return w


static func adoptFrom(placeholder: Control) -> GuildWeeklyContributeWidgetBig:
	var w := GuildWeeklyContributeWidgetBig.new()
	EventUiUtils.adopt(w, placeholder)
	w._init_()
	return w


func _init_() -> void:
	GuildLobbyUtils.applyTextures(self, "GuildWeeklyContributeWidgetBig")
	_behavior = GuildWeeklyContributeBehavior.new(self)
	_localize()
	if is_inside_tree():
		_onEnter.call_deferred()
	(ui("_btnInfo") as BaseButton).pressed.connect(_onBtnInfoClicked)
	GameUtils.initPressableWidget(ui("_root"), _onBtnInfoClicked)


func _localize() -> void:
	GuildLobbyUtils.setText(ui("_txtTitle"), Localization.text("txt_guild_weekly_target_short") + ":")


func _onBtnInfoClicked() -> void:
	GuildWeeklyMemberContributePopup.showPopup()


func _enter_tree() -> void:
	if _behavior != null:
		_onEnter()


func _onEnter() -> void:
	EventBus.addListenerToNode(self, CustomEvent.GUILD_CONTRIBUTE_SUCCESS, _onContributeChanged)
	EventBus.addListenerToNode(self, CustomEvent.GUILD_CONTRIBUTE_CONFIG_INFO, _onContributeConfigInfoChanged)
	syncData()


func syncData(hasAnim: bool = false) -> void:
	var contributeData := GuildManager.getInstance().getContributeConfigData()
	if contributeData == null:
		return
	var weeklyContributeData = contributeData.getGuildWeeklyContrib()
	if weeklyContributeData == null:
		return
	_setWeeklyContributeData(weeklyContributeData.getCurExp(), weeklyContributeData.getMaxExp(), hasAnim)
	setExpireTime(weeklyContributeData.getResetTimeMs() / 1000.0)
	var remainWarningCnt: int = weeklyContributeData.getRemainWarningCnt()
	var key := "txt_guild_weekly_last_warning_note" if remainWarningCnt <= 1 else "txt_guild_weekly_warning_note"
	var note := GuildWeeklyContributeBehavior.colorNote(Localization.text(key)
		.replace("\n<font color={color1}>", "<font color={color1}> "))
	if remainWarningCnt > 1:
		note = note.replace("{}", str(remainWarningCnt - 1))
	GuildLobbyUtils.setText(ui("_txtInfo"), "<font outline=#0A356A,2>" + note + "</font>")


func _setWeeklyContributeData(currentExp: float, nextExp: float, hasAnim: bool = false) -> void:
	_behavior._setWeeklyContributeData(currentExp, nextExp, hasAnim)


func setExpireTime(seconds: float) -> void:
	_behavior.setExpireTime(seconds)


func _onContributeChanged(_data = null) -> void:
	syncData(true)


func _onContributeConfigInfoChanged(_data = null) -> void:
	syncData()

## GuildWeeklyContributeWidget — ported from src/game/guild/view/guild-lobby/GuildWeeklyContributeWidget.js
## (layout Ccs.GuildWeeklyContributeWidget) The guild's weekly exp goal under the main building of the guild lobby:
## progress, time to the weekly reset, info button (goal reached: "success" note, else the warning popup), and once
## the goal is reached a "don't show again this week" check box (saved when the widget leaves).
## The lobby layout instances the widget's layout (_nodeWeeklyContribute): adoptFrom(placeholder) takes it over.
class_name GuildWeeklyContributeWidget
extends BaseNode

var _isDontShowAgainChecked := false
var _behavior: GuildWeeklyContributeBehavior = null


static func create() -> GuildWeeklyContributeWidget:
	var w := GuildWeeklyContributeWidget.new()
	w.syncAllChild(Ccs.GuildWeeklyContributeWidget)
	w._init_()
	return w


## the _ccs parent builds `new GuildWeeklyContributeWidget()` where the converted layout has an instance
static func adoptFrom(placeholder: Control) -> GuildWeeklyContributeWidget:
	var w := GuildWeeklyContributeWidget.new()
	EventUiUtils.adopt(w, placeholder)
	w._init_()
	return w


func _init_() -> void:
	GuildLobbyUtils.applyTextures(self, "GuildWeeklyContributeWidget")
	_behavior = GuildWeeklyContributeBehavior.new(self)
	_localize()
	if is_inside_tree():
		_onEnter.call_deferred()
	(ui("_btnInfo") as BaseButton).pressed.connect(_onBtnInfoClicked)
	GameUtils.initPressableWidget(ui("_imgDontShowAgain"), _onToggleDontShowAgain)


func _localize() -> void:
	GuildLobbyUtils.setText(ui("_txtTitle"), Localization.text("txt_guild_weekly_target") + ":")


func _enter_tree() -> void:
	if _behavior != null:
		_onEnter()


func _onEnter() -> void:
	EventBus.addListenerToNode(self, CustomEvent.GUILD_CONTRIBUTE_SUCCESS, _onContributeChanged)
	EventBus.addListenerToNode(self, CustomEvent.GUILD_CONTRIBUTE_CONFIG_INFO, _onContributeConfigInfoChanged)
	syncData()


func _exit_tree() -> void:
	if _isDontShowAgainChecked:
		GuildManager.getInstance().updateDontShowContributeWidget()


## the widget's touch area (the lobby makes it pressable: the members' weekly points)
func getTouchArea() -> Control:
	return ui("_root")


func _onBtnInfoClicked() -> void:
	var contributeData := GuildManager.getInstance().getContributeConfigData()
	if contributeData == null:
		return
	var weeklyContributeData = contributeData.getGuildWeeklyContrib()
	if weeklyContributeData == null:
		return
	if weeklyContributeData.hasReachMaxExp():
		PopupManager.showPopupInform("txt_guild_weekly_success", "emo_2.png", true, "popup_guild_weekly_success")
	else:
		GuildWarningWeeklyContributePopup.showPopup()


func syncData(hasAnim: bool = false) -> void:
	var contributeData := GuildManager.getInstance().getContributeConfigData()
	if contributeData == null:
		return
	var weeklyContributeData = contributeData.getGuildWeeklyContrib()
	if weeklyContributeData == null:
		return
	_setWeeklyContributeData(weeklyContributeData.getCurExp(), weeklyContributeData.getMaxExp(), hasAnim)
	setExpireTime(weeklyContributeData.getResetTimeMs() / 1000.0)
	var dontShow := ui("_imgDontShowAgain") as Control
	if not weeklyContributeData.hasReachMaxExp():
		dontShow.visible = false
	else:
		dontShow.visible = true
		(ui("_imgDontShowAgainCheck") as Control).visible = _isDontShowAgainChecked


func _setWeeklyContributeData(currentExp: float, nextExp: float, hasAnim: bool = false) -> void:
	_behavior._setWeeklyContributeData(currentExp, nextExp, hasAnim)


func setExpireTime(seconds: float) -> void:
	_behavior.setExpireTime(seconds)


func _onContributeChanged(_data = null) -> void:
	syncData(true)


func _onContributeConfigInfoChanged(_data = null) -> void:
	syncData()


func _onToggleDontShowAgain() -> void:
	_isDontShowAgainChecked = not _isDontShowAgainChecked
	(ui("_imgDontShowAgainCheck") as Control).visible = _isDontShowAgainChecked


func isDontShowAgainChecked() -> bool:
	return _isDontShowAgainChecked

## GuildQuestContributePopup — ported from src/game/guild/view/guild-quest/GuildQuestPopup.js (GuildQuestContributePopup,
## layout Ccs.GuildQuestContributePopup): the guild lobby's quest screen: GuildQuestPopup's quest list + my guild's
## level / exp bar (animated on GUILD_MINE_INFO_UPDATE), my contribute points, the "contribute" button (red dot while a
## free contribution is left) opening GuildContributePopup. The popup grows with the window height.
class_name GuildQuestContributePopup
extends GuildQuestPopup

var _contributeData: GuildContributeConfigData = null
var _level := -1
var _currentExp := 0.0
var _nextExp := 0.0


static func create() -> GuildQuestPopup:
	return GuildQuestContributePopup.new()


static func showLayer(parent: Node = null) -> GuildQuestPopup:
	var questData := GuildManager.getInstance().getQuestData()
	var popup := PopupManager.showLayerClass(GuildQuestContributePopup, "", false, parent) as GuildQuestPopup
	GuildQuestPopup.sendClientLog("GuildQuestContributePopup")
	if popup:
		popup.setData(questData)
	return popup


func _layoutName() -> String:
	return "GuildQuestContributePopup"


func _layoutPath() -> String:
	return Ccs.GuildQuestContributePopup


func _initUI() -> void:
	super()
	_localize()
	GameUtils.initPressableWidget(ui("_layoutBtnContribute"), _onBtnContributeClicked)
	refreshContributeRedDot()


func _ready() -> void:
	super()
	# the popup and the list grow with the window (cc.winSize.height - 1136)
	var dy := GameUtils.getWinSize(self).y - BaseNode.DESIGN_SIZE.y
	if dy != 0:
		UIUtils.setCocosHeight(ui("_imgPopup"), (ui("_imgPopup") as Control).size.y + dy)
		(ui("_listViewQuest") as Control).offset_bottom += dy
	syncData()


func _localize() -> void:
	(ui("_txtTitle") as Label).text = Localization.text("txt_guild_lobby_contribute_button").to_upper()


func _onBtnContributeClicked() -> void:
	GuildContributePopup.showPopup()


func _onContributeChanged(_eventData = null) -> void:
	refreshContributeRedDot()


func refreshContributeRedDot() -> void:
	ui("_imgContributeRedDot").visible = GuildManager.getInstance().canFreeContribute()


func _initEvents() -> void:
	super()
	EventBus.addListenerToNode(self, CustomEvent.GUILD_MINE_INFO_UPDATE, _onMyGuildInfoUpdated)
	EventBus.addListenerToNode(self, CustomEvent.GUILD_CONTRIBUTE_SUCCESS, _onContributeChanged)


func _onMyGuildInfoUpdated(guildInfo) -> void:
	if guildInfo is GuildData:
		setCommonInfo(guildInfo, true)


func syncData() -> void:
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return
	_contributeData = GuildManager.getInstance().getContributeConfigData()
	setCommonInfo(myGuild)


func setCommonInfo(guildData: GuildData, hasAnim: bool = false) -> void:
	var currentLevel := guildData.getLevel()
	var expInfo := guildData.getGuildExpInfo()
	var newCurrentExp := float(expInfo.get("currentExp", 0))
	var newNextExp := float(expInfo.get("nextExp", 0))
	_setMyPoint(GuildManager.getInstance().getMyPoint())
	if not hasAnim:
		_setLevel(currentLevel)
		_setExpTxt(newCurrentExp, newNextExp)
		return
	var txt: Node = ui("_txtProgress")
	var onUpdate := func(e: float): _setExpTxt(e, _nextExp)
	var onFinish := func(): _setExpTxt(newCurrentExp, newNextExp)
	if currentLevel == _level:
		LevelBarMG.updateValueInTime(txt, onUpdate, _currentExp, newCurrentExp, onFinish)
	else:
		var onFinishAnimTo100 := func():
			_setLevel(currentLevel)
			LevelBarMG.updateValueInTime(txt, onUpdate, _nextExp, newCurrentExp, onFinish)
			_nextExp = newNextExp
		LevelBarMG.updateValueInTime(txt, onUpdate, _currentExp, _nextExp, onFinishAnimTo100)


func _setMyPoint(myPoint: float) -> void:
	(ui("_txtPoint") as Label).text = GuildUtils.formatNumber(myPoint)


func _setLevel(level: int) -> void:
	_level = level
	(ui("_txtLevel") as Label).text = "Lv." + str(level)


func _setProgress(expInfo: Dictionary) -> void:
	_setExpTxt(float(expInfo.get("currentExp", 0)), float(expInfo.get("nextExp", 0)))


func _setExpTxt(currentExp: float, nextExp: float) -> void:
	var currentExpStr := GuildUtils.formatNumber(currentExp)
	var progressStr := ""
	var percent := 0.0
	if nextExp > 0:
		progressStr = currentExpStr + "/" + GuildUtils.formatNumber(nextExp)
		percent = currentExp / nextExp
	else:
		progressStr = currentExpStr + " (MAX)"
		percent = 1.0
	(ui("_txtProgress") as Label).text = progressStr
	percent = clampf(percent, 0.06, 1)
	GuildQuestUi.setBarWidth(ui("_imgProgress"), (ui("_layoutProgress") as Control).size.x * percent)
	_currentExp = currentExp
	_nextExp = nextExp


func getTxtLevel() -> Control:
	return ui("_txtLevel")


func getTxtPoint() -> Control:
	return ui("_txtPoint")


func getLayoutProgress() -> Control:
	return ui("_layoutXPProgress")

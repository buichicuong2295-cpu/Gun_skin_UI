## GuildLobby — ported from src/game/guild/view/guild-lobby/GuildLobby.js (layout Ccs.GuildLobby; + GuildLobbyButtonType
## as BUTTON_TYPE) The guild's main screen ("Làng chài"), opened by GuildManager.showPopupFeature: 5 buildings — main
## (guild detail), league, requests (news / chat), shop, contribute (quests) — with red dots, the weekly goal widget,
## the contribute button, mail (applications) and invite buttons for the leader / deputies, back. Registered as
## GuildManager's main popup while open: the core calls setInfo / setMemberInfo / setGuildMail / refreshReddot /
## checkSuggestKick / startDoingQuest / showGuildQuestPopup / onBuyItemSuccess / showGuildLevelUp / hideShop /
## gotoButtonType / checkWarningWeekly / hide_popup on it.
## JS show() fades in, hide() removes it (hide_popup here); the back key and the back button hide it.
class_name GuildLobby
extends PopupBehavior

const C := preload("res://scripts/guild/guild_constants.gd")
## GuildLobbyButtonType
const BUTTON_TYPE := {MAIN = "MAIN", LEAGUE = "LEAGUE", REQUEST = "REQUEST", SHOP = "SHOP", CONTRIBUTE = "CONTRIBUTE"}

var _info: GuildData = null
## type -> GuildLobbyButton
var _mapBtns: Dictionary = {}
var _guildQuestPopup = null
var _guildQuestProgressPopup = null
var _shopPopup = null
var _weeklyWidget: GuildWeeklyContributeWidget = null


static func create() -> GuildLobby:
	return GuildLobby.new()


static func showLayer(info: GuildData) -> GuildLobby:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	if parent.has_node("GuildLobby"):
		return null
	var popup := GuildLobby.create()
	popup.name = "GuildLobby"
	popup.setInfo(info)
	parent.add_child(popup)
	popup.show_popup()
	# TODO(GĐ6): SystemModule.sendClientLogRequest("GuildMainPopup") / LogUtils.sendBIToolPopupView (not ported)
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildLobby)
	GuildLobbyUtils.applyTextures(self, "GuildLobby")
	_initCCS()
	_initEvents()
	_initBuildingButtons()


func _initCCS() -> void:
	(ui("_btnCheat") as Control).visible = not GC.isLive()
	# the lobby screen under it takes no touch (the Cocos layer's background swallows them)
	(ui("_imgBgr") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_weeklyWidget = GuildWeeklyContributeWidget.adoptFrom(ui("_nodeWeeklyContribute"))


func _initEvents() -> void:
	# EventUtils.onBackKeyPressed + _layoutBack: hide (no black layer, no outside tap)
	_layoutClose = ui("_layoutBack")
	_layoutClose.mouse_filter = Control.MOUSE_FILTER_STOP
	_layoutClose.gui_input.connect(_onTapRelease.bind(hide_popup))
	_initEventListeners()
	(ui("_btnCheat") as BaseButton).pressed.connect(_onBtnCheatClicked)
	(ui("_btnMail") as BaseButton).pressed.connect(_onBtnMailClicked)
	(ui("_btnInvite") as BaseButton).pressed.connect(_onBtnInviteClicked)
	GameUtils.initPressableWidget(ui("_btnMainContribute"), _onBtnMainContributeClicked)
	GameUtils.initPressableWidget(_weeklyWidget.getTouchArea(), _onBtnShieldInfoClicked)


func _onBtnCloseClicked() -> void:
	hide_popup()


func _initBuildingButtons() -> void:
	_mapBtns = {}
	var types := [BUTTON_TYPE.LEAGUE, BUTTON_TYPE.REQUEST, BUTTON_TYPE.SHOP, BUTTON_TYPE.CONTRIBUTE, BUTTON_TYPE.MAIN]
	var nodes := ["_nodeLeagueButton", "_nodeRequestButton", "_nodeShopButton", "_nodeContributeButton", "_nodeMainButton"]
	for i in types.size():
		var button := GuildLobbyButton.create(types[i])
		var node := ui(nodes[i]) as Control
		node.add_child(button)
		node.move_child(button, 0)  # the weekly widget / contribute button (local z 1) stay above the building
		button.setClickCallback(onBuildingButtonClicked)
		_mapBtns[button.getType()] = button


func getBtnByType(type: String) -> GuildLobbyButton:
	return _mapBtns.get(type)


func onBuildingButtonClicked(button: GuildLobbyButton) -> void:
	gotoButtonType(button.getType())


func gotoButtonType(type: String) -> void:
	match type:
		BUTTON_TYPE.MAIN:
			GuildDetailPopup.showPopup(self, _info, true)
		BUTTON_TYPE.LEAGUE:
			var tab: int = GuildLobbyUtils.classConst("GuildLeagueDetailPopup", "TAB_INDEX", "GUILD", 2)
			if GuildLobbyUtils.viewClass("GuildLeagueDetailPopup") == null:
				PopupManager.showPopupUnavailable()  # TODO(league group): GuildLeagueDetailPopup not ported yet
			else:
				GuildLobbyUtils.callStatic("GuildLeagueDetailPopup", "showPopup", [tab])
			if GuildManager.getInstance().checkAndRequestClaimRankUserReward():
				GuildManager.getInstance().requestClaimRankUserReward()
		BUTTON_TYPE.REQUEST:
			GuildLobbyUtils.callStatic("GuildNewsPopup", "showPopup", [self])
		BUTTON_TYPE.SHOP:
			var shopClass := GuildLobbyUtils.viewClass("GuildShopPopup")
			if shopClass == null:
				PopupManager.showPopupUnavailable()  # TODO(shop group): GuildShopPopup not ported yet
				return
			_shopPopup = PopupManager.showLayerClass(shopClass as GDScript)
			GuildManager.getInstance().setReddotShop(false)
			refreshReddot()
			# TODO(GĐ6): SystemModule.sendClientLogRequest("GuildShopPopup") (not ported)
		BUTTON_TYPE.CONTRIBUTE:
			GuildManager.getInstance().checkAndShowQuestPopup()


## GuildQuestContributePopup.showLayer(this)
func showGuildQuestPopup():
	_guildQuestPopup = GuildLobbyUtils.callStatic("GuildQuestContributePopup", "showLayer", [self])
	return _guildQuestPopup


func getGuildQuestPopup():
	return _guildQuestPopup


## JS show(): fade in
func show_popup() -> void:
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


## JS hide(): removeFromParent
func hide_popup() -> void:
	if is_queued_for_deletion():
		return
	_onHide()
	removeEventListeners()
	queue_free()


func _enter_tree() -> void:
	GuildManager.getInstance().setGuildMainPopup(self)
	_onEnter.call_deferred()


func _onEnter() -> void:
	if not is_inside_tree():
		return
	refreshReddot()
	var guildManager := GuildManager.getInstance()
	guildManager.setGuildMainPopup(self)
	guildManager.resetGuideToContribute()
	guildManager.checkGuildLevelUp()
	checkShowWeeklyContribute()
	checkShowBtnContribute()
	checkWarningWeekly()
	GuildNetworkHandler.getInstance().sendGetMyGuildLeagueInfo()
	GuildNetworkHandler.getInstance().sendGetLeagueRanking()
	EventBus.addListenerToNode(self, CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, _updateGuildRank)


func _exit_tree() -> void:
	var guildManager := GuildManager.getInstance()
	guildManager.cacheMyGuildInfo()
	if guildManager.getGuildMainPopup() == self:
		guildManager.setGuildMainPopup(null)
	GuildNetworkHandler.getInstance().sendGetMyGuildLeagueInfo()
	LobbyModule.getInstance().sendUpdateProfileUserInfo()


func checkShowWeeklyContribute() -> void:
	_weeklyWidget.visible = false
	var guildManager := GuildManager.getInstance()
	var contributeConfigData := guildManager.getContributeConfigData()
	if contributeConfigData == null:
		return
	var guildWeeklyContrib = contributeConfigData.getGuildWeeklyContrib()
	if guildWeeklyContrib == null:
		return
	if guildWeeklyContrib.hasReachMaxExp() and guildManager.isDontShowContributeWidget():
		return
	_weeklyWidget.visible = true


func checkShowBtnContribute() -> void:
	(ui("_btnMainContribute") as Control).visible = GuildManager.getInstance().canContribute()


## league top-3 rewards first (the warning comes after claiming them), then failed / last-day warnings
func checkWarningWeekly() -> void:
	var guildManager := GuildManager.getInstance()
	if guildManager.checkAndRequestClaimRankUserReward():
		return
	if guildManager.isWarningWeeklyFailed():
		GuildFailWeeklyContributePopup.showPopup()
	elif guildManager.isWarningWeeklyLastDay():
		GuildWarningWeeklyContributePopup.showPopup()


## sendOtherRequest: also ask members, application forms and the shop
func setInfo(info: GuildData, sendOtherRequest: bool = true) -> void:
	if info == null:
		return
	_info = info
	var guildId := info.getGuildID()
	setGuildMail(guildId, info.getGuildApplicationForms())
	if sendOtherRequest:
		var network := GuildNetworkHandler.getInstance()
		network.sendGuildMembersInfoRequest(guildId)
		network.sendGetGuildApplicationForms(guildId)
		network.senGuildShopInfoRequest()
	var meInGuild := _info.getMe()
	var meHasTheRight := meInGuild.canRemoveMember() if meInGuild else false
	(ui("_btnMail") as Control).visible = meHasTheRight
	(ui("_btnInvite") as Control).visible = meHasTheRight
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_MINE_INFO_UPDATE, info)


func startDoingQuest(quest: GuildQuestItemData) -> void:
	showQuestProgressPopup(quest)


func showQuestProgressPopup(quest: GuildQuestItemData) -> void:
	var cls := GuildLobbyUtils.viewClass("GuildQuestProgressPopup")
	if cls == null:
		return
	_guildQuestProgressPopup = PopupManager.showLayerClass(cls as GDScript, "", false, self)
	GuildLobbyUtils.callIf(_guildQuestProgressPopup, &"setData", [quest])


func showQuestPopup() -> void:
	_guildQuestPopup = GuildLobbyUtils.callStatic("GuildQuestPopup", "showLayer", [self])


func cancelQuest() -> void:
	if GuildLobbyUtils.isValid(_guildQuestProgressPopup):
		_guildQuestProgressPopup.hide_popup()
	showQuestPopup()


func getGuildID() -> int:
	return _info.getGuildID() if _info else -1


func getInfo() -> GuildData:
	return _info


func setCommonInfo(info: GuildData) -> void:
	if info == null:
		return


func setMemberInfo(_guildId: int, _members: Array) -> void:
	if _info == null:
		return


func setGuildMail(_guildId: int, mails: Array) -> void:
	updateMailbox(mails.size())


func updateMailbox(numMail: int) -> void:
	GuildLobbyUtils.setText(ui("_txtNumMail"), str(numMail))
	(ui("_imgRedDotMail") as Control).visible = numMail > 0


func refreshReddot() -> void:
	var guildManager := GuildManager.getInstance()
	var btnRequest := getBtnByType(BUTTON_TYPE.REQUEST)
	if btnRequest:
		var commonInfo := guildManager.getGuildCommonInfo()
		var redDotRequest := commonInfo != null and not commonInfo.isRequestedGift()
		btnRequest.enableReddot(redDotRequest or guildManager.checkAndRequestClaimGift())
	var btnContribute := getBtnByType(BUTTON_TYPE.CONTRIBUTE)
	if btnContribute:
		btnContribute.enableReddot(guildManager.canFreeContribute() or guildManager.hasQuestRedDot())
	if hasUi("_imgMainContributeReddot"):
		(ui("_imgMainContributeReddot") as Control).visible = guildManager.canFreeContribute()
	var btnLeague := getBtnByType(BUTTON_TYPE.LEAGUE)
	if btnLeague:
		btnLeague.enableReddot(guildManager.checkAndRequestClaimRankUserReward())
	var btnShop := getBtnByType(BUTTON_TYPE.SHOP)
	if btnShop:
		btnShop.enableReddot(guildManager.hasReddotShop())


func _updateGuildRank(evtData = null) -> void:
	if evtData == null:
		return
	var btnLeague := getBtnByType(BUTTON_TYPE.LEAGUE)
	if btnLeague:
		btnLeague.syncInfo()


func onBuyItemSuccess(myPoint: float, item) -> void:
	if not GuildLobbyUtils.isValid(_shopPopup):
		return
	GuildLobbyUtils.callIf(_shopPopup, &"onBuyItemSuccess", [myPoint, item])


func getImgLevel() -> Control:
	return ui("_nodeMainButton")


func showGuildLevelUp(_currentLevel: int) -> void:
	GuildLobbyUtils.callStatic("GuildLevelUpPopup", "showPopup")


func hideShop() -> void:
	if GuildLobbyUtils.isValid(_shopPopup):
		_shopPopup.hide_popup()


## the leader / deputies: offer to kick the members offline for 10 days or more
func checkSuggestKick() -> void:
	if _info == null:
		return
	var me := _info.getMe()
	if me == null or not me.canRemoveMember():
		return
	var inactiveDaysToKick := 10
	var inactiveMembers := _info.getInactiveMembers(inactiveDaysToKick)
	var inactiveCnt := inactiveMembers.size()
	if inactiveCnt <= 0:
		return
	var message := Localization.text("txt_guild_suggest_kick").replace("{x}", str(inactiveCnt))
	var guildId := _info.getGuildID()
	var onConfirmed := func():
		GuildManager.getInstance().kickMembers(guildId, inactiveMembers.map(func(member): return member.getUserID()))
	PopupManager.showPopupInform(message, "emo_2.png", false, "", onConfirmed)


func _onBtnMailClicked() -> void:
	if _info == null:
		return
	GuildMailPopup.showPopup(self, _info.getGuildID(), GuildMailPopup.TAB.MAIL)


func _onBtnInviteClicked() -> void:
	if _info == null:
		return
	GuildMailPopup.showPopup(self, _info.getGuildID(), GuildMailPopup.TAB.INVITE)


func _onBtnMainContributeClicked() -> void:
	GuildLobbyUtils.callStatic("GuildContributePopup", "showPopup")


func _onBtnCheatClicked() -> void:
	GuildManager.getInstance().showCheatMenu(self)


func _onBtnShieldInfoClicked() -> void:
	GuildWeeklyMemberContributePopup.showPopup()


func getWeeklyWidget() -> GuildWeeklyContributeWidget:
	return _weeklyWidget

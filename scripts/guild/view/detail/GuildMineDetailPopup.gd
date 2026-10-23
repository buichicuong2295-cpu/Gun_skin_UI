## GuildMineDetailPopup — ported from src/game/guild/view/guild-detail/GuildDetailPopup.js (GuildMineDetailPopup,
## layout Ccs.GuildMineDetailPopup) My guild's detail: + leave (confirmation), edit info (the leader), search other
## guilds, contribute (red dot = a free contribution), weekly points column; the leader picks the location in a
## dropdown. The members list grows with the screen height.
class_name GuildMineDetailPopup
extends GuildDetailPopup

var _nodeHintHand: Control = null


func _getCCSFile() -> String:
	return Ccs.GuildMineDetailPopup


func _init_() -> void:
	super()
	_layout()


## the members area takes the extra screen height (cc.winSize.height - 1136)
func _layout() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var winH := tree.root.get_visible_rect().size.y if tree and tree.root else DESIGN_SIZE.y
	var dy := winH - DESIGN_SIZE.y
	if absf(dy) < 1:
		return
	var layoutMembers := ui("_layoutMembers") as Control
	var bg := ui("__imgBg") as Control
	layoutMembers.size.y += dy
	if bg:
		bg.size.y = layoutMembers.size.y
	# _imgWeekContribute / _imgTotalXP stay 35 px under the top (Cocos y = height - 35)
	var tableView := ui("_tableView") as Control
	tableView.size.y += dy
	_resizeTableView()


func _localize() -> void:
	super()
	var txtLeave := ui("_txtLeave") as Label
	txtLeave.text = Localization.text("txt_leave")
	GuildLobbyUtils.setText(ui("_txtWeekContribute"), Localization.text("txt_guild_weekly_contribute"))
	TextUtils.fitTextWidth(txtLeave, (ui("_btnLeave") as Control).size.x * 0.9)


func _initEvents() -> void:
	super()
	(ui("_btnSearch") as BaseButton).pressed.connect(_onBtnSearchClicked)
	(ui("_btnEditInfo") as BaseButton).pressed.connect(_onBtnEditInfoClicked)
	(ui("_btnLeave") as BaseButton).pressed.connect(_onBtnLeaveClicked)
	GameUtils.initPressableWidget(ui("_layoutBtnContribute"), _onBtnContributeClicked)


func _enter_tree() -> void:
	super()
	EventBus.addListenerToNode(self, CustomEvent.GUILD_MINE_INFO_UPDATE, _onMyGuildInfoUpdated)


func _onContributeChanged(_event = null) -> void:
	setExpInfo(_info.getLevel(), _info.getGuildExpInfo())


func _onMyGuildInfoUpdated(eventData) -> void:
	if eventData is GuildData:
		setCommonInfo(eventData)


func _onBtnSearchClicked() -> void:
	hide_popup()
	if GuildLobbyUtils.viewClass("GuildSearchInfoPopup") == null:
		PopupManager.showPopupUnavailable()  # TODO(search group): GuildSearchInfoPopup not ported yet
		return
	GuildLobbyUtils.callStatic("GuildSearchInfoPopup", "showPopup")


func _onBtnEditInfoClicked() -> void:
	var edition: int = GuildLobbyUtils.classConst("GuildInfoPopup", "TYPE", "EDITION", 2)
	if GuildLobbyUtils.viewClass("GuildInfoPopup") == null:
		PopupManager.showPopupUnavailable()  # TODO(info group): GuildInfoPopup
		return
	GuildLobbyUtils.callStatic("GuildInfoPopup", "showPopup", [edition])


func _onBtnLeaveClicked() -> void:
	var popupName := "PopupAskToLeaveGuild"
	if has_node(popupName):
		return
	var popup := PopupConfirmWithEmo.new()
	popup.name = popupName
	add_child(popup)
	popup.runActionAppear()
	popup.setEmo("emo_6.png")
	popup.setMessage(Localization.text("txt_ask_to_leave_guild"))
	popup.setYesFunc(func(): GuildNetworkHandler.getInstance().sendGuildLeaveRequest())


func _onBtnContributeClicked() -> void:
	GuildLobbyUtils.callStatic("GuildContributePopup", "showPopup")
	if is_instance_valid(_nodeHintHand):
		_nodeHintHand.queue_free()
		_nodeHintHand = null


func setGuildInfo(info: GuildData) -> void:
	super(info)
	if info == null:
		return
	var myId := GuildUtils.myUserId()
	var isMyGuild := info.hasMember(myId)
	var meInGuild := info.getMemberByUserID(myId)
	var btnEditInfo := ui("_btnEditInfo") as BaseButton
	btnEditInfo.visible = isMyGuild and meInGuild != null and meInGuild.canEditInfo()
	(ui("_btnSearch") as Control).position.x = 192 if btnEditInfo.visible else 120
	btnEditInfo.disabled = not _info.canEditInfo()


func refreshContributeRedDot() -> void:
	(ui("_imgContributeRedDot") as Control).visible = GuildManager.getInstance().canFreeContribute()


func _onShowDone() -> void:
	super()
	if _isFromMainLayer and GuildManager.getInstance().isGuideToContribute():
		# the hint hand at the contribute button, 20 px lower, the whole hint turned 190
		var btn: Control = ui("_layoutBtnContribute")
		var p := GameUtils.toLocal(self, GameUtils.getWorldPosition(btn))
		_nodeHintHand = UIUtils.addHintHand(self, p, 135, Vector2(0, 20))
		_nodeHintHand.rotation_degrees = 190
		GuildManager.getInstance().resetGuideToContribute()


func setCommonInfo(info: GuildData) -> void:
	super(info)
	if info == null:
		return
	refreshContributeRedDot()
	if GuildLobbyUtils.isValid(_locationSelectWidget):
		GuildLobbyUtils.callIf(_locationSelectWidget, &"selectOptionId", [info.getLocationCode()])


## after setCommonInfo (_info is set): the leader gets the location dropdown
func _initLocation() -> void:
	var showDropdown := _info != null and _info.canEditInfo()
	if not showDropdown:
		super()
		return
	_locationSelectWidget = GuildLobbyUtils.callStatic("GuildLocationSelectWidget", "create")
	if not (_locationSelectWidget is Node):
		_locationSelectWidget = null  # TODO(location group): GuildLocationSelectWidget not ported yet
		return
	_locationSelectWidget.name = "_locationSelectWidget"
	(ui("_nodeLocationWidget") as Node).add_child(_locationSelectWidget)
	GuildLobbyUtils.callIf(_locationSelectWidget, &"setOptions", [GuildManager.getInstance().getLocationList()])
	updateLocationWidget(_info)
	var info := _info
	GuildLobbyUtils.callIf(_locationSelectWidget, &"setOnChangeCallback", [func(locationCode):
		GuildNetworkHandler.getInstance().sendGuildUpdateLocationRequest(info, str(locationCode))])
	GuildLobbyUtils.callIf(_locationSelectWidget, &"bottom")
	GuildLobbyUtils.callIf(_locationSelectWidget, &"setLayoutWidth", [180])

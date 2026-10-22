## GuildOtherDetailPopup — ported from src/game/guild/view/guild-detail/GuildDetailPopup.js (GuildOtherDetailPopup,
## layout Ccs.GuildOtherDetailPopup) Another guild's detail: join / cancel the request (when I have no guild), the
## members' total gold, and each member's gold instead of the weekly points.
class_name GuildOtherDetailPopup
extends GuildDetailPopup


func _getCCSFile() -> String:
	return Ccs.GuildOtherDetailPopup


func _localize() -> void:
	super()
	var txtJoin := ui("_txtJoin") as Label
	var txtCancel := ui("_txtCancel") as Label
	txtJoin.text = Localization.text("txt_join")
	txtCancel.text = Localization.text("txt_cancel")
	TextUtils.fitTextWidth(txtJoin, (ui("_btnJoin") as Control).size.x * 0.9)
	TextUtils.fitTextWidth(txtCancel, (ui("_btnCancel") as Control).size.x * 0.9)


func _initEvents() -> void:
	super()
	(ui("_btnJoin") as BaseButton).pressed.connect(_onBtnJoinClicked)
	(ui("_btnCancel") as BaseButton).pressed.connect(_onBtnCancelClicked)


func _onBtnJoinClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendGuildJoinRequest(_info.getGuildID(), C.JOIN_ACTION.JOIN)


func _onBtnCancelClicked() -> void:
	if _info == null:
		return
	GuildNetworkHandler.getInstance().sendGuildJoinRequest(_info.getGuildID(), C.JOIN_ACTION.CANCEL_JOIN)


func onJoinRequest() -> void:
	_scaleOut(ui("_btnJoin") as Control)
	_scaleIn(ui("_btnCancel") as Control, 0.2, 0.1)


func onCancelJoinRequest() -> void:
	_scaleOut(ui("_btnCancel") as Control)
	_scaleIn(ui("_btnJoin") as Control, 0.2, 0.1)


func setGuildInfo(info: GuildData) -> void:
	super(info)
	if info == null:
		return
	var meHasGuild := GuildManager.getInstance().hasGuild()
	var status := info.getStatus()
	(ui("_btnJoin") as Control).visible = status == C.STATUS.CAN_JOIN and not meHasGuild
	(ui("_btnCancel") as Control).visible = status == C.STATUS.SENT_JOIN and not meHasGuild


func setCommonInfo(info: GuildData) -> void:
	super(info)
	if info == null:
		return
	GuildLobbyUtils.setNumber(ui("_txtWeekContribute"), info.getGuildTotalGold())


func setMembers(members: Array) -> void:
	_showGoldMode = true
	super(members)
	if members == null or members.is_empty():
		return
	var totalGold := 0.0
	for member in members:
		totalGold += member.getUserGold()
	GuildLobbyUtils.setNumber(ui("_txtWeekContribute"), totalGold)

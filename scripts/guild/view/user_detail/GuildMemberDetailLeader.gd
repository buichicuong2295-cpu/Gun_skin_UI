## GuildMemberDetailLeader — ported from src/game/guild/view/user-detail/GuildMemberDetailLeader.js
## (layout Ccs.GuildMemberDetailLeader) The member card seen by the leader: + promote (a member, while deputies are not
## full) / demote (a deputy); off on my own card, hidden for another guild's member.
class_name GuildMemberDetailLeader
extends GuildMemberDetail

const TXT_RED := Color("#8C1C19")


static func create() -> GuildMemberDetail:
	return GuildMemberDetailLeader.new()


func _getCCSFile() -> String:
	return Ccs.GuildMemberDetailLeader


func _localize() -> void:
	super()
	var txtPromote := ui("_txtPromote") as Label
	var txtDemote := ui("_txtDemote") as Label
	txtPromote.text = Localization.text("txt_promote")
	txtDemote.text = Localization.text("txt_demote")
	TextUtils.fitTextWidth(txtPromote, (ui("_btnPromote") as Control).size.x * 0.9)
	TextUtils.fitTextWidth(txtDemote, (ui("_btnDemote") as Control).size.x * 0.9)


func _initEvents() -> void:
	super()
	(ui("_btnPromote") as BaseButton).pressed.connect(_onBtnPromoteClicked)
	(ui("_btnDemote") as BaseButton).pressed.connect(_onBtnDemoteClicked)


func _onBtnPromoteClicked() -> void:
	GuildNetworkHandler.getInstance().sendGuildPromoteRequest(_info.getUserID(), _info.getGuildID())


func _onBtnDemoteClicked() -> void:
	GuildNetworkHandler.getInstance().sendGuildDemoteRequest(_info.getUserID(), _info.getGuildID())


func _updateBtnState(userId: int, position: int) -> void:
	super(userId, position)
	var btnDemote := ui("_btnDemote") as BaseButton
	var btnPromote := ui("_btnPromote") as BaseButton
	var txtDemote := ui("_txtDemote") as Label
	var txtPromote := ui("_txtPromote") as Label
	if GuildUtils.isMe(_info.getUserID()):
		setBtnEnabled(false, btnDemote, txtDemote, TXT_RED, Color.WHITE)
		setBtnEnabled(false, btnPromote, txtPromote, TXT_RED, Color.WHITE)
		return
	var module := GuildManager.getInstance()
	var guildInfo := module.getGuildInfo(_info.getGuildID())
	var commonInfo := module.getGuildCommonInfo()
	var isMaxDeputyLeader := guildInfo != null and commonInfo != null and \
		guildInfo.getNumMemberAtPosition(C.MEMBER_POSITION.DEPUTY_LEADER) >= commonInfo.getMaxDeputyLeader()
	var promoteEnable := position == C.MEMBER_POSITION.MEMBER and not isMaxDeputyLeader
	var demoteEnable := position == C.MEMBER_POSITION.DEPUTY_LEADER
	setBtnEnabled(demoteEnable, btnDemote, txtDemote, TXT_RED, Color.WHITE)
	setBtnEnabled(promoteEnable, btnPromote, txtPromote, TXT_RED, Color.WHITE)


func _setGuildInteract(info: GuildMemberData) -> void:
	if info == null:
		return
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild and myGuild.getGuildID() != info.getGuildID():
		for n in ["_btnRemove", "_btnDemote", "_btnPromote"]:
			(ui(n) as Control).visible = false

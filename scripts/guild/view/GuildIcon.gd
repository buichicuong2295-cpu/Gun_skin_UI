## GuildIcon — ported from src/game/guild/view/GuildIcon.js (layout Ccs.GuildIcon): the lobby's guild button
## ("Làng Chài"): locked (shadow + lock, tap = "unlocks in N days" callout) until the feature is open, red dot from
## GuildManager.hasRedDot; a tap opens the guild (search / lobby). Not connected to the guild service: reconnect +
## "maintaining". Zero-size node: its origin is the button's centre. Registered as the manager's guild icon while
## in the tree. Port addition: re-synced on GUILD_MINE_INFO_UPDATE (the button is made at GUILD_CONNECTED, before
## the common info arrives).
class_name GuildIcon
extends BaseNode

var _tip: GuiCallOut = null
var _btn: BaseButton
var _imgLock: Control
var _imgReddot: Control
var _imgShadow: Control


static func create() -> GuildIcon:
	var icon := GuildIcon.new()
	icon._init_()
	return icon


func _init_() -> void:
	syncAllChild(Ccs.GuildIcon)
	_btn = ui("_btn")
	_imgLock = ui("_imgLock")
	_imgReddot = ui("_imgReddot")
	_imgShadow = ui("_imgShadow")
	_localize()


func _localize() -> void:
	(ui("_txtName") as Label).text = Localization.text("txt_guild")


func localize() -> void:
	_localize()


## the "unlocks after N days" callout, on the lobby (only while the feature is locked)
func _initTip() -> void:
	var parent := ScreenMgr.getCurrScreen()
	if parent == null or not is_instance_valid(parent):
		return
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	var numToUnlockFeature := commonInfo.getNumDayToUnlockFeature() if commonInfo else 0
	if numToUnlockFeature <= 0:
		return
	var s := Localization.text("txt_unlock_feature_after").replace("@num@", str(numToUnlockFeature))
	if _tip and is_instance_valid(_tip):
		_tip.setString(s)
		return
	_tip = GuiCallOut.create(s, GuiCallOut.TYPE_TOP_LEFT)
	_tip.setFrameOpacity(255)
	_tip.visible = false
	_tip.name = "_tip"
	parent.add_child(_tip)


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btn:
		_onBtnClicked()


func _onBtnClicked() -> void:
	if not GuildNetworkClient.getInstance().isConnected():
		GuildNetworkClient.connectServer()
		_maintain()
		return
	if not GuildManager.getInstance().isAvailable():
		_maintain()
		return
	if _imgShadow.visible:
		_initTip()
		if _tip and is_instance_valid(_tip):
			# the button's top area, in the lobby
			var g := _btn.get_global_transform_with_canvas() * (_btn.size * 0.5) - Vector2(0, _btn.size.y * 0.3)
			_tip.position = (_tip.get_parent() as CanvasItem).get_global_transform_with_canvas().affine_inverse() * g
			_tip.visible = false
			_tip.show_callout(3)
	else:
		GuildManager.getInstance().showPopupFeature()


## PopupManager.maintain: "the feature is in maintenance"
func _maintain() -> void:
	PopupManager.inform(Localization.text("txt_feature_is_in_maintaining"), "emo_16.png")


func setIsLock(isLock: bool) -> void:
	_imgLock.visible = isLock
	_imgShadow.visible = isLock


func updateReddot(b: bool) -> void:
	_imgReddot.visible = b


func _syncData() -> void:
	var module := GuildManager.getInstance()
	var guildInfo := module.getGuildCommonInfo()
	if guildInfo == null:
		setIsLock(false)
		updateReddot(false)
		return
	setIsLock(guildInfo.getNumDayToUnlockFeature() >= 1)
	updateReddot(module.hasRedDot())


func reSyncData() -> void:
	_syncData()


func isLock() -> bool:
	return _imgShadow.visible


func getButton() -> BaseButton:
	return _btn


## onEnter
func _ready() -> void:
	_syncData()
	GuildManager.getInstance().setGuildIcon(self)
	EventBus.addListenerToNode(self, CustomEvent.GUILD_MINE_INFO_UPDATE, func(_d): _syncData())


## onExit
func _exit_tree() -> void:
	if GuildManager.getInstance().getGuildIcon() == self:
		GuildManager.getInstance().setGuildIcon(null)
	if _tip and is_instance_valid(_tip):
		_tip.queue_free()

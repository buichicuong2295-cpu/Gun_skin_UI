## GuildCreatePopup — ported from src/game/guild/view/guild-info/GuildCreatePopup.js (layout Ccs.GuildCreatePopup):
## GuildInfoPopup to create a guild: the create button shows the fee (common info's creation fee / unit); create
## checks the name, then the fee, then sends GUILD_CREATE.
class_name GuildCreatePopup
extends GuildInfoPopup

var _txtCreationFee: TextWithIcon = null
var _btnCreate: BaseButton


func _getCCSFile() -> String:
	return Ccs.GuildCreatePopup


func show_popup() -> void:
	super()
	EventBus.dispatchCustomEvent(CustomEvent.HIDE_RANKING_COMMON_POPUP)


func _localize() -> void:
	super()
	var txtCreate: Label = ui("_txtCreate")
	txtCreate.text = Localization.text("txt_create")
	_txtTitle.text = Localization.text("txt_create_guild")
	TextUtils.fitTextWidth(_txtTitle, _imgPopup.size.x * 0.9)
	TextUtils.fitTextWidth(txtCreate, _btnCreate.size.x * 0.9)


func _initCCS() -> void:
	super()
	_btnCreate = ui("_btnCreate")


func _initEvents() -> void:
	super()
	_btnCreate.pressed.connect(_onBtnCreateClicked)


func _initComponents() -> void:
	super()
	_initTxtCreationFee()


## the fee with its unit icon (28, outline #8C1C19) at (55 %, 45 %) of the button
func _initTxtCreationFee() -> void:
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	var creationFee := commonInfo.getCreationFee() if commonInfo else 0.0
	var creationUnit: int = commonInfo.getCreationUnit() if commonInfo else ItemConstants.ITEM_ID.GEM
	var feeStr := MeowUtils.formatNumber(creationFee, 7, true)
	_txtCreationFee = TextWithIcon.create(feeStr, Utility.getDefaultFont(), 28, ItemUtils.getItemImageSmall(creationUnit))
	_txtCreationFee.name = "_txtCreationFee"
	_txtCreationFee.setIconScale(0.7)
	_txtCreationFee.enableOutline(Color("#8C1C19"), 2)
	_btnCreate.add_child(_txtCreationFee)
	_txtCreationFee.position = Vector2(_btnCreate.size.x * 0.55, _btnCreate.size.y * 0.55)


func _onBtnCreateClicked() -> void:
	var info := getCreationInfo()
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	if isGuildNameError():
		shakePopup()
		return
	if not _checkCreationInfo():
		return
	if not _checkResourceForProcessing(commonInfo.getCreationFee() if commonInfo else 0.0):
		return
	GuildNetworkHandler.getInstance().sendCreationGuildRequest(info)


func _checkCreationInfo() -> bool:
	if _guildNameEditBox.getString() == "":
		onGuildNameError(Localization.text("txt_name_guild_cannot_empty"))
		return false
	return true

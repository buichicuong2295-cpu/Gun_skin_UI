## GuildContributeIcon — ported from src/game/guild/view/guild-contribute/GuildContributePopup.js (GuildContributeIcon,
## layout Ccs.GuildContributeIcon): the contribute button: contributions left today ("x times"), a red dot while a
## free one is left; tap = GuildContributePopup. UIUtils.setContainer: the node is 100 x 100, pivot at the centre.
class_name GuildContributeIcon
extends BaseNode


static func create() -> GuildContributeIcon:
	return GuildContributeIcon.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildContributeIcon)
	GuildQuestUi.applyTextures(self, "GuildContributeIcon")
	GuildQuestUi.setContainer(self, ui("_layoutRoot"))
	initUI()
	GameUtils.initPressableWidget(ui("_layoutRoot"), _onPress)


## onEnter
func _enter_tree() -> void:
	refreshAmountAndRedDot()
	EventBus.addListenerToNode(self, CustomEvent.GUILD_CONTRIBUTE_SUCCESS, func(_d): refreshAmountAndRedDot())


func initUI() -> void:
	setRedDotVisible(false)


func _onPress() -> void:
	GuildContributePopup.showPopup()


func refreshAmountAndRedDot() -> void:
	var configData := GuildManager.getInstance().getContributeConfigData()
	setRedDotVisible(false)
	if configData == null:
		return
	var remainCount := configData.getLimitPerDay() - configData.getDailyCount()
	ui("_layoutAmount").visible = remainCount > 0
	(ui("_txtAmount") as Label).text = str(remainCount) + " " + Localization.text("TXT_EVT03_PER_SPIN")
	setRedDotVisible(remainCount > 0 and configData.hasFreeCount())  # a free one left: red dot


func setRedDotVisible(v: bool) -> void:
	ui("_imgRedDot").visible = v

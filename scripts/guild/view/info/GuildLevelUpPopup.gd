## GuildLevelUpPopup — ported from src/game/guild/view/guild-info/GuildLevelUpPopup.js (layout Ccs.GuildLevelUpPopup,
## timeline "Appear"): "your guild reached level N" with the benefits (max members, shop items unlocked at that
## level); the timeline plays once the popup is shown; "touch to close" blinks. GuildLevelUpPopup.showPopup().
class_name GuildLevelUpPopup
extends PopupBehavior

const POPUP_NAME := "GuildLevelUpPopup"
const BENEFIT_ROW_HEIGHT := 85.0

var _txtLevel: Label = null


static func create() -> GuildLevelUpPopup:
	return GuildLevelUpPopup.new()


## PopupManager.showLayerClass(GuildLevelUpPopup, "GuildLevelUpPopup"); null without my guild
static func showPopup() -> GuildLevelUpPopup:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := GuildLevelUpPopup.create()
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.syncData()
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildLevelUpPopup)
	GuildInfoUi.applyTextures(self, "GuildLevelUpPopup")
	_initPopup()
	_initTxtLevel()


## _txtLevel is a TextBMFont (BitMapFont2) in the layout: a Label with that font filling its holder
func _initTxtLevel() -> void:
	var holder: Control = ui("_txtLevel")
	_txtLevel = Label.new()
	_txtLevel.name = "label"
	var ls := LabelSettings.new()
	ls.font = load(Res.font_bit_map_font2)
	ls.font_size = 64
	_txtLevel.label_settings = ls
	_txtLevel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_txtLevel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_txtLevel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_txtLevel)
	_txtLevel.size = Vector2(160, holder.size.y)
	_txtLevel.position = Vector2((holder.size.x - _txtLevel.size.x) * 0.5, 0)
	_txtLevel.pivot_offset = _txtLevel.size * 0.5


## onEnterTransitionDidFinish: AnimationUtils.fadeIdle(_txtTouchToClose)
func _ready() -> void:
	super()
	ActionUtils.fadeIdle(ui("_txtTouchToClose"))


func syncData() -> bool:
	var guildInfo := GuildManager.getInstance().getMyGuildInfo()
	if guildInfo == null:
		return false
	setLevel(guildInfo.getLevel())
	updateBenefits(guildInfo)
	return true


## the max members row, then a row for the shop items unlocked at this level
func updateBenefits(guildInfo: GuildData) -> void:
	var benefitWidgets := []
	var memberCountInfo := guildInfo.getGuildNumMember()
	if not memberCountInfo.is_empty():
		var widget := GuildLevelUpBenefitWidget.create()
		widget.setMemberChange(int(memberCountInfo.get("max", 0)))
		benefitWidgets.append(widget)
	var unlockedItemIds := GuildManager.getInstance().getUnlockedItemsAtLevel(guildInfo.getLevel())
	if not unlockedItemIds.is_empty():
		var widget := GuildLevelUpBenefitWidget.create()
		widget.setUnlockedItemIds(unlockedItemIds)
		benefitWidgets.append(widget)
	var benefitCount := benefitWidgets.size()
	(ui("_layoutBenefit") as Control).visible = benefitCount > 0
	if benefitCount > 0:
		var bg: Control = ui("_imgBenefitBg")
		var h := BENEFIT_ROW_HEIGHT * benefitCount
		bg.anchor_top = 0.5
		bg.anchor_bottom = 0.5
		bg.offset_top = -h * 0.5
		bg.offset_bottom = h * 0.5
		var node: Control = ui("_nodeBenefit")
		for w in benefitWidgets:
			node.add_child(w)
		EventUiUtils.layoutGrid(benefitWidgets, Vector2.ZERO, 0, BENEFIT_ROW_HEIGHT, 1)


func setLevel(level: int) -> void:
	_txtLevel.text = str(level)
	var maxWidth := 105.0
	var w := _txtLevel.get_minimum_size().x
	var s := minf(1.0, maxWidth / w) if w > 0 else 1.0
	_txtLevel.scale = Vector2(s, s)


## show(): the timeline back to its start
func show_popup() -> void:
	resetCCSAnimAppear()
	super()


func _onShowDone() -> void:
	super()
	playAction("Appear")


func resetCCSAnimAppear() -> void:
	if _action and _action.has_animation("Appear") and _action.is_inside_tree():
		_action.play("Appear")
		_action.seek(0, true)
		_action.pause()

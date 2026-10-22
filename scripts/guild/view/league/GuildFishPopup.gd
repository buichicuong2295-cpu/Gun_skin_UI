## GuildFishPopup — ported from src/game/guild/view/guild-league/GuildFishPopup.js
## The league fishes by map (GuildFishMapMilestone rows) with the "hunt these fishes" notes.
class_name GuildFishPopup
extends PopupBehavior

const POPUP_NAME := "GuildFishPopup"

var _milestones: Array = []


static func showPopup(parent: Node = null) -> GuildFishPopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := parent.get_node_or_null(POPUP_NAME) as GuildFishPopup
	if popup == null:
		popup = GuildFishPopup.new()
		popup.name = POPUP_NAME
		parent.add_child(popup)
		popup.show_popup()
	return popup


func _init() -> void:
	super()
	_initCCS()
	_initPopup()
	_initData()
	_initEvents()
	_localize()


func _localize() -> void:
	(ui("_txtNote1") as Label).text = Localization.text("txt_guild_league_tut_4")
	(ui("_txtNote2") as Label).text = Localization.text("txt_guild_league_tut_1")
	(ui("_txtTitle") as Label).text = Localization.text("quest_title").to_upper()


func _initData() -> void:
	_milestones = []


func _initCCS() -> void:
	syncAllChild(Ccs.GuildFishPopup)


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


## _btnClose is wired by _initPopup
func _initEvents() -> void:
	pass


func getMilestones() -> Array:
	return _milestones


func _syncData() -> void:
	_milestones = GuildFishMapMilestone.syncScrollView(ui("_scrollView"))


## onEnter
func _ready() -> void:
	super()
	_syncData()

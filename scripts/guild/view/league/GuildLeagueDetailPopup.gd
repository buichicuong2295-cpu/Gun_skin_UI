## GuildLeagueDetailPopup — ported from src/game/guild/view/guild-league/GuildLeagueDetailPopup.js
## The full-screen league detail: 3 tabs at the bottom (members / guilds / fishes); the active one is the content
## tab's own tab widget, put where the (hidden) bottom tab is. Help button = the league guide. Fades in, closes at once.
class_name GuildLeagueDetailPopup
extends BaseNode

const POPUP_NAME := "GuildLeagueDetailPopup"
const TAB_INDEX := {"USER": 1, "GUILD": 2, "FISH": 3}
## JS TAB: {index, name, className}; className -> the tab script (create())
const TAB := [
	{"index": 1, "name": "txt_guild_member_title", "className": "res://scripts/guild/view/league/GuildLeagueDetailUserTab.gd"},
	{"index": 2, "name": "txt_guild", "className": "res://scripts/guild/view/league/GuildLeagueDetailGuildTab.gd"},
	{"index": 3, "name": "txt_guild_league_fish", "className": "res://scripts/guild/view/league/GuildLeagueDetailFishTab.gd"},
]

var _activeTabIndex := -1
var _tabLayouts: Dictionary = {}  # index -> tab layout
var _tabActive := 1


static func create(activeTabIndex = null) -> GuildLeagueDetailPopup:
	var p := GuildLeagueDetailPopup.new()
	p._tabActive = int(activeTabIndex) if activeTabIndex != null else TAB_INDEX.USER
	return p


static func showPopup(activeTabIndex = null) -> GuildLeagueDetailPopup:
	var tree := Engine.get_main_loop() as SceneTree
	var parent: Node = tree.current_scene if tree else null
	if parent == null:
		return null
	if parent.get_node_or_null(POPUP_NAME):
		return null
	var popup := create(activeTabIndex)
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildLeagueDetailPopup)
	_initPopup()


func _initPopup() -> void:
	(ui("_imgBgr") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # setTouchEnabled(true): swallows
	(ui("_btnBack") as BaseButton).pressed.connect(hide_popup)
	(ui("_btnInfo") as BaseButton).pressed.connect(_onBtnHelpClicked)
	_tabLayouts = {}


## ctor: syncTabs + setActiveTabIndex (the bottom tabs' positions need the laid out popup)
func _ready() -> void:
	syncTabs()
	setActiveTabIndex(_tabActive)


func show_popup() -> void:
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func hide_popup() -> void:
	queue_free()


func createTab(tab: Dictionary) -> GuildLeagueDetailTab:
	var tabWidget := GuildLeagueDetailTab.create()
	tabWidget.setActive(false)
	tabWidget.setIndex(tab["index"])
	tabWidget.setName(Localization.text(tab["name"]).to_upper())
	tabWidget.setCallback(func(): setActiveTabIndex(tab["index"]))
	return tabWidget


func syncTabs() -> void:
	var layoutTab: Control = ui("_layoutTab")
	var tabs := []
	for t in TAB:
		var tabWidget := createTab(t)
		layoutTab.add_child(tabWidget)
		tabs.append(tabWidget)
	EventUiUtils.layoutHorizontal(tabs, Vector2(layoutTab.size.x * 0.5, layoutTab.size.y * 1), 196)


func getTabWidgets() -> Array:
	return (ui("_layoutTab") as Node).get_children().filter(func(c): return c is GuildLeagueDetailTab)


func getActiveTabIndex() -> int:
	return _activeTabIndex


func getTabLayout(index: int):
	return _tabLayouts.get(index)


func setActiveTabIndex(index: int) -> void:
	_activeTabIndex = index
	for tabWidget in getTabWidgets():
		tabWidget.visible = tabWidget.getIndex() != index
	for layout in (ui("_layoutContent") as Node).get_children():
		if layout is CanvasItem:
			layout.visible = false
	var tabLayout = _tabLayouts.get(index)
	if tabLayout:
		tabLayout.visible = true
	else:
		for tab in TAB:
			if tab["index"] == index:
				createTabLayout(tab)


func createTabLayout(tab: Dictionary) -> Control:
	var layoutContent: Control = ui("_layoutContent")
	var tabLayout: Control = (load(tab["className"]) as Script).call("create")
	layoutContent.add_child(tabLayout)
	tabLayout.position = Vector2(layoutContent.size.x * 0.5, layoutContent.size.y)
	var tabWidget: GuildLeagueDetailTab = tabLayout.getTabWidget()
	tabWidget.setActive(true)
	tabWidget.setIndex(tab["index"])
	tabWidget.setName(Localization.text(tab["name"]).to_upper())
	for w in getTabWidgets():
		if w.getIndex() != tab["index"]:
			continue
		tabWidget.global_position = (w as Control).global_position
	_tabLayouts[tab["index"]] = tabLayout
	return tabLayout


func _onBtnHelpClicked() -> void:
	GuildLeagueGuide.showPopup(self)

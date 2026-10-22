## GuildLeagueDetailTab — ported from src/game/guild/view/guild-league/GuildLeagueDetailTab.js
## A tab of the league detail popup: active / inactive frame and text colour, index, name, tap callback.
## Zero-size node (the tab hangs under its origin). create() builds the layout; adoptFrom() takes the tab placeholder
## a tab layout instances (the content tabs' _tab).
class_name GuildLeagueDetailTab
extends BaseNode

var _isActive := false
var _callbackFunction: Callable = Callable()
var _index := 0


static func create() -> GuildLeagueDetailTab:
	var t := GuildLeagueDetailTab.new()
	t.syncAllChild(Ccs.GuildLeagueDetailTab)
	t._initEvents()
	return t


static func adoptFrom(placeholder: Control) -> GuildLeagueDetailTab:
	var t := GuildLeagueDetailTab.new()
	EventUiUtils.adopt(t, placeholder)
	t._initEvents()
	return t


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_imgTab"), func():
		if _callbackFunction.is_valid():
			_callbackFunction.call())


func setCallback(callback: Callable) -> void:
	_callbackFunction = callback


func setActive(active: bool) -> void:
	_isActive = active
	UIUtils.loadTexture(ui("_imgTab"), "guild-league/Tab_Active.png" if active else "guild-league/Tab.png")
	Utility.setTextColor(ui("_txtTab"), Color("#fffbe5") if active else Color("#f49a26"))


func isActive() -> bool:
	return _isActive


func setName(tabName: String) -> void:
	(ui("_txtTab") as Label).text = tabName


func setIndex(index: int) -> void:
	_index = index


func getIndex() -> int:
	return _index

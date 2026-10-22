## GuildCheatMenu — ported from src/game/guild/view/GuildCheatMenu.js (layout Ccs.GuildCheatMenu)
## The guild server cheat popup (non-live, from the guild search / guild lobby "cheat" buttons): a raw guild cheat
## command, add guild points (+ "calc": the points left to the next guild level), add league score, quick league /
## day / weekly contribution commands, reset the weekly contribution warning cache. Every command goes through
## GuildNetworkHandler.sendGuildCheatCmd (the guild connection; its response is onGuildCheatResponse).
## Kept in scripts/cheat/view (the cheat module) next to CheatMenu, it shares CollapseHelper / CheatMenuUtils.
class_name GuildCheatMenu
extends PopupBehavior

const LIST_MARGIN := 5.0

var _listView: ScrollList = null
var _editBoxCmd: LineEdit = null
var _textBoxAddPoint: LineEdit = null
var _editBoxAddLeagueScore: LineEdit = null
var _exitCallback := Callable()
var _collapses: Array = []  # CollapseHelper


static func create() -> GuildCheatMenu:
	return GuildCheatMenu.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.GuildCheatMenu)
	name = "GuildCheatMenu"


func _ready() -> void:
	super()
	_initCCS()
	_initPopup()  # _initBlackBackground: the popup's black layer (alpha 180)
	_initCmd()
	_initCollapseHelper()
	_initLeague()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


func _initCCS() -> void:
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_CENTER)  # alignCenterOfScene(_layoutPopup)
	(ui("_layoutPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	# the league / tutorial button grids are ListViews whose rows were converted in inner-container coordinates
	CheatMenuUtils.stackListView(ui("_gridLeague"), 0)
	CheatMenuUtils.stackListView(ui("_gridTutorial"), 0)
	_listView = CheatMenuUtils.listViewToScrollList(ui("_listView"), LIST_MARGIN)


func _initCollapseHelper() -> void:
	# kept: the helpers are RefCounted, the header taps call them
	_collapses = [CollapseHelper.create(ui("_layoutCmdHeader"), ui("_layoutCmd"), _listView).expand(),
		CollapseHelper.create(ui("_layoutLeagueHeader"), ui("_layoutLeague"), _listView).expand()]


func getListView() -> ScrollList:
	return _listView


func _initCmd() -> void:
	_editBoxCmd = CheatMenuUtils.addEditbox(ui("_layoutBoxCmd"), ui("_txtCmd"), "Ex. add_item;10001;100")
	_textBoxAddPoint = CheatMenuUtils.addEditbox(ui("_layoutBoxAddPoint"), ui("_textAddPoint"), "Ex. 100 or 1e3")
	_editBoxAddLeagueScore = CheatMenuUtils.addEditbox(ui("_layoutBoxAddLeagueScore"), ui("_txtAddLeagueScore"), "Ex. 100 or 1e3")
	CheatMenuUtils.onTap(ui("_layoutSendCmd"), _onSendCmdPressed)
	CheatMenuUtils.onTap(ui("_layoutSendAddPoint"), _onSendAddPointPressed)
	CheatMenuUtils.onTap(ui("_layoutCalcPoint"), _onCalcPointPressed, false)
	CheatMenuUtils.onTap(ui("_layoutSendAddLeagueScore"), _onSendAddLeagueScorePressed)


func _initLeague() -> void:
	addCheatCommand(ui("_layoutAddGuildLeague"), "add_guild;1")
	addCheatCommand(ui("_layoutEndLeague"), "finish_league")
	addCheatCommand(ui("_layoutNewDay"), "newday;1")
	addCheatCommand(ui("_layoutGenFishes"), "gen_fishes")
	addCheatCommand(ui("_layoutResetCooldown"), "reset_cooldown")
	setNewWeekContribute()
	setLastdayWeekContribute()
	setDeleteByWeekContribute()
	setOpenWeekContribute()
	setTestWeekContributeWarning()


func _net() -> GuildNetworkHandler:
	return GuildManager.getInstance().getNetwork()


func addCheatCommand(layout: Control, command: String) -> void:
	CheatMenuUtils.onTap(layout, func(): _net().sendGuildCheatCmd(command))


## UIUtils.scheduleOnce(callback, delay, key): a global timer (still runs after the menu closed, like the JS)
static func _scheduleOnce(callback: Callable, delay: float) -> void:
	(Engine.get_main_loop() as SceneTree).create_timer(delay).timeout.connect(callback)


## a later guild cheat command (does not reference the menu, which may be closed by then)
static func _sendLater(cmd: String, delay: float) -> void:
	_scheduleOnce(func(): GuildManager.getInstance().getNetwork().sendGuildCheatCmd(cmd), delay)


func setNewWeekContribute() -> void:
	CheatMenuUtils.onTap(ui("_layoutNewWeekContribute"), func():
		_net().sendGuildCheatCmd("newday;1")
		_sendLater("newday;1", 3))


## jump to the last day of the weekly contribution
func setLastdayWeekContribute() -> void:
	CheatMenuUtils.onTap(ui("_layoutLastdayWeekContribute"), func():
		var contributeConfigData = GuildManager.getInstance().getContributeConfigData()
		if contributeConfigData == null:
			return
		var guildWeeklyContrib = contributeConfigData.getGuildWeeklyContrib()
		if guildWeeklyContrib == null:
			return
		var timeDiff: float = guildWeeklyContrib.getResetTimeMs() - Time.get_unix_time_from_system() * 1000
		var days := floori(timeDiff / (86400 * 1000.0))
		if days > 0:
			_net().sendGuildCheatCmd("newday;%d" % days))


func setDeleteByWeekContribute() -> void:
	CheatMenuUtils.onTap(ui("_layoutDeleteByWeekContribute"), func():
		_net().sendGuildCheatCmd("newday;1")
		for i in 5:
			_sendLater("newday;1", 3 * (i + 1)))


func setOpenWeekContribute() -> void:
	CheatMenuUtils.onTap(ui("_layoutOpenWeekContribute"), func():
		_net().sendGuildCheatCmd("newday;7")
		_sendLater("newday;1", 3))


func setTestWeekContributeWarning() -> void:
	CheatMenuUtils.onTap(ui("_layoutTestWeekContributeWarning"), func():
		var key := GuildManager.getInstance().getKeyCacheLastWeeklyWarningCount()
		if key == "":
			return
		var cfg := UserData._store()  # fr.UserData.removeItem(key)
		if cfg.has_section_key(UserData.SECTION, key):
			cfg.erase_section_key(UserData.SECTION, key)
			cfg.save(UserData.PATH)
		GuildManager.getInstance().setHasWarningWeeklyLastDay(false)
		NotificationLayer.getInstance().notify("Week contribute warning reset"))


func _onSendCmdPressed() -> void:
	var cmd := _editBoxCmd.text
	if cmd != "":
		_net().sendGuildCheatCmd(cmd)


## Number(text): NaN -> nothing sent ("1e3" is a number)
static func _toNumber(s: String) -> Variant:
	s = s.strip_edges()
	if s == "":
		return 0
	if s.is_valid_float() or s.is_valid_int():
		return s.to_float()
	return null


static func _numStr(v: float) -> String:
	return str(int(v)) if v == floorf(v) and absf(v) < 1e18 else str(v)


func _onSendAddPointPressed() -> void:
	var number = _toNumber(_textBoxAddPoint.text)
	if number == null:
		return
	_net().sendGuildCheatCmd("add_point;" + _numStr(number))


## the points left to the next guild level
func _onCalcPointPressed() -> void:
	var myGuild = GuildManager.getInstance().getMyGuildInfo()
	if myGuild == null:
		return
	var expInfo: Dictionary = myGuild.getGuildExpInfo()
	var needPoint := maxf(float(expInfo.get("nextExp", 0)) - float(expInfo.get("currentExp", 0)), 0)
	_textBoxAddPoint.text = _numStr(needPoint)


func _onSendAddLeagueScorePressed() -> void:
	var number = _toNumber(_editBoxAddLeagueScore.text)
	if number == null:
		return
	_net().sendGuildCheatCmd("add_score;" + _numStr(number))


func setExitCallback(callback: Callable) -> void:
	_exitCallback = callback


func _exit_tree() -> void:
	if _exitCallback.is_valid():
		_exitCallback.call()

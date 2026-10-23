## GuildLeagueGuildTable — the cc.TableView delegate GuildLeagueRankingGuildPopup.js and GuildLeagueDetailGuildTab.js
## both carry (same code in the two JS files): the guilds of my league sorted by score with the rank up separator
## after the promoted ones and the rank down separator before the relegated ones (tableCellSizeForIndex /
## tableCellAtIndex / getCellStatus / numberOfCellsInTableView / getCellTypeByIdx / _updateRank / isScrolling /
## scrollToGuild), on a ScrollList in the owner's _pnl (top-anchored, _pnl height - 100: my row is under it).
class_name GuildLeagueGuildTable
extends RefCounted

const M := preload("res://scripts/guild/view/league/GuildLeagueRankingGuildMilestone.gd")

var _owner: Control = null
var _pnl: Control = null
var _tableView: ScrollList = null
## the rows reset() their width in the full-screen ranking popup only
var _resetRows := false

var _guilds: Array = []  # GuildData
var _rankUpIndex := -1
var _rankDownIndex := -1
## GuildLeagueDetailGuildTab.setGuildMilestoneTouchEnabled(false): the guild rows don't open the guild detail
var disableMilestoneTouch := false


func _init(owner: Control, pnl: Control, resetRows: bool) -> void:
	_owner = owner
	_pnl = pnl
	_resetRows = resetRows


func getGuilds() -> Array: return _guilds
func getRankUpIndex() -> int: return _rankUpIndex
func getRankDownIndex() -> int: return _rankDownIndex
func getTableView() -> ScrollList: return _tableView


## _initTableView: (pnl width, pnl height - 100) from the panel's top
func initTableView() -> void:
	var size := _pnl.size
	_tableView = ScrollList.new()
	_tableView.name = "_tableView"
	_tableView.separation = 0
	_tableView.size = Vector2(size.x, maxf(0, size.y - 100))
	_tableView.custom_minimum_size = _tableView.size
	_tableView.position = Vector2.ZERO
	_pnl.add_child(_tableView)
	_pnl.move_child(_tableView, 0)  # zOrder 1, my row 3
	_tableView.item_clicked.connect(_onCellClicked)


## _hasRankData: data with at least one guild
static func hasRankData(data) -> bool:
	return data != null and data is Dictionary and data.get("guilds") is Array and (data["guilds"] as Array).size() > 0


## _resetRankData: no guilds, no separators
func resetData() -> void:
	_guilds = []
	_rankUpIndex = -1
	_rankDownIndex = -1


## _updateRank(data): {guilds, indexRankUp, indexRankDown} (GuildManager.getGuildRankingData); false (and reset) when
## there is no guild
func setData(data) -> bool:
	if not hasRankData(data):
		resetData()
		return false
	_guilds = (data["guilds"] as Array).duplicate()
	_rankUpIndex = int(data["indexRankUp"])
	_rankDownIndex = int(data["indexRankDown"])
	_guilds.sort_custom(func(a, b): return a.getGuildScore() > b.getGuildScore())
	return true


func promotionCount() -> int:
	return _rankUpIndex if _rankUpIndex > 0 else 0


func relegationCount() -> int:
	return _guilds.size() - _rankDownIndex if _rankDownIndex > 0 else 0


func tableCellSizeForIndex(idx: int) -> Vector2:
	var indexRankDown := _rankDownIndex + 1 if _rankUpIndex > 0 else _rankDownIndex
	if idx == _rankUpIndex:
		return Vector2(_pnl.size.x, GuildLeagueRankingGuildMilestoneRankUp.HEIGHT)
	elif idx == indexRankDown:
		return Vector2(_pnl.size.x, GuildLeagueRankingGuildMilestoneRankDown.HEIGHT)
	return Vector2(_pnl.size.x, M.SIZE.y)


## a cell: a holder of the cell size, the row's anchor point at its centre (setPosition(width / 2, height / 2))
func tableCellAtIndex(idx: int) -> Control:
	var cellSize := tableCellSizeForIndex(idx)
	var cell := Control.new()
	cell.name = "cell%d" % idx
	cell.size = cellSize
	cell.custom_minimum_size = cellSize
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var type := getCellTypeByIdx(idx)
	var slot: GuildLeagueRankingGuildMilestone = null
	if type == M.TYPE.RANK_UP:
		slot = GuildLeagueRankingGuildMilestoneRankUp.create()
	elif type == M.TYPE.RANK_DOWN:
		slot = GuildLeagueRankingGuildMilestoneRankDown.create()
	else:
		var other := GuildLeagueRankingGuildMilestoneOther.create()
		other.setDelegate(_owner)
		var infoIdx := idx
		if idx > _rankUpIndex and _rankUpIndex > 0:
			infoIdx -= 1
		if idx > _rankDownIndex and _rankDownIndex > 0:
			infoIdx -= 1
		if infoIdx >= 0 and infoIdx < _guilds.size():
			other.setInfo(_guilds[infoIdx], infoIdx + 1, getCellStatus(infoIdx))
		if disableMilestoneTouch:
			other.disableClickEvent()
		slot = other
	slot.position = cellSize * 0.5
	cell.add_child(slot)
	cell.set_meta(&"slot", slot)
	cell.set_meta(&"type", type)
	return cell


func getCellStatus(idx: int) -> int:
	if idx < _rankUpIndex and _rankUpIndex > 0:
		return M.RANK.PROMOTION
	elif idx > _rankDownIndex - 1 and _rankDownIndex > 0:
		return M.RANK.RELEGATION
	return M.RANK.STAND_STILL


func numberOfCellsInTableView() -> int:
	var nMilestone := _guilds.size()
	if _rankUpIndex > 0:
		nMilestone += 1
	if _rankDownIndex > 0:
		nMilestone += 1
	return nMilestone


func getCellTypeByIdx(idx: int) -> int:
	var indexRankDown := _rankDownIndex + 1 if _rankUpIndex > 0 else _rankDownIndex
	if idx == _rankUpIndex:
		return M.TYPE.RANK_UP
	elif idx == indexRankDown and _rankDownIndex > 0:
		return M.TYPE.RANK_DOWN
	return M.TYPE.MILESTONE_INFO


## reloadData: every cell (a league has a few dozen guilds); the separators drawn under their neighbours
## (cell.setLocalZOrder(-1): the tab overlaps the row above / below)
func reloadData() -> void:
	if _tableView == null:
		return
	_tableView.clear_items()
	var separators := []
	for idx in numberOfCellsInTableView():
		var cell := tableCellAtIndex(idx)
		_tableView.add_item(cell)
		var slot: GuildLeagueRankingGuildMilestone = cell.get_meta(&"slot")
		if _resetRows or cell.get_meta(&"type") != M.TYPE.MILESTONE_INFO:
			slot.reset()
		if cell.get_meta(&"type") != M.TYPE.MILESTONE_INFO:
			separators.append(cell)
	var content := _tableView.get_content()
	for cell in separators:
		content.move_child(cell, 0)


func isScrolling() -> bool:
	return _tableView != null and (_tableView._drag_active or _tableView._inertia_active)


func scrollToGuild(guildId: int) -> void:
	if _tableView == null:
		return
	var index := 0
	for i in _guilds.size():
		if _guilds[i] and _guilds[i].getGuildID() == guildId:
			index = i
	_tableView.scroll_to(index * M.SIZE.y, 0.2)


func _onCellClicked(cell: Control) -> void:
	if cell == null or not cell.has_meta(&"slot"):
		return
	var slot = cell.get_meta(&"slot")
	if slot is GuildLeagueRankingGuildMilestoneOther:
		slot.onClicked()

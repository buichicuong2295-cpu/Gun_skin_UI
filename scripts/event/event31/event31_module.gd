## Event31Module — ported from src/game/event/event31/Event31Module.js (+ Event31Utils.js)
## TODO(GĐ3): out-of-token "buy" (gold shop), QuestModule.showQuestLayer.
class_name Event31Module
extends RefCounted

static var _instance: Event31Module = null

var _data: Event31Data = Event31Data.getInstance()
var _popup: Node = null
var _popupRanking: Node = null


static func getInstance() -> Event31Module:
	if _instance == null:
		_instance = Event31Module.new()
		InboxRewardLayer.addEventDelegateProvider(_instance.getPopup)
	return _instance


func clearOnLogin() -> void:
	_data.clearLogin()


func getPopup() -> Node: return _popup if is_instance_valid(_popup) else null
func setPopup(p: Node) -> void: _popup = p
func getRankingPopup() -> Node: return _popupRanking if is_instance_valid(_popupRanking) else null
func setRankingPopup(p: Node) -> void: _popupRanking = p


func checkAndSendTurnRequest(turn: int) -> bool:
	var cur := _data.getCurrentMapConfig()
	if not cur:
		return false
	if _data.getToken() < cur.getCost():
		showPopupOutOfToken()
		return false
	Event31NetworkHandler.getInstance().sendEvent31TurnRequest(turn)
	return true


func showPopupOutOfToken() -> void:
	var popup := Event31Popups.showInform()
	if not popup:
		return
	popup.setMessage(Localization.text("txt_notify_not_enough_token").replace("@token@", Localization.text("txt_event31_token")))
	popup.setYesString(Localization.text("TXT_BUY_MORE"))
	popup.setNoString(Localization.text("TXT_FIND_MORE"))
	popup.setEmo("e31_token.png")
	popup.setYesCallback(func(): PopupManager.showPopupUnavailable())  # TODO(GĐ3): gold shop
	popup.setNoCallback(func():
		var p = getPopup()
		if p:
			p.hide_popup()
		# TODO(GĐ3): QuestModule.showQuestLayer()
	)


func refreshReddot() -> void:
	var icon = EventManager.getInstance().getEventIcon(EventConstant.EVENT_ID.EVENT_31)
	if icon:
		icon.setRedDotVisible(_data.hasReddot())
	EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_ALL)


func showRankingPopup() -> Node:
	var parent = getPopup()
	if not parent:
		return null
	var popup = parent.get_node_or_null("Event31RankingPopup")
	if not popup:
		popup = Event31RankingPopup.new()
		popup.name = "Event31RankingPopup"
		parent.add_child(popup)
		EventUiUtils.setLocalZOrder(popup, 1)
		popup.show_popup()
	return popup


func showPopup() -> Node:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup = parent.get_node_or_null("Event31Popup")
	if not popup:
		popup = Event31Popup.new()
		popup.name = "Event31Popup"
		popup.modulate.a = 0
		parent.add_child(popup)
		popup.create_tween().tween_property(popup, "modulate:a", 1.0, 0.2)
	return popup


# ──────────────────────── Event31Utils ────────────────────────

## Event31Utils.formatItemCell(item, size = 60 x 60)
static func formatItemCell(item: ItemCell, size = null) -> void:
	EventRewardUtils.formatItemCell(item, size)


## Event31Utils.shortestPathBottomToTop: BFS over 1-cells from any bottom-row cell to the top row; [[row, col]...]
## from bottom to top, or [] when there is none (JS returns an error string, whose length is > 0)
static func shortestPathBottomToTop(grid: Array) -> Array:
	if grid.is_empty() or grid[0].is_empty():
		return []
	var R := grid.size()
	var C: int = grid[0].size()
	var dirs := [[-1, 0], [1, 0], [0, -1], [0, 1]]
	var queue := []
	var visited := {}
	var bottomRow := R - 1
	var endNode = null
	for c in C:
		if grid[bottomRow][c] == 1:
			queue.append([bottomRow, c])
			visited["%d-%d" % [bottomRow, c]] = null
	while not queue.is_empty():
		var cur: Array = queue.pop_front()
		if cur[0] == 0:
			endNode = cur
			break
		for d in dirs:
			var nr: int = cur[0] + d[0]
			var nc: int = cur[1] + d[1]
			var key := "%d-%d" % [nr, nc]
			if nr >= 0 and nr < R and nc >= 0 and nc < C and grid[nr][nc] == 1 and not visited.has(key):
				visited[key] = cur
				queue.append([nr, nc])
	if endNode == null:
		return []
	var path := []
	var curr = endNode
	while curr != null:
		path.append([curr[0], curr[1]])
		curr = visited.get("%d-%d" % [curr[0], curr[1]])
	path.reverse()
	return path

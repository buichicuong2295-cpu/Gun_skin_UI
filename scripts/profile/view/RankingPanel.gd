## RankingPanel — ported from src/game/profile/ranking/RankingPanel.js (layout Res.RANKING_PANEL_CCS) + Medal.js
## (Res.MEDAL_CCS): the "personal profile" tab — earned medals in a 4-column grid, or the "no medal" note.
## _listViewMain is a ccui.ListView: its item layouts are moved into a ScrollList in the same order (cc2gd rule 9).
## The node's origin is the list's centre.
## TODO(GĐ3): VIP block (VipProfileBox, total bonus) when VipData is available — removed like the JS does without VIP.
class_name RankingPanel
extends BaseNode

const N_COL := 4
const MEDAL_SIZE := Vector2(100, 100)

var _data = null  # ProfileModule.ProfileAchievementResponse
var _scroll: ScrollList = null
var _gridHolder: Control = null
var _baseLayoutMedalHeight := 0.0
var _rows: Array = []


## ScrollList builds its content in _ready: the rows go in once both are in the tree
func _ready() -> void:
	for r in _rows:
		_scroll.add_item(r)


func _init() -> void:
	super()
	syncAllChild(Res.RANKING_PANEL_CCS)
	var lv: Control = ui("_listViewMain")
	_scroll = ScrollList.new()
	_scroll.separation = 0
	_scroll.size = lv.size
	# VipData not available: the VIP rows go away (_checkAndAddVip)
	for n in ["_layoutVip", "_layoutLineVip", "_layoutTitleVip", "_layoutVipBonus"]:
		var c: Node = ui(n)
		c.get_parent().remove_child(c)
		c.queue_free()
	var rows := []
	for c in lv.get_children():
		if c is Control:
			rows.append(c)
	rows.sort_custom(func(a, b): return a.offset_top < b.offset_top)
	lv.add_child(_scroll)
	for r in rows:
		var h: float = r.offset_bottom - r.offset_top
		var w: float = r.offset_right - r.offset_left
		lv.remove_child(r)
		r.owner = null
		r.set_anchors_preset(Control.PRESET_TOP_LEFT)
		r.custom_minimum_size = Vector2(w, h)
		r.size = Vector2(w, h)
	_rows = rows
	_baseLayoutMedalHeight = (ui("_layoutMedals") as Control).size.y
	_gridHolder = Control.new()
	_gridHolder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(ui("_layoutMedals") as Control).add_child(_gridHolder)
	InventoryItemUI._setText(ui("_txtTitleMedals"), Localization.text("TXT_MEDAL").to_upper())
	InventoryItemUI._setText(ui("_txtNoMedal"), Localization.text("TXT_NO_MEDAL"))


func setData(data) -> void:
	_data = data
	syncData()


func syncData() -> void:
	if _data:
		_setMedals(_data.medals)


func _setMedals(medals: Array) -> void:
	for c in _gridHolder.get_children():
		c.queue_free()
	var layout: Control = ui("_layoutMedals")
	var n := medals.size()
	ui("_layoutNoMedal").visible = n == 0
	if n == 0:
		return
	var rows := ceili(n / float(N_COL))
	var w := layout.size.x
	var cellW := w / N_COL
	var height := rows * MEDAL_SIZE.y
	layout.custom_minimum_size.y = height
	layout.size.y = height
	for i in n:
		var medal := _createMedal(medals[i]["id"], medals[i]["amount"])
		var r := floori(i / float(N_COL))
		var c := i % N_COL
		var inRow := mini(N_COL, n - r * N_COL)
		medal.position = Vector2(w * 0.5 + (c - (inRow - 1) * 0.5) * cellW, MEDAL_SIZE.y * (r + 0.5))
		_gridHolder.add_child(medal)
	_scroll._relayout.call_deferred()


## Medal.js: item image + "x<amount>"; origin = centre
func _createMedal(id: int, amount: float) -> BaseNode:
	var m := BaseNode.new()
	m.syncAllChild(Res.MEDAL_CCS)
	UIUtils.loadTexture(m.ui("_imgMedal"), ItemUtils.getItemImage(id))
	InventoryItemUI._setText(m.ui("_txtAmount"), "x" + str(int(amount)))
	return m

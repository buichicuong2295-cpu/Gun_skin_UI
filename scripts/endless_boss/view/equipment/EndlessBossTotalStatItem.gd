## EndlessBossTotalStatItem — ported from src/game/endless-boss/view/equipment/EndlessBossTotalStatItem.js
## (+ EndlessBossTotalStatItemDetail as the inner class Detail) A stat of the total stat popup: icon, name, total; tap
## expands the basic / equipment / skin / reborn parts below.
class_name EndlessBossTotalStatItem
extends BaseNode

## ENDLESS_BOSS_TOTAL_STAT_ITEM_DETAIL_TYPE / _CONFIG
const DetailType := {BASIC = 0, EQUIPMENT = 1, SKIN = 2, REBORN = 3}
const DETAIL_NAMES := {0: "txt_basic", 1: "txt_equipment", 2: "txt_skin", 3: "txt_reborn"}
const DETAIL_ROW_H := 40.0

var _isExpanded := false
var _listDetailItems: Array = []
var _listDetailData: Array = []
var _popup = null
var _rootH := 0.0


static func create() -> EndlessBossTotalStatItem:
	var t := EndlessBossTotalStatItem.new()
	t.syncAllChild(Ccs.EndlessBossTotalStatItem)
	EndlessBossUi.setContainer(t, t.ui("_root"))
	t._rootH = t.size.y
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	GameUtils.initPressableWidget(t, t.toggleExpand)
	return t


## data: {total, gear, skin, reborn}
func setData(config, data: Dictionary) -> void:
	if config == null:
		return
	var type: int = config.type
	UIUtils.loadTexture(ui("_imgAttribute"), config.img)
	(ui("_txtAttribute") as Label).text = Localization.text("txt_" + config.name)
	_listDetailData = [
		{type = DetailType.BASIC, stringValue = _getStrValue(type, data.total - data.gear - data.skin - data.reborn)},
		{type = DetailType.EQUIPMENT, stringValue = _getStrValue(type, data.gear)},
		{type = DetailType.SKIN, stringValue = _getStrValue(type, data.skin)},
	]
	if data.reborn > 0:
		_listDetailData.append({type = DetailType.REBORN, stringValue = _getStrValue(type, data.reborn)})
	(ui("_txtTotal") as Label).text = _getStrValue(type, data.total)


func setPopup(popup) -> void: _popup = popup


func _getStrValue(type: int, value: float) -> String:
	return EndlessBossUtils.getStrStatValue(type, value, true)


func updateDetailItems(listItems: Array) -> void:
	_listDetailItems = []
	for i in listItems.size():
		var w := Detail.create()
		w.setData(listItems[i].type, listItems[i].stringValue)
		(ui("_nodeDetail") as Control).add_child(w)
		w.position = Vector2(0, i * DETAIL_ROW_H) - w.pivot_offset
		_listDetailItems.append(w)


func toggleExpand() -> void:
	if _isExpanded:
		collapse()
	else:
		expand()
	if _popup and _popup.has_method(&"updateLayout"):
		_popup.updateLayout(self)


func isExpanded() -> bool: return _isExpanded


## height = the top part + one row per detail
func expand() -> void:
	if _listDetailItems.is_empty():
		updateDetailItems(_listDetailData)
	_isExpanded = true
	var nodeDetail: Control = ui("_nodeDetail")
	_setHeight(nodeDetail.position.y + _listDetailItems.size() * DETAIL_ROW_H + 5)
	(ui("_imgLine") as Control).visible = false
	(ui("_imgLineDetail") as Control).visible = true
	nodeDetail.visible = true
	UIUtils.loadTexture(ui("_imgDropdown"), "endless-boss-equip/stat/icon_up.png")


func collapse() -> void:
	_isExpanded = false
	_setHeight(_rootH)
	(ui("_imgLine") as Control).visible = true
	(ui("_imgLineDetail") as Control).visible = false
	(ui("_nodeDetail") as Control).visible = false
	UIUtils.loadTexture(ui("_imgDropdown"), "endless-boss-equip/stat/icon_drop.png")


func _setHeight(h: float) -> void:
	size.y = h
	custom_minimum_size.y = h
	(ui("_imgBgrGray") as Control).size.y = h


## EndlessBossTotalStatItemDetail: "Cơ bản / Trang bị / Ngoại trang / Chuyển sinh" + the value
class Detail extends BaseNode:
	static func create() -> Detail:
		var d := Detail.new()
		d.syncAllChild(Ccs.EndlessBossTotalStatItemDetail)
		EndlessBossUi.setContainer(d, d.ui("_root"))
		return d

	func setData(type: int, stringValue: String) -> void:
		if not DETAIL_NAMES.has(type):
			return
		(ui("_txtAttribute") as Label).text = Localization.text(DETAIL_NAMES[type])
		(ui("_txtTotal") as Label).text = stringValue

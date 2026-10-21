## MapSagaPersonalRecordPanel — src/game/map-saga/view/info/MapSagaPersonalRecordPanel.js, the
## DragonPalacePersonalRecordPanel of the dragon palace info popup (layout Ccs.MapSagaPersonalRecordPanel): the
## "King of the sea" title (flag + PersonalRecordIcon + attributes), its sub actions (one row per dragon kind, a
## progress bar) in a scroll list, and when the titles renew. Origin = the panel anchor; it hangs below it.
class_name MapSagaPersonalRecordPanel
extends BaseNode

const ROW_HEIGHT := 75.0
const ROW_WIDTH := 242.0

var _data: PersonalRecordData.Milestone = null
var _milestones: Array = []
var _list: ScrollList = null


static func create() -> MapSagaPersonalRecordPanel:
	return MapSagaPersonalRecordPanel.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MapSagaPersonalRecordPanel)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	(ui("_txtPersonalRecord") as Label).text = Localization.text("txt_personal_record")
	_list = MapSagaInfoPopup._createScrollList(ui("_scrollView"))


## onEnter (the scroll list is ready in the tree)
func _ready() -> void:
	_syncData()
	_syncRecordRenewTime()


## DragonPalacePersonalRecordPanel._syncData: the KING_OF_SEA milestone
func _syncData() -> void:
	_data = PersonalRecordData.getInstance().getMilestone(PersonalRecordUtils.ID.KING_OF_SEA)
	if _data == null:
		return
	(ui("_txtTitle") as Label).text = _data.getRecordTitleText()
	(ui("_txtAttribute") as Label).text = _data.getAttributesText()
	(ui("_txtNote") as Label).text = _data.getRecordTitleText()
	_syncSubActions()
	TextUtils.fitTextWidth(ui("_txtTitle"), (ui("_imgFlag") as Control).size.x)


func _syncSubActions() -> void:
	var holder: Control = ui("_imgIcon")
	var icon := PersonalRecordIcon.create()
	icon.hideMark()
	icon.setInfo(_data.getID(), _data.getLevel(), PersonalRecordData.getInstance().getCurrentYear())
	holder.add_child(icon)
	icon.position = holder.size * 0.5
	_milestones = []
	_list.clear_items()
	for info in _data.getSubActions():
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(ROW_WIDTH, ROW_HEIGHT)
		row.size = row.custom_minimum_size
		var m := MapSagaPersonalRecordMilestone.new()
		row.add_child(m)
		m.position = row.size * 0.5
		m.setInfo(info)
		_list.add_item(row)
		_milestones.append(m)


## "the titles renew at <time>" (TXT_RECORD_NEXT_RESET, the date on its own line)
func _syncRecordRenewTime() -> void:
	var txt: Label = ui("_txtNote")
	txt.text = Localization.text("TXT_RECORD_NEXT_RESET").replace("{time}", "\n" + PersonalRecordData.getInstance().getRenewTimeText())
	TextUtils.fitTextWidth(txt, 500)


## the space it takes below its anchor (_imgPnl + 120)
func getHeight() -> float:
	return (ui("_imgPnl") as Control).size.y + 120


## MapSagaPersonalRecordMilestone: one sub action row (layout Ccs.MapSagaPersonalRecordMilestone), origin = centre
class MapSagaPersonalRecordMilestone extends BaseNode:
	const PROGRESS_WIDTH := 168.0
	const ICONS := {35: "IconMetalDragon.png", 36: "IconWoodDragon.png", 37: "IconWaterDragon.png",
		38: "IconFireDragon.png", 39: "IconEarthDragon.png"}  # PERSONAL_RECORD_CONSTANTS.ID.CATCH_*_DRAGON

	func _init() -> void:
		super()
		syncAllChild(Ccs.MapSagaPersonalRecordMilestone)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setInfo(info: PersonalRecordData.SubAction) -> void:
		if info == null:
			return
		(ui("_txtProgress") as Label).text = "%s/%s" % [MapSagaQuestIcon._num(info.getCurrentAccumulate()),
			MapSagaQuestIcon._num(info.getNextAccumulate())]
		(ui("_txtTitle") as Label).text = info.getDescriptionText()
		var next := info.getNextAccumulate()
		var percent := info.getCurrentAccumulate() * 100.0 / next if next > 0 else 0.0
		UIUtils.setCocosWidth(ui("_imgProgress"), clampf(percent, 0, 100) * PROGRESS_WIDTH / 100)
		if ICONS.has(info.getID()):
			Utility.reloadImageTexture(ui("_imgIcon"), ICONS[info.getID()])
		TextUtils.fitTextWidth(ui("_txtTitle"), 160)

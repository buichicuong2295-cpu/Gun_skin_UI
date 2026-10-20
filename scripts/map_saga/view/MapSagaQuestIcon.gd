## MapSagaQuestIcon — ported from src/game/map-saga/view/info/MapSagaQuestIcon.js (layout Ccs.MapSagaQuestIcon)
class_name MapSagaQuestIcon
extends BaseNode

var _info: MapSagaCondition = null


func _init() -> void:
	super()
	syncAllChild(Ccs.MapSagaQuestIcon)


func setInfo(info: MapSagaCondition) -> void:
	if info == null:
		return
	_info = info
	UIUtils.loadTexture(ui("_imgFishIcon"), MapSagaUtils.getQuestFishIcon(info.getCondition()))
	adjust()
	(ui("_txtProgress") as Label).text = "%s/%s" % [_num(info.getCurrentValue()), _num(info.getUnlockValue())]


func adjust() -> void:
	var box: Control = ui("_imgBox")
	var icon: TextureRect = ui("_imgFishIcon")
	var target := box.size.x * 0.75
	var current := icon.size  # ignoreContentAdaptWithSize(false): content size stays the layout size
	var s := minf(target / current.x, target / current.y)
	icon.pivot_offset = icon.size * 0.5
	icon.scale = Vector2(s, s)


## JS number -> string (no trailing .0)
static func _num(v: float) -> String:
	return str(int(v)) if v == floorf(v) else str(v)

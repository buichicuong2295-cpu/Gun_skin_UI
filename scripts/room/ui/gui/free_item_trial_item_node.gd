## FreeItemTrialItemNode — ported from src/game/room/ui/gui/FreeItemTrialItemNode.js (_ccs.FreeItemTrialItemNode):
## the free item + its "Free" tag + the trial time, shared by the trial popups and the item flight.
## The layout (Ccs.FreeItemTrialItemNode) is a zero-size node at its centre; it is nested in the option node and the
## leave popup, so this wraps a layout instance (fromNode) or makes one (create) instead of being the node itself.
class_name FreeItemTrialItemNode
extends RefCounted

var node: Control
var _imgItem: Control
var _txtFree: Label
var _txtDuration: Label


## new FreeItemTrialItemNode(): a new layout instance (node, not in the tree yet)
static func create() -> FreeItemTrialItemNode:
	var n := (load(Ccs.FreeItemTrialItemNode) as PackedScene).instantiate() as Control
	n.name = "FreeItemTrialItemNode"
	return fromNode(n)


## the nested layout instance of a popup / option node
static func fromNode(n: Control) -> FreeItemTrialItemNode:
	var w := FreeItemTrialItemNode.new()
	w.node = n
	w._imgItem = FreeItemTrialUIUtils.find(n, "_imgItem")
	w._txtFree = FreeItemTrialUIUtils.find(n, "_txtFree")
	w._txtDuration = FreeItemTrialUIUtils.find(n, "_txtDuration")
	if w._txtFree:
		w._txtFree.text = FreeItemTrialUIUtils.capitalizeFirst(Localization.text("txt_free"))
	return w


func setItem(itemId: int) -> void:
	FreeItemTrialUIUtils.setItemIcon(_imgItem, itemId)


## setDurationSeconds: "+@minutes@p", at least 1 minute
func setDurationSeconds(durationSeconds: float) -> void:
	var durationMinutes := maxi(1, ceili(durationSeconds / 60.0))
	if _txtDuration:
		_txtDuration.text = Localization.text(FreeItemTrialUIUtils.TEXT_KEY.DURATION_FORMAT).replace("@minutes@", str(durationMinutes))


func setCountdownSeconds(remainSeconds: float) -> void:
	if _txtDuration:
		_txtDuration.text = TimeUtil.toMMSS(ceilf(remainSeconds))

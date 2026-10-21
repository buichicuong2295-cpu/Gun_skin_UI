## BlindBoxRewardPopup — ported from src/game/blind-box/view/BlindBoxRewardPopup.js (layout Ccs.BlindBoxRewardPopup,
## a ClaimItemLayer): the gifts of several boxes opened at once ("you received <n> <box>, ..."), 4 per row,
## 16 per page. BlindBoxRewardPopup.claim(items, boxes, callback, done) (the queue's done when it closes).
class_name BlindBoxRewardPopup
extends ClaimItemLayer

var _queueDoneCallback := Callable()
var _queueFlowFinished := false


static func claim(items: Array, boxes: Array = [], cb := Callable(), done := Callable()) -> BlindBoxRewardPopup:
	var parent := PopupManager.getParentForPopup()
	if items.is_empty() or parent == null:
		BlindBoxManager.getInstance().refreshBlindBoxInfoIfRewardQueueEmpty()
		if done.is_valid():
			done.call()
		return null
	var layer := BlindBoxRewardPopup.new()
	layer.name = "BlindBoxRewardPopup"
	layer.z_index = RewardManager.SUB_POPUP_ZORDER
	parent.add_child(layer)
	layer.show_layer()
	layer.setBoxesInfo(boxes)
	layer.setItems(items)
	layer._queueDoneCallback = done
	layer.setHideCallback(cb)
	return layer


func _getCCSFile() -> String:
	return Ccs.BlindBoxRewardPopup


## as ClaimItemLayer._initCCS; the title here is rich text (kept out of the base's Label _txtTitle)
func _initCCS() -> void:
	syncAllChild(_getCCSFile())
	_imgTitle = ui("_imgTitle")
	_txtClaim = ui("_txtClaim")
	_btnClaim = ui("_btnClaim")
	_btnInventory = ui("_btnInventory")
	_txtClaim.text = Localization.text("TXT_CLAIM")
	_btnInventory.visible = false
	_initNodeItems()


## (the layout keeps its own title)
func _localize() -> void:
	pass


func _initGrid() -> void:
	_grid = GridView.create()
	_grid.setMaxColumn(4)
	_grid.setMargin(30)
	_grid.setDelegate(self)
	var layout: Control = ui("_layout")
	layout.add_child(_grid)
	_grid.pivot_offset = Vector2.ZERO
	_grid.position = Vector2(layout.size.x * 0.5, layout.size.y * 0.58)  # (width 0.5, height 0.42) y up
	setMaxCells(16)


## "you received {1}": n <box icon>, ...
func setBoxesInfo(boxes: Array) -> void:
	var parts := []
	for b in boxes:
		parts.append(getTextBlindBox(int(b.get("boxId", 0)), int(b.get("boxAmount", 0))))
	var text := Localization.text("txt_blind_box_receive").replace("{1}", ", ".join(parts))
	var t = ui("_txtTitle")
	if t is Label:
		t = HtmlText.createFromText(t, true)
	if t != null and t.has_method(&"setString"):
		t.setString(text)


static func getTextBlindBox(boxId: int, amount: int) -> String:
	return "<font outline=#562F1F,2 size=34 color=#FCCE00 > %d </font> <img src=#%s scale=1>" % [amount,
		ItemUtils.getItemImage(boxId)]


func adjustItem(item: ItemCell) -> void:
	EventRewardUtils.formatItemCell(item, Vector2(110, 110))


func _finishQueueTask() -> void:
	if _queueFlowFinished:
		return
	_queueFlowFinished = true
	BlindBoxManager.getInstance().refreshBlindBoxInfoIfRewardQueueEmpty()
	var done := _queueDoneCallback
	_queueDoneCallback = Callable()
	if done.is_valid():
		done.call()


func _onHideDone() -> void:
	super()
	_finishQueueTask()


func _exit_tree() -> void:
	_finishQueueTask()

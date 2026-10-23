## Event36TierReward — ported from src/game/event/event36/view/Event36TierReward.js (Event36TierReward, layout
## Ccs.Event36TierReward): one resource choice (gold / diamond / shell) of the reward box. Zero-size node.
## The box itself (Event36TierRewardBox) is Event36TierRewardBox.gd.
class_name Event36TierReward
extends BaseNode

var _index := 0
var _itemId := 0
var _itemAmount := 0.0
var _layout: Control
var _imgReward: Control
var _imgSelected: Control
var _imgCheck: Control
var _txtRewardAmount: Node


static func create() -> Event36TierReward:
	var r := Event36TierReward.new()
	r.syncAllChild(Ccs.Event36TierReward)
	r.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(r._rootNode)
	r._layout = r._nodes.get("_layout")
	r._imgReward = r._nodes.get("_imgReward")
	r._imgSelected = r._nodes.get("_imgSelected")
	r._imgCheck = r._nodes.get("_imgCheck")
	r._txtRewardAmount = r._nodes.get("_txtRewardAmount")
	r._initTouchArea()
	r.setSelected(false)
	return r


func _initTouchArea() -> void:
	if _layout:
		_layout.mouse_filter = Control.MOUSE_FILTER_STOP


func setIndex(index: int) -> void: _index = index
func getIndex() -> int: return _index
func getItemId() -> int: return _itemId
func getItemAmount() -> float: return _itemAmount
func getImgReward() -> Control: return _imgReward
func getLayout() -> Control: return _layout


func setData(itemId: int, itemAmount: float) -> void:
	_itemId = itemId
	_itemAmount = itemAmount
	if _imgReward:
		UIUtils.loadTexture(_imgReward, ItemUtils.getItemImageSmall(itemId))
	if _txtRewardAmount:
		Event36Ui.setText(_txtRewardAmount, MeowUtils.formatNumber(ceilf(_itemAmount), 4, true))


func setSelected(selected: bool) -> void:
	if _imgSelected:
		_imgSelected.visible = selected
	if _imgCheck:
		_imgCheck.visible = selected

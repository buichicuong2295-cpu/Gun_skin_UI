## Event36TierRewardBox — ported from src/game/event/event36/view/Event36TierReward.js (Event36TierRewardBox,
## layout Ccs.Event36TierRewardBox): the pouch accumulated so far in each resource (one Event36TierReward per
## resource price, stacked) and the selected one big; tapping another resource selects it (EVENT_36_SELECT_RESOURCE).
class_name Event36TierRewardBox
extends BaseNode

const CENTER_Y_PERCENT := 0.4
const REWARD_GAP := 55.0

var _btns: Array = []  # Event36TierReward[]
var _eventData: Event36Data = null
var _tierRewards: Array = []
var _index := 0
var _layout: Control
var _layoutSelect: Control
var _node: Control
var _imgReward: Control
var _txtRewardAmount: Node


static func adoptFrom(placeholder: Control) -> Event36TierRewardBox:
	var b := Event36TierRewardBox.new()
	EventUiUtils.adopt(b, placeholder)
	b._bind()
	return b


static func create() -> Event36TierRewardBox:
	var b := Event36TierRewardBox.new()
	b.syncAllChild(Ccs.Event36TierRewardBox)
	b.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(b._rootNode)
	b._bind()
	return b


func _bind() -> void:
	_layout = ui("_layout")
	_layoutSelect = _nodes.get("_layoutSelect")
	_imgReward = _nodes.get("_imgReward")
	_txtRewardAmount = _nodes.get("_txtRewardAmount")
	# this._node = new cc.Node() in _layout: a zero-size node at the layout's (Cocos) origin
	_node = Control.new()
	_node.name = "_node"
	_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(_node)
	_node.position = Vector2(0, _layout.size.y)


func syncData(tierRewards: Array, eventData: Event36Data = null) -> void:
	_eventData = eventData if eventData else Event36Manager.getInstance().getData()
	_tierRewards = tierRewards
	_clearBtns()
	_node.position = Vector2(0, _layout.size.y)
	var rewards := _createRewardsFromResourcePrices()
	for i in rewards.size():
		_addBtn(rewards[i], i)
	if _btns.size() < 1:
		return
	_index = 0
	_syncSelectedIndex()
	_clampSelectedIndex()
	_syncSelectedRewardInfo()
	_doLayout()
	_syncSelectedState()


func _addBtn(reward: Dictionary, index: int) -> void:
	if reward.is_empty() or reward["amount"] <= 0:
		return
	var btn := Event36TierReward.create()
	btn.setIndex(index)
	btn.setData(reward["itemId"], reward["amount"])
	GameUtils.initPressableWidget(btn.getLayout(), _onRewardPressed.bind(btn))
	_btns.append(btn)
	_node.add_child(btn)


func _createRewardsFromResourcePrices() -> Array:
	var rewards := []
	var totalPouchGold := _getAccumulatedPouchGold()
	for priceInfo in (_eventData.getResourcePrices() if _eventData else []):
		if not priceInfo:
			continue
		var price: float = priceInfo.getPrice()
		if price <= 0:
			continue
		rewards.append({"itemId": priceInfo.getItemId(), "amount": totalPouchGold / price})
	return rewards


func _getAccumulatedPouchGold() -> float:
	var total := 0.0
	var currentTier := _getCurrentTier()
	for tier in _tierRewards:
		if tier and tier.getTierIndex() <= currentTier:
			total += tier.getPouchValueGoldOnReach()
	return total


func _getCurrentTier() -> int:
	var currentDive := _eventData.getCurrentDive() if _eventData else null
	return currentDive.getCurrentTier() if currentDive else 0


func _syncSelectedIndex() -> void:
	if not _eventData:
		return
	var button = getBtnByItemId(_eventData.getSelectedResourceItemId())
	if button:
		_index = button.getIndex()


func _clampSelectedIndex() -> void:
	if _getSelectedRewardButton():
		return
	_index = _btns[0].getIndex() if _btns.size() > 0 else 0


func _syncSelectedState() -> void:
	for btn in _btns:
		if is_instance_valid(btn):
			btn.setSelected(btn.getIndex() == _index)


func _onRewardPressed(button: Event36TierReward) -> void:
	if not button or button.getIndex() == _index or not _checkCanSwitchBtn():
		return
	_index = button.getIndex()
	_syncSelectedState()
	_syncSelectedRewardInfo(button)
	_syncSurfaceRewardPreview(button)
	Event36Manager.getInstance().requestSelectResource(button.getItemId())


func _syncSurfaceRewardPreview(button: Event36TierReward) -> void:
	var popup = Event36Manager.getInstance().getPopup()
	if popup and popup.has_method("syncSurfaceRewardPreview"):
		popup.syncSurfaceRewardPreview(button.getItemId())


func _checkCanSwitchBtn() -> bool:
	return Event36Manager.getInstance().getNetwork().canSendCmd(ProtoCmd.EVENT_36_SELECT_RESOURCE)


func getBtnByItemId(itemId: int):
	for btn in _btns:
		if is_instance_valid(btn) and btn.getItemId() == itemId:
			return btn
	return null


func _getSelectedRewardButton():
	for btn in _btns:
		if is_instance_valid(btn) and btn.getIndex() == _index:
			return btn
	return _btns[_index] if _index >= 0 and _index < _btns.size() else null


func _syncSelectedRewardInfo(button = null) -> void:
	if button == null:
		button = _getSelectedRewardButton()
	if not button:
		return
	if _txtRewardAmount:
		Event36Ui.setText(_txtRewardAmount, MeowUtils.formatNumber(ceilf(button.getItemAmount()), 4, true))
	if _imgReward:
		UIUtils.loadTexture(_imgReward, _getSelectedRewardImage(button.getItemId()))


static func _getSelectedRewardImage(itemId: int) -> String:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			return "event36_reward_gold.png"
		ItemConstants.ITEM_ID.GEM:
			return "event36_reward_diamond.png"
		ItemConstants.ITEM_ID.MEDAL:
			return "event36_reward_shell.png"
	return ItemUtils.getItemImageSmall(itemId)


## Cocos world position of the collect target (the big reward image, else the resource's row)
func getCollectTargetWorldPosition(itemId: int):
	var target: Control = _imgReward
	if not is_instance_valid(target):
		var button = getBtnByItemId(itemId)
		if button == null:
			button = _getSelectedRewardButton()
		if not button:
			return null
		target = button.getImgReward() if button.getImgReward() else button
	return GameUtils.getWorldPosition(target)


func _clearBtns() -> void:
	for btn in _btns:
		if is_instance_valid(btn):
			btn.get_parent().remove_child(btn)
			btn.queue_free()
	_btns = []


func _doLayout() -> void:
	var count := _btns.size()
	if count < 1:
		return
	var centerX := _getLayoutSelectCenterX()
	var centerY := _layout.size.y * CENTER_Y_PERCENT
	var firstY := centerY + REWARD_GAP * (count - 1) * 0.5
	for i in count:
		EventUiUtils.setPos(_btns[i], Vector2(centerX, firstY - REWARD_GAP * i))


## the Cocos x of _layoutSelect's centre
func _getLayoutSelectCenterX() -> float:
	if not _layoutSelect:
		return _layout.size.x * 0.5
	return _layoutSelect.position.x + _layoutSelect.size.x * absf(_layoutSelect.scale.x) * 0.5

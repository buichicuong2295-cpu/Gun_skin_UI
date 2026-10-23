## Event36Chest — ported from src/game/event/event36/view/Event36Chest.js (Event36ChestBehavior + Event36ChestNormal
## (layout Ccs.Event36ChestNormal) + Event36ChestFinal (layout Ccs.Event36ChestFinal)): one tier of the tier track,
## its number, its rewards (the pouch value in the selected resource + item rewards), state lock / pass / current.
## Zero-size node, origin = the Cocos position of the chest.
class_name Event36Chest
extends BaseNode

const STATE_LOCK := "lock"
const STATE_PASS := "pass"
const STATE_CURRENT := "current"
const PASS_BOX_OPACITY := 204
const NORMAL_SCALE := 1.0
const CURRENT_NORMAL_SCALE := 1.1
const IMG_BOX_NORMAL := "event36_icon_milestone_normal.png"
const IMG_BOX_CURRENT := "event36_icon_milestone_highlight.png"
const IMG_NUMBER_BOX_NORMAL := "event36_icon_milestone_normal_small.png"
const IMG_NUMBER_BOX_CURRENT := "event36_icon_milestone_highlight_small.png"
const MAX_REWARD_COLUMN := 1
const REWARD_TEXT_COLOR := Color("#FFFF00")
const REWARD_OUTLINE_COLOR := Color("#562F1F")
const REWARD_TEXT_SIZE_NORMAL := 22
const REWARD_TEXT_SIZE_FINAL := 29
const REWARD_LAYOUT_DY_NORMAL := 22.0
const REWARD_LAYOUT_DY_FINAL := 29.0
const IMG_CHEST_FIRST_HALF := "event36_chest_1.png"
const IMG_CHEST_SECOND_HALF := "event36_chest_2.png"

var _tierData: Event36TierData = null
var _rewardUis: Array = []  # TextWithIcon[]
var _isFinalChest := false

var _imgBox: Control
var _imgChest: Control
var _imgNumberBox: Control
var _txtIndex: Label
var _imgLock: Control
var _imgRewardBox: Control
var _imgCheck: Control
var _imgHighLight: Control


## Event36ChestNormal.create()
static func createNormal() -> Event36Chest:
	var c := Event36Chest.new()
	c.syncAllChild(Ccs.Event36ChestNormal)
	c.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(c._rootNode)
	c._bind()
	return c


## the Event36ChestFinal nested in Event36TierMilestones
static func adoptFinal(placeholder: Control) -> Event36Chest:
	var c := Event36Chest.new()
	EventUiUtils.adopt(c, placeholder)
	c._isFinalChest = true
	c._bind()
	return c


func _bind() -> void:
	_imgBox = _nodes.get("_imgBox")
	_imgChest = _nodes.get("_imgChest")
	_imgNumberBox = _nodes.get("_imgNumberBox")
	_txtIndex = _nodes.get("_txtIndex")
	_imgLock = _nodes.get("_imgLock")
	_imgRewardBox = _nodes.get("_imgRewardBox")
	_imgCheck = _nodes.get("_imgCheck")
	_imgHighLight = _nodes.get("_imgHighLight")
	if not _imgHighLight:
		_imgHighLight = _nodes.get("_imgHightLight")


func getTierData() -> Event36TierData:
	return _tierData


func setData(tierData: Event36TierData, eventData: Event36Data = null, normalTierList: Array = []) -> void:
	_tierData = tierData
	if _txtIndex and tierData:
		_txtIndex.text = str(tierData.getTierIndex() + 1)
	_applyChestTexture(normalTierList)
	_syncRewardUi(eventData)


func setState(state: String) -> void:
	var isLock := state == STATE_LOCK
	var isPass := state == STATE_PASS
	var isCurrent := state == STATE_CURRENT
	_setVisible(_imgBox, true)
	_setVisible(_imgLock, isLock)
	_setVisible(_imgRewardBox, isLock or isCurrent)
	_setVisible(_imgCheck, isPass or isCurrent)
	_setVisible(_imgHighLight, isCurrent)
	_setVisible(_imgChest, true)
	if _imgBox:
		_imgBox.modulate.a = (PASS_BOX_OPACITY if isPass else 255) / 255.0
	_syncCurrentTextures(isCurrent)
	_syncCurrentScale(isCurrent)
	if _imgBox:
		Event36Ui.setAllChildGray(_imgBox, isLock and not _isFinalChest)


func setStateByCurrentTier(currentTier: int) -> void:
	if not _tierData:
		return
	var tierIndex := _tierData.getTierIndex()
	if tierIndex > currentTier:
		setState(STATE_LOCK)
	elif tierIndex < currentTier:
		setState(STATE_PASS)
	else:
		setState(STATE_CURRENT)


func _syncRewardUi(eventData: Event36Data = null) -> void:
	if not _imgRewardBox:
		return
	for c in _imgRewardBox.get_children():
		c.queue_free()
	_rewardUis = []
	if not _tierData:
		return
	for reward in _createRewards(eventData):
		if reward["amount"] <= 0:
			continue
		var t := _createRewardUi(reward["itemId"], reward["amount"])
		_rewardUis.append(t)
		_imgRewardBox.add_child(t)
	var center := _imgRewardBox.size * 0.5
	var dy := REWARD_LAYOUT_DY_FINAL if _isFinalChest else REWARD_LAYOUT_DY_NORMAL
	EventUiUtils.layoutGrid(_rewardUis, center, 0, dy, MAX_REWARD_COLUMN)


## [{itemId, amount}]: the pouch value in the selected resource, then the item rewards
func _createRewards(eventData: Event36Data = null) -> Array:
	var rewards := []
	if eventData == null:
		eventData = Event36Manager.getInstance().getData()
	var selectedResourceItemId := eventData.getSelectedResourceItemId() if eventData else 0
	var pouchValueGold := _tierData.getPouchValueGoldOnReach()
	var displayAmount := eventData.getDisplayAmountByPouchGold(pouchValueGold, selectedResourceItemId) if eventData \
		else pouchValueGold
	if selectedResourceItemId != 0 and displayAmount > 0:
		rewards.append({"itemId": selectedResourceItemId, "amount": displayAmount})
	for g in _tierData.getItemRewards():
		if g:
			rewards.append({"itemId": g.getID(), "amount": g.getAmount()})
	return rewards


func _createRewardUi(itemId: int, amount: float) -> TextWithIcon:
	var text := MeowUtils.formatNumber(ceilf(amount), 6, true)
	var fontSize := REWARD_TEXT_SIZE_FINAL if _isFinalChest else REWARD_TEXT_SIZE_NORMAL
	var t := TextWithIcon.create(text, Utility.getDefaultFont(), fontSize, ItemUtils.getItemImage(itemId))
	t.setColor(REWARD_TEXT_COLOR)
	t.enableOutline(REWARD_OUTLINE_COLOR, 2)
	t.fitIconHeight()
	return t


func _applyChestTexture(normalTierList: Array) -> void:
	if _isFinalChest:
		return
	applyNormalChestTexture(_imgChest, _tierData, normalTierList)


func _syncCurrentTextures(isCurrent: bool) -> void:
	if _isFinalChest:
		return
	_setImageTexture(_imgBox, IMG_BOX_CURRENT if isCurrent else IMG_BOX_NORMAL)
	_setImageTexture(_imgNumberBox, IMG_NUMBER_BOX_CURRENT if isCurrent else IMG_NUMBER_BOX_NORMAL)


static func _setImageTexture(image: Control, texture: String) -> void:
	if is_instance_valid(image):
		UIUtils.loadTexture(image, texture)


func _syncCurrentScale(isCurrent: bool) -> void:
	if _isFinalChest:
		return
	var s := CURRENT_NORMAL_SCALE if isCurrent else NORMAL_SCALE
	scale = Vector2(s, s)


static func _setVisible(node: CanvasItem, v: bool) -> void:
	if is_instance_valid(node):
		node.visible = v


static func applyNormalChestTexture(image: Control, tierData: Event36TierData, normalTierList: Array) -> void:
	var texture := getNormalChestTexture(tierData, normalTierList)
	if not is_instance_valid(image) or texture == "":
		return
	UIUtils.loadTexture(image, texture)


## the first half of the normal tiers use chest 1, the others chest 2 ("" when the tier is not in the list)
static func getNormalChestTexture(tierData: Event36TierData, normalTierList: Array) -> String:
	if not tierData:
		return ""
	var list := sortTierList(normalTierList)
	var tierIndex := tierData.getTierIndex()
	for i in list.size():
		if list[i].getTierIndex() != tierIndex:
			continue
		return IMG_CHEST_FIRST_HALF if i < ceili(list.size() * 0.5) else IMG_CHEST_SECOND_HALF
	return ""


## Event36ChestBehavior._sortTierList
static func sortTierList(tierList) -> Array:
	var list := []
	for t in (tierList if tierList is Array else []):
		if t:
			list.append(t)
	list.sort_custom(func(a, b): return a.getTierIndex() < b.getTierIndex())
	return list

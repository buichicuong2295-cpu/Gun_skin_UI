## Event36CurrentTier — ported from src/game/event/event36/view/Event36CurrentTier.js (+ Event36RewardText)
## (layout Ccs.Event36CurrentTier): the chest of the tier the ship is at. Shows the next tier's pouch value (in the
## selected resource) and safe rate, opens (spine "open", bomb skin on a bust) on each dive response, plays the
## "idle_search" reveal and the search board when the mine detector revealed the next tier.
## Events: ChestOpenEarnScoreReady (the open animation is done or 1.2 s), ChestOpenFinished (1 s later).
class_name Event36CurrentTier
extends BaseNode

const REWARD_FONT_SIZE := 30
const REWARD_MAX_CHAR := 7
const REWARD_ICON_SCALE := 0.7
const REWARD_TEXT_DX := 0.0
const REWARD_TEXT_COLOR := Color("#FFFF00")
const REWARD_OUTLINE_COLOR := Color("#562F1F")
const REWARD_OUTLINE_SIZE := 2
const SAFE_TEXT_COLOR := Color("#FFFFFF")
const SAFE_OUTLINE_COLOR := Color("#000000")
const SAFE_OUTLINE_HTML_COLOR := "#000000"
const SAFE_OUTLINE_SIZE := 1
const SAFE_RATE_COLOR_GREEN := "#6CF85F"
const SAFE_RATE_COLOR_YELLOW := "#FFFF00"
const SAFE_RATE_COLOR_RED := "#FF3333"
const DEFAULT_CHEST_TYPE := 3
const CHEST_TYPE_FIRST_HALF := 1
const CHEST_TYPE_SECOND_HALF := 2
const SPINE_ANIM_IDLE := "idle"
const SPINE_ANIM_OPEN := "open"
const SPINE_ANIM_IDLE_SEARCH := "idle_search"
const SPINE_OPEN_EARN_SCORE_FALLBACK_DELAY := 1.2
const SPINE_OPEN_TO_IDLE_DELAY := 1.0
const SPINE_IDLE_SEARCH_FALLBACK_DELAY := 3.0
const SEARCH_FADE_START_DELAY := 2.55
const SEARCH_FADE_DURATION := 0.25
const SPINE_ITEM_GOLD := "gold"
const SPINE_ITEM_DIAMOND := "diamond"
const SPINE_ITEM_SHELL := "shell"
const SPINE_ITEM_BOMB := "bomb"
const RevealedNextTier := {NONE = 0, SAFE = 1, TRAP = 2}

var _tierData: Event36TierData = null
var _normalTierList: Array = []
var _eventData: Event36Data = null
var _txtRewardAmount: RewardText = null
var _lastDiveResponseSerial = null  # int or null
var _lastMineDetectorResponseSerial = null
var _lastChestSkin := ""
var _lastSearchSkin := ""
var _chestOpenToken := 0
var _chestOpenEarnScoreReadyToken := 0
var _searchAnimToken := 0
var _isChestOpening := false
var _isSearchAnimating := false
var _searchTween: Tween = null

var _imgBase: Control
var _imgRewardBox: Control
var _imgItem: Control
var _txtItemAmount: Control
var _txtSafe: Node  # HtmlText
var _spineChest: EventSpine = null
var _spineSearch: EventSpine = null


static func adoptFrom(placeholder: Control) -> Event36CurrentTier:
	var c := Event36CurrentTier.new()
	EventUiUtils.adopt(c, placeholder)
	c._bind()
	return c


static func create() -> Event36CurrentTier:
	var c := Event36CurrentTier.new()
	c.syncAllChild(Ccs.Event36CurrentTier)
	c.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(c._rootNode)
	c._bind()
	return c


func _bind() -> void:
	_imgBase = _nodes.get("_imgBase")
	_imgRewardBox = _nodes.get("_imgRewardBox")
	_imgItem = _nodes.get("_imgItem")
	_txtItemAmount = _nodes.get("_txtItemAmount")
	_txtSafe = Event36Ui.asHtml(_nodes.get("_txtSafe"))
	var holderChest: Control = _nodes.get("_spineChest")
	if holderChest:
		_spineChest = EventSpine.attach(holderChest, Res.spine_event36_chest, SPINE_ANIM_IDLE, true)
	var holderSearch: Control = _nodes.get("_spineSearch")
	if holderSearch:
		_spineSearch = EventSpine.attach(holderSearch, Res.spine_event36_search_board, SPINE_ANIM_IDLE, true)
	_init_()


func _init_() -> void:
	_setVisible(_spineSearch, false)
	_setVisible(_imgItem, false)
	_setVisible(_txtItemAmount, false)
	_syncChestIdle()


func setData(tierData: Event36TierData, normalTierList: Array = [], eventData: Event36Data = null) -> void:
	_tierData = tierData
	_normalTierList = normalTierList
	_eventData = eventData if eventData else _getEventData()
	_syncChest()
	_syncRewardUi()
	_syncSafeText()
	_syncSearchUi()


func _data() -> Event36Data:
	return _eventData if _eventData else _getEventData()


func _syncChest() -> void:
	var serial := _data().getLastDiveResponseSerial()
	var shouldOpen: bool = _lastDiveResponseSerial != null and serial > _lastDiveResponseSerial
	_lastDiveResponseSerial = serial
	if shouldOpen:
		_playChestOpen()
		return
	if _isChestOpening or _isSearchAnimating:
		return
	_syncChestIdle()


func playDiveResponseOpen(serial: int, eventData: Event36Data = null, tierData: Event36TierData = null,
		normalTierList: Array = []) -> void:
	if eventData:
		_eventData = eventData
	if tierData:
		_tierData = tierData
		_normalTierList = normalTierList
		_syncRewardUi()
		_syncSafeText()
		_syncSearchUi()
	_lastDiveResponseSerial = serial
	_playChestOpen()


func _syncChestIdle() -> void:
	_isChestOpening = false
	_isSearchAnimating = false
	_chestOpenToken += 1
	_searchAnimToken += 1
	if _spineChest:
		_spineChest.setCompleteListener(Callable())
	_setChestSkin(_getChestSkin(false))
	_setChestAnimation(SPINE_ANIM_IDLE, true)


func _after(delay: float, fn: Callable) -> void:
	if not is_inside_tree():
		return
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_callback(fn)


func _playChestOpen() -> void:
	if not _spineChest:
		return
	_isChestOpening = true
	_chestOpenToken += 1
	var token := _chestOpenToken
	_spineChest.setCompleteListener(func(animName: String):
		if token != _chestOpenToken:
			return
		if animName != "" and animName != SPINE_ANIM_OPEN:
			return
		_dispatchChestOpenEarnScoreReadyOnce(token)
		_after(SPINE_OPEN_TO_IDLE_DELAY, func():
			if token != _chestOpenToken:
				return
			_syncChestIdle()
			_dispatchChestOpenFinished()))
	_setChestSkin(_getChestSkin(true))
	_setChestAnimation(SPINE_ANIM_OPEN, false)
	_after(SPINE_OPEN_EARN_SCORE_FALLBACK_DELAY, func(): _dispatchChestOpenEarnScoreReadyOnce(token))


func _dispatchChestOpenFinished() -> void:
	EventBus.dispatchCustomEvent(Event36Constants.Event.ChestOpenFinished, {"serial": _lastDiveResponseSerial})


func _dispatchChestOpenEarnScoreReady() -> void:
	EventBus.dispatchCustomEvent(Event36Constants.Event.ChestOpenEarnScoreReady, {"serial": _lastDiveResponseSerial})


func _dispatchChestOpenEarnScoreReadyOnce(token: int) -> void:
	if token != _chestOpenToken or token == _chestOpenEarnScoreReadyToken:
		return
	_chestOpenEarnScoreReadyToken = token
	_dispatchChestOpenEarnScoreReady()


## Cocos world position of the chest (collect animation start)
func getChestCollectWorldPosition():
	return GameUtils.getWorldPosition(_spineChest) if _spineChest else null


func getChestCollectTargetWorldPosition(itemId: int):
	if itemId != ItemConstants.ITEM_ID.GOLD:
		return null
	var popup = _getClaimGiftDelegate()
	var target = null
	if popup:
		target = popup.getInventoryClaimGiftNode() if popup.has_method("getInventoryClaimGiftNode") else popup.get("_btnInventory")
	return GameUtils.getWorldPosition(target) if is_instance_valid(target) else null


func _getClaimGiftDelegate() -> Node:
	var node := get_parent()
	while node:
		if node.has_method("getNodeClaimGift"):
			return node
		node = node.get_parent()
	return null


func _getChestSkin(isOpening: bool) -> String:
	return str(_getChestType()) + "_" + _getChestItemSkin(isOpening)


func _getChestType() -> int:
	var tierData := _getDisplayTierData()
	var tierList := Event36Chest.sortTierList(_normalTierList)
	if not tierData or tierList.size() < 1:
		return DEFAULT_CHEST_TYPE
	var tierIndex := tierData.getTierIndex()
	for i in tierList.size():
		if tierList[i].getTierIndex() != tierIndex:
			continue
		return CHEST_TYPE_FIRST_HALF if i < ceili(tierList.size() * 0.5) else CHEST_TYPE_SECOND_HALF
	return DEFAULT_CHEST_TYPE


func _getChestItemSkin(isOpening: bool) -> String:
	var data := _data()
	if isOpening and Event36Constants.isBombDiveOutcome(data.getLastDiveOutcome()):
		return SPINE_ITEM_BOMB
	return getSpineItemSkin(data.getSelectedResourceItemId())


func _setChestSkin(skin: String) -> void:
	if not _spineChest or skin == "" or _lastChestSkin == skin:
		return
	_spineChest.setSkin(skin)
	_setToSetupPose(_spineChest)
	_lastChestSkin = skin


static func _setToSetupPose(spine: EventSpine) -> void:
	if spine and spine.getSprite():
		spine.getSprite().get_skeleton().set_to_setup_pose()


func _setChestAnimation(anim: String, loop: bool) -> void:
	if _spineChest:
		_spineChest.setAnimation(0, anim, loop)


func _syncRewardUi() -> void:
	var tierData := _getDisplayTierData()
	if not _imgRewardBox or not tierData:
		return
	var data := _data()
	var itemId := data.getSelectedResourceItemId()
	var amount := ceilf(data.getDisplayAmountByPouchGold(tierData.getPouchValueGoldOnReach(), itemId))
	if not _txtRewardAmount:
		_txtRewardAmount = _createRewardText(itemId, amount)
		_imgRewardBox.add_child(_txtRewardAmount)
	_txtRewardAmount.setIcon(ItemUtils.getItemImageSmall(itemId))
	_txtRewardAmount.setString(MeowUtils.formatNumber(amount, REWARD_MAX_CHAR, true))
	EventUiUtils.setPos(_txtRewardAmount, Vector2(_imgRewardBox.size.x * 0.5, _imgRewardBox.size.y * 0.4))


func _createRewardText(itemId: int, amount: float) -> RewardText:
	var t := RewardText.create(MeowUtils.formatNumber(amount, REWARD_MAX_CHAR, true), ItemUtils.getItemImageSmall(itemId))
	t.setTextColor(REWARD_TEXT_COLOR)
	t.enableOutline(REWARD_OUTLINE_COLOR, REWARD_OUTLINE_SIZE)
	t.setIconScale(REWARD_ICON_SCALE)
	t.setDx(REWARD_TEXT_DX)
	return t


func _syncSafeText() -> void:
	var tierData := _getDisplayTierData()
	if not tierData or not _txtSafe:
		return
	var rateText := _createSafeRateText(tierData.getSafePercent())
	if _txtSafe.has_method("setDefaultFontColor"):
		_txtSafe.setDefaultFontColor(SAFE_TEXT_COLOR)
		_txtSafe.setDefaultOutline(SAFE_OUTLINE_COLOR, SAFE_OUTLINE_SIZE)
	Event36Ui.setText(_txtSafe, Localization.text("txt_event36_rate").replace("{rate}", rateText))


func _getDisplayTierData() -> Event36TierData:
	var next := _getNextTierData()
	return next if next else _tierData


func _getNextTierData() -> Event36TierData:
	if not _tierData:
		return null
	var nextTierIndex := _tierData.getIndex() + 1
	var tierData := Event36Tool._getTierDataFromList(nextTierIndex, _normalTierList)
	if tierData:
		return tierData
	var data := _data()
	if not data:
		return null
	var currentDive := data.getCurrentDive()
	if currentDive:
		tierData = data.getTierRewardInfoForDive(currentDive, nextTierIndex)
		if tierData:
			return tierData
	return data.getTierInfoByIndex(nextTierIndex)


func _syncSearchUi() -> void:
	var revealedNextTier := _getRevealedNextTier()
	var v := revealedNextTier != RevealedNextTier.NONE
	_setVisible(_txtItemAmount, false)
	if not v or not _spineSearch:
		_hideSearchUi()
		_lastMineDetectorResponseSerial = _getMineDetectorResponseSerial()
		return
	_setSearchSkin(_getSearchSkin(revealedNextTier))
	var serial := _getMineDetectorResponseSerial()
	var shouldAnimate: bool = not _isChestOpening and (serial > 0 if _lastMineDetectorResponseSerial == null
		else serial > _lastMineDetectorResponseSerial)
	_lastMineDetectorResponseSerial = serial
	if shouldAnimate:
		_playSearchRevealAnimation()
		return
	if not _isSearchAnimating:
		_showSearchUi()


func _getMineDetectorResponseSerial() -> int:
	var data := _data()
	return data.getLastMineDetectorResponseSerial() if data else 0


func hideSearchImmediately() -> void:
	_isSearchAnimating = false
	_searchAnimToken += 1
	_hideSearchUi()


func _playSearchRevealAnimation() -> void:
	if not _spineChest:
		_fadeInSearchUi()
		return
	_isSearchAnimating = true
	_prepareSearchUiFadeIn()
	_searchAnimToken += 1
	var token := _searchAnimToken
	_spineChest.setCompleteListener(func(animName: String):
		if token != _searchAnimToken:
			return
		if animName != "" and animName != SPINE_ANIM_IDLE_SEARCH:
			return
		_finishSearchRevealAnimation(token))
	_setChestSkin(_getChestSkin(false))
	_setChestAnimation(SPINE_ANIM_IDLE_SEARCH, false)
	_runSearchUiFadeIn(token)
	_after(SPINE_IDLE_SEARCH_FALLBACK_DELAY, func(): _finishSearchRevealAnimation(token))


func _finishSearchRevealAnimation(token: int) -> void:
	if token != _searchAnimToken:
		return
	_isSearchAnimating = false
	if _spineChest:
		_spineChest.setCompleteListener(Callable())
	_setChestAnimation(SPINE_ANIM_IDLE, true)
	if _isSearchUiInvisible():
		_fadeInSearchUi()
	_searchAnimToken += 1


func _showSearchUi() -> void:
	_setSearchUiOpacity(1)
	_setSearchUiVisible(true)


func _stopSearchActions() -> void:
	if _searchTween:
		_searchTween.kill()
		_searchTween = null


func _prepareSearchUiFadeIn() -> void:
	_stopSearchActions()
	_setSearchUiVisible(true)
	_setSearchUiOpacity(0)


func _runSearchUiFadeIn(token: int) -> void:
	if not _spineSearch or not is_inside_tree():
		_showSearchUi()
		return
	_stopSearchActions()
	_searchTween = _spineSearch.create_tween()
	_searchTween.tween_interval(SEARCH_FADE_START_DELAY)
	_searchTween.tween_callback(func():
		if token == _searchAnimToken:
			_fadeInSearchUi())


func _fadeInSearchUi() -> void:
	if not _spineSearch or not is_inside_tree():
		_showSearchUi()
		return
	_stopSearchActions()
	_setSearchUiVisible(true)
	_setSearchUiOpacity(0)
	_searchTween = _spineSearch.create_tween()
	_searchTween.tween_property(_spineSearch, "modulate:a", 1.0, SEARCH_FADE_DURATION)
	_searchTween.tween_callback(_showSearchUi)


func _isSearchUiInvisible() -> bool:
	return not _spineSearch or _spineSearch.modulate.a < 1


func _hideSearchUi() -> void:
	_stopSearchActions()
	_setSearchUiOpacity(1)
	_setSearchUiVisible(false)


func _setSearchUiVisible(v: bool) -> void:
	_setVisible(_spineSearch, v)


func _setSearchUiOpacity(a: float) -> void:
	if _spineSearch:
		_spineSearch.modulate.a = a


func _getRevealedNextTier() -> int:
	var data := _data()
	var tools := data.getTools() if data else null
	return tools.getRevealedNextTier() if tools else RevealedNextTier.NONE


func _getSearchSkin(revealedNextTier: int) -> String:
	if revealedNextTier == RevealedNextTier.TRAP:
		return SPINE_ITEM_BOMB
	return getSpineItemSkin(_data().getSelectedResourceItemId())


func _setSearchSkin(skin: String) -> void:
	if not _spineSearch or skin == "" or _lastSearchSkin == skin:
		return
	_spineSearch.setSkin(skin)
	_setToSetupPose(_spineSearch)
	_spineSearch.setAnimation(0, SPINE_ANIM_IDLE, true)
	_lastSearchSkin = skin


static func _getEventData() -> Event36Data:
	return Event36Manager.getInstance().getData()


static func _setVisible(node: CanvasItem, v: bool) -> void:
	if is_instance_valid(node):
		node.visible = v


static func _createSafeRateText(safePercent: float) -> String:
	return Event36Ui.htmlFont(str(int(safePercent)) + "%", _getSafeRateColor(safePercent), SAFE_OUTLINE_HTML_COLOR,
		SAFE_OUTLINE_SIZE)


static func _getSafeRateColor(safePercent: float) -> String:
	if safePercent >= 80:
		return SAFE_RATE_COLOR_GREEN
	if safePercent >= 50:
		return SAFE_RATE_COLOR_YELLOW
	return SAFE_RATE_COLOR_RED


static func getSpineItemSkin(itemId: int) -> String:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			return SPINE_ITEM_GOLD
		ItemConstants.ITEM_ID.GEM:
			return SPINE_ITEM_DIAMOND
		ItemConstants.ITEM_ID.MEDAL:
			return SPINE_ITEM_SHELL
	return SPINE_ITEM_GOLD


## Event36RewardText: "+" then a TextWithIconFirst (icon, amount), centred on the origin
class RewardText extends Control:
	var _txtPlus: Label
	var _txtReward: TextWithIcon
	var _dx := 0.0

	static func create(text: String, icon: String) -> RewardText:
		var r := RewardText.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r._txtPlus = Utility.createText("+", REWARD_FONT_SIZE)
		r.add_child(r._txtPlus)
		r._txtReward = TextWithIcon.createIconFirst(text, icon, REWARD_FONT_SIZE, Utility.getDefaultFont())
		r.add_child(r._txtReward)
		r._layout()
		return r

	func setIcon(file: String) -> void:
		_txtReward.setIcon(file)
		_layout()

	func setString(s: String) -> void:
		_txtReward.setString(s)
		_layout()

	func setTextColor(c: Color) -> void:
		Utility.setTextColor(_txtPlus, c)
		_txtReward.setColor(c)

	func enableOutline(c: Color, sz: int) -> void:
		Utility.setOutline(_txtPlus, c, sz)
		_txtReward.enableOutline(c, sz)
		_layout()

	func setIconScale(s: float) -> void:
		_txtReward.setIconScale(s)
		_layout()

	func setDx(dx: float) -> void:
		_dx = dx
		_txtReward.setDx(dx)
		_layout()

	func _layout() -> void:
		_txtPlus.size = _txtPlus.get_minimum_size()
		var plusWidth := _txtPlus.size.x
		var rewardWidth := _txtReward.getWidth()
		var totalWidth := plusWidth + _dx + rewardWidth
		_txtPlus.position = Vector2(-totalWidth * 0.5, 0) - Vector2(0, _txtPlus.size.y * 0.5)
		_txtReward.position = Vector2(totalWidth * 0.5 - rewardWidth * 0.5, 0)

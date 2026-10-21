## Event27Layer — ported from src/game/event/event27/view/Event27Scene.js (Event27Scene / Event27Layer, layout
## Event27Layer of the event theme) (+ ItemHintDelegate): the event screen (ScreenMgr EVENT_27). The character
## walks over the bubble grid (one bubble per spent token), each bubble drops its gifts (gold -> the gold bar, chest
## pieces -> their chest, sub tokens -> the grand prize), full chests pay out, then the reward layer.
## Quick turn (all tokens): the theme animation, then the rewards.
## TODO(GĐ3): shop (gold / token bars), inventory UI.
class_name Event27Layer
extends BaseNode

const Z_ORDER_ITEM_HINT := 200
const CHEST_PRIORITY := [21904, 21902, 21903, 21901, 21905]

var _chests: Array = []  # Event27Views.Chest[]
var _bubbles: Array = []  # Event27Views.Bubble[]
var _buttons: Array = []  # Event27Views.ButtonTurn[]
var _curGold: float = 0
var _desGold: float = 0
var _token: float = 0
var _cntClaimBubble := 0
var _collectItems: Array = []
var _rewards: Array = []  # ItemGiftData[]
var _results: Array = []
var _currentIndex := 0
var _uis: Array = []
var _hintDelegate: ItemHintDelegate = null
var _chestList: ScrollList = null

var _pnlBubbles: Control
var _grandPrize: Event27Views.GrandPrize
var _character: Event27Views.Character
var _layoutHud: Control
var _hightLightLayer: Control
var _btnInventory: Control
var _imgToken: Control
var _imgGold: Control
var _imgGoldBgr: Control
var _layoutQuickTurn: Control
var _layoutNormalTurn: Control
var _layoutExit: Control


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Event27Manager.getInstance().layout("Event27Layer"))
	_pnlBubbles = ui("_pnlBubbles")
	_grandPrize = Event27Views.GrandPrize.adoptFrom(ui("_grandPrize"))
	_character = Event27Views.Character.adoptFrom(ui("_character"))
	_layoutHud = ui("_layoutHud")
	_hightLightLayer = ui("_hightLightLayer")
	_btnInventory = ui("_btnInventory")
	_imgToken = ui("_imgToken")
	_imgGold = ui("_imgGold")
	_imgGoldBgr = ui("_imgGoldBgr")
	_layoutQuickTurn = ui("_layoutQuickTurn")
	_layoutNormalTurn = ui("_layoutNormalTurn")
	_layoutExit = ui("_layoutExit")
	_hintDelegate = ItemHintDelegate.new(self, Z_ORDER_ITEM_HINT)
	var bgr: TextureRect = ui("_bgr")
	bgr.texture = ResMgr.getTexture(Event27Manager.getInstance().getBackground())  # LOCAL_TEXTURE
	bgr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # adjustExpansionBackground
	_initZOrder()
	GameUtils.initPressableWidget(_layoutExit, _onBtnExitClicked)
	GameUtils.initPressableWidget(_layoutQuickTurn, _onLayoutQuickTurnPressed)
	for n in [_imgGoldBgr, ui("_imgTokenBgr")]:
		GameUtils.initPressableWidget(n, showShop)


func _initZOrder() -> void:
	EventUiUtils.setLocalZOrder(ui("_bgr"), -1)
	for n in [_pnlBubbles, _grandPrize, _character, _hightLightLayer]:
		EventUiUtils.setLocalZOrder(n, 0)
	EventUiUtils.setLocalZOrder(_layoutHud, 2)
	_uis = [_pnlBubbles, _grandPrize, _character, _layoutHud]


func _ready() -> void:
	Sound.playMusic(SoundEffects.soundMusic_bgm_atw, true)  # Sound.setBGMVolume(0.25): TODO
	Event27Manager.getInstance().setScene(self)
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_d = null): _onProfileUpdated())
	EventBus.addListenerToNode(self, CustomEvent.EARN_TOKEN_EVENT_LAYER, func(_d = null): onEarnToken())
	_initChestList()
	_syncData.call_deferred()


func _exit_tree() -> void:
	Sound.stopMusic()
	if Event27Manager.getInstance().getScene() == self:
		Event27Manager.getInstance().setScene(null)


func _initChestList() -> void:
	var holder: Control = ui("_listViewReward")
	_chestList = ScrollList.new()
	_chestList.separation = 0
	holder.add_child(_chestList)
	_chestList.position = Vector2.ZERO
	_chestList.size = holder.size


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnHelp"):
		showTutorial()
	elif sender == ui("_btnExit"):
		_onBtnExitClicked()
	elif sender == _btnInventory and LobbyModule.getInstance().has_method("showInventoryUI"):
		LobbyModule.getInstance().call("showInventoryUI")


func _onLayoutQuickTurnPressed() -> void:
	Event27Manager.getInstance().getNetwork().sendTurnRequest(-1)


func _onProfileUpdated() -> void:
	setGold(float(LobbyModule.getInstance().getMyUserInfo().get("gold", 0)))
	setToken(Event27Manager.getInstance().getData().getToken())


func onEarnToken() -> void:
	_onProfileUpdated()


func _onBtnExitClicked() -> void:
	ScreenMgr.goToLobby()


func showShop() -> void:
	PopupManager.showPopupUnavailable()  # TODO(GĐ3): ShopModule.openShop(SHOP_GOLD)


func checkTutorial() -> void:
	var m := Event27Manager.getInstance()
	if m.hasTutorial():
		m.markTutorial()
		showTutorial()


func showTutorial() -> void:
	if _layoutHud.get_node_or_null("tutorialPopup"):
		return
	var t := Event27Views.TutorialPopup.new()
	t.name = "tutorialPopup"
	_layoutHud.add_child(t)
	t.show_popup()


func getBubbles() -> Array:
	return _bubbles


func getCharacter() -> Event27Views.Character:
	return _character


func getCurrentBubble():
	return _bubbles[_currentIndex] if _currentIndex < _bubbles.size() else null


func showItemHintAtNode(itemId: int, autoHide: float, node: CanvasItem, offsetY: float = 0) -> void:
	_hintDelegate.showItemHintAtNode(itemId, autoHide, node, offsetY)


# ──────────────────────── sync ────────────────────────

func _syncData() -> void:
	var data := Event27Manager.getInstance().getData()
	setGold(float(LobbyModule.getInstance().getMyUserInfo().get("gold", 0)))
	setToken(data.getToken())
	syncGrandPrize(data.getGrandPrize())
	if data.getMap():
		syncBubbles(data.getMap().getBubbles())
	syncChests(data.getChests())
	syncButtons(data.getButtons())
	setCharacter(data.getCharacter())


func _syncDataWhenQuickTurn() -> void:
	var data := Event27Manager.getInstance().getData()
	syncGrandPrize(data.getGrandPrize())
	var chests := sortChests(data.getChests())
	for i in mini(_chests.size(), chests.size()):
		_chests[i].setInfo(chests[i])
	var bubbles := data.getMap().getBubbles() if data.getMap() else []
	for i in mini(_bubbles.size(), bubbles.size()):
		_bubbles[i].setInfo(bubbles[i])
	setCharacter(data.getCharacter())


func syncBubbles(bubbles: Array) -> void:
	if bubbles.is_empty():
		return
	var mapData := Event27Manager.getInstance().getData().getMap()
	var nRow := mapData.getRow() if mapData else 1
	var nCol := mapData.getColumn() if mapData else 1
	var w := _pnlBubbles.size.x / nCol
	var h := _pnlBubbles.size.y / nRow
	for b in _bubbles:
		if is_instance_valid(b):
			b.queue_free()
	_bubbles = []
	for i in bubbles.size():
		var bubble := Event27Views.Bubble.create()
		_pnlBubbles.add_child(bubble)
		EventUiUtils.setPos(bubble, Vector2((i % nCol + 0.5) * w, (i / nCol + 0.5) * h))
		bubble.scale = Vector2(1.2, 1.2)
		bubble.setInfo(bubbles[i])
		_bubbles.append(bubble)


func syncChests(chests: Array) -> void:
	chests = sortChests(chests)
	if chests.is_empty():
		return
	_chests = []
	_chestList.clear_items()
	var width: float = (ui("_listViewReward") as Control).size.x
	for c in chests:
		var chest := Event27Views.Chest.create()
		chest.setInfo(c)
		chest.setWidth(width)
		var cell := Control.new()
		cell.custom_minimum_size = chest.getCellSize()
		cell.size = cell.custom_minimum_size
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.add_child(chest)
		chest.position = Vector2(width * 0.5, cell.size.y)  # the container sits on the row's bottom centre
		_chestList.add_item(cell)
		_chests.append(chest)


## (the JS comparator returns a boolean, which sorts by the priority list as intended)
func sortChests(chests: Array) -> Array:
	chests.sort_custom(func(a, b): return CHEST_PRIORITY.find(a.getChestId()) < CHEST_PRIORITY.find(b.getChestId()))
	return chests


func syncGrandPrize(info: EventGrandPrizeData) -> void:
	if _grandPrize and info:
		_grandPrize.setInfo(info)


func syncButtons(buttons: Array) -> void:
	for b in _buttons:
		if is_instance_valid(b):
			b.queue_free()
	_buttons = []
	for v in buttons:
		if v <= 0:
			continue
		var b := Event27Views.ButtonTurn.create()
		_layoutNormalTurn.add_child(b)
		b.setValue(int(v))
		EventUiUtils.setPos(b, Vector2(0, 15))
		_buttons.append(b)
	# the normal turn row fills the space between the exit and the quick turn buttons
	var quickLeft := EventUiUtils.getPos(_layoutQuickTurn).x - _layoutQuickTurn.size.x * _layoutQuickTurn.scale.x
	var exitRight := EventUiUtils.getPos(_layoutExit).x + _layoutExit.size.x * 0.5
	var layoutWidth := quickLeft - exitRight - 30
	if _buttons.is_empty():
		return
	var dx := layoutWidth / _buttons.size()
	UIUtils.setCocosWidth(_layoutNormalTurn, layoutWidth)
	var widths := 0.0
	for b in _buttons:
		widths += b.getContainer().size.x
	# meow.utils.layoutCenter(buttons, dx, width * 0.5) with zero-width widgets (the JS buttons have no size)
	var bx := layoutWidth * 0.5 - (_buttons.size() - 1) * dx * 0.5
	for b in _buttons:
		EventUiUtils.setX(b, bx)
		bx += dx


func setToken(amount: float) -> void:
	_token = amount
	(ui("_txtToken") as Label).text = MeowUtils.formatNumber(amount, 6, true)
	if amount <= 0:
		amount = 1
	(ui("_txtQuickTurn") as Label).text = str(int(amount))
	Event27Views.layoutCenter([ui("_txtQuickTurn"), ui("_imgQuickTurnToken")], 5, _layoutQuickTurn.size.x * 0.5)


func setGold(amount: float) -> void:
	_desGold = amount
	_curGold = amount
	(ui("_txtGold") as Label).text = MeowUtils.formatNumber(amount, 8, true)


func setCharacter(data: Event27Data.CharacterData) -> void:
	if not data:
		return
	var index := maxi(data.getCurrentIndex(), 0)
	_currentIndex = index
	if index < _bubbles.size() and _bubbles[index]:
		_bubbles[index].hide_bubble()
	_character.visible = true
	_character.scale = Vector2.ONE
	_character.setIndex(index)


# ──────────────────────── turn ────────────────────────

## results: ResultInfo[] {id, rewards}
func onTurn(results: Array, spentToken: float) -> void:
	_results = results.duplicate()
	_cntClaimBubble = results.size()
	_grandPrize.setClaimGiftAfterAnim(false)
	_character.setFastAnim(spentToken >= 10)
	_character.turn(results)
	spendToken(spentToken)
	setButtonTurnEnabled(false)
	_grandPrize.setVisibleBtnMilestoneInfo(false)


## rewards: DataGift[]
func onQuickTurn(rewards: Array, spentToken: float) -> void:
	_rewards = []
	for r in rewards:
		var id := int(r.get("itemId", 0))
		if not ItemsManager.getInstance().checkItemCategory(id, ItemConstants.CATEGORY.PIECE):
			_rewards.append(ItemGiftData.create(id, float(r.get("amount", 0))))
	spendToken(spentToken)
	setButtonTurnEnabled(false)
	showRewardLayer(func():
		setButtonTurnEnabled(true)
		LobbyModule.getInstance().sendUpdateProfileUserInfo())
	_syncDataWhenQuickTurn()


func spendToken(amount: float) -> void:
	if amount <= 0:
		return
	var pos := GameUtils.toNodeSpace(self, GameUtils.getWorldPosition(_imgToken)) + Vector2(0, -10)
	var text: TextWithIcon = InteractAni.createEffectReceivedGold(self, -amount, pos, 0, Callable(), 1)
	if text:
		text.setIconScale(0.5)
		text.setColor(Color.RED)
		text.enableOutline(Color.BLACK, 1)
		text._icon.texture = ResMgr.getTexture(Event27Manager.getInstance().getToken())  # setIcon
		if text._icon.texture:
			text._icon.size = text._icon.texture.get_size()
			text._icon.pivot_offset = text._icon.size * 0.5
		text._alignCenterText()
	setToken(_token - amount)


func onClaimBubbleReward(index: int) -> void:
	if index >= _bubbles.size() or not _bubbles[index]:
		return
	var bubble: Event27Views.Bubble = _bubbles[index]
	_cntClaimBubble -= 1
	bubble.pop()
	var result = _results.pop_front() if not _results.is_empty() else null
	var rewards := []
	if result:
		for r in result.get("rewards", []):
			rewards.append(ItemGiftData.create(int(r.get("itemId", 0)), float(r.get("amount", 0))))
	if bubble.isGolden():
		rewards = bubble.getRewards()
	spawnRewards(rewards, GameUtils.getWorldPosition(bubble))
	if isLastReward():
		get_tree().create_timer(2).timeout.connect(func():
			if is_instance_valid(self):
				scheduleCollectReward())


func isLastReward() -> bool:
	return _cntClaimBubble <= 0


func scheduleCollectReward() -> void:
	if hasRewardToCollect():
		checkCollectRewards()
	else:
		onRewardEffDone()


## pos: Cocos world point
func spawnRewards(rewards: Array, pos: Vector2) -> void:
	for r in rewards:
		spawnReward(r.getID(), r.getAmount(), pos)


func spawnReward(id: int, amount: float, pos: Vector2) -> void:
	var reward := RewardItem.create(id, amount)
	_layoutHud.add_child(reward)
	EventUiUtils.setLocalZOrder(reward, 1)
	reward.setDesignSize(Vector2(65, 65))
	reward.setFontSize(25)
	reward.position = GameUtils.toLocal(_layoutHud, pos)
	reward.setMaxChar(4)
	reward.jump(0, func():
		var speed := GameUtils.getWinSize(self).y * 2.5
		var target := GameUtils.getWorldPosition(_btnInventory)
		var desNode: Control = _btnInventory
		var isChest := ItemsManager.getInstance().checkItemCategory(id, ItemConstants.CATEGORY.PIECE)
		if id == ItemConstants.ITEM_ID.GOLD:
			target = GameUtils.getWorldPosition(_imgGold)
			desNode = _imgGoldBgr
		elif isChest:
			var chest := getChest(id)
			if chest:
				target = chest.getPosChest()
				desNode = null
				chest.toPlusChest(1, 0.9)
		elif id == ItemConstants.ITEM_ID.EVENT_27_SUB_TOKEN:
			if _grandPrize:
				target = GameUtils.getWorldPosition(_grandPrize.getNodeClaimToken())
			desNode = null
		var to := GameUtils.toLocal(_layoutHud, target)
		var duration := reward.position.distance_to(to) / speed
		var t := reward.create_tween()
		t.tween_property(reward, "scale", Vector2(1.3, 1.3), 0.3)
		t.tween_property(reward, "scale", Vector2.ONE, 0.3)
		t.tween_property(reward, "position", to, duration)
		t.tween_callback(func():
			if desNode:
				desNode.scale = Vector2.ONE
				var d := desNode.create_tween()
				d.tween_property(desNode, "scale", Vector2(1.15, 0.85), 0.15)
				d.tween_property(desNode, "scale", Vector2(0.9, 1.1), 0.15)
				d.tween_property(desNode, "scale", Vector2.ONE, 0.15)
			if id == ItemConstants.ITEM_ID.GOLD:
				earnItem(id, amount)
			elif id == ItemConstants.ITEM_ID.EVENT_27_SUB_TOKEN:
				_grandPrize.earnScore(amount, Callable())
			else:
				Sound.playSoundEffect(SoundEffects.coin))
		t.tween_property(reward, "scale", Vector2(0.75, 0.75), 0.1)
		t.parallel().tween_property(reward, "modulate:a", 0.0, 0.1)
		t.tween_callback(reward.queue_free))


## "+amount <icon>" flies up from the gold / token / inventory
func earnItem(itemId: int, amount: float) -> void:
	var node: Control = _btnInventory
	if itemId == ItemConstants.ITEM_ID.GOLD:
		node = _imgGoldBgr
		_desGold += amount
		setGold(_desGold)
	elif itemId == ItemConstants.ITEM_ID.EVT06_TOKEN:
		node = _imgToken
		setToken(_token + amount)
	var str_ := "<stroke = 2;#000000>%s</stroke> <scale = 0.5><image = %s></image></scale>" % [
		"+" + MeowUtils.formatNumber(amount, 5, true), ItemUtils.getItemImage(itemId)]  # TXT_ITEM_FORMAT
	var txt := CustomRichText.create(str_, Vector2(400, 50), Utility.getNumberFont(), 30)
	if not txt:
		return
	add_child(txt)
	EventUiUtils.setLocalZOrder(txt, 10)
	txt.position = GameUtils.toLocal(self, GameUtils.getWorldPosition(node)) - txt.size * 0.5
	txt.modulate.a = 0
	var t := txt.create_tween()
	t.tween_property(txt, "position:y", txt.position.y - 30, 0.5)
	t.parallel().tween_property(txt, "modulate:a", 1.0, 0.1)
	t.tween_interval(0.5)
	t.tween_property(txt, "modulate:a", 0.0, 0.1)
	t.tween_callback(txt.queue_free)


func checkCollectRewards() -> void:
	for chest in _chests:
		if chest.haveReward():
			chest.beginCollectReward()
			return
		elif chest.inCollect():
			return
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(self):
			checkCollectRewardsDone())


func hasRewardToCollect() -> bool:
	for chest in _chests:
		if chest.haveReward() or not chest.getListItems().is_empty():
			return true
	return not _grandPrize.getDropItems().is_empty()


## every collected chest gift and grand prize drop flies to the centre, then the reward layer
func checkCollectRewardsDone() -> void:
	_rewards = []
	_collectItems = []
	for chest in _chests:
		for item in chest.getListItems():
			var d = item.get_meta(&"itemAttach", null)
			if d:
				_rewards.append(ItemGiftData.create(d["itemId"], d["amount"]))
			_collectItems.append(item)
		chest.clearItemsData()
	if _grandPrize:
		for item in _grandPrize.getDropItems():
			item.reparent(self, true)
			_collectItems.append(item)
			_rewards.append(ItemGiftData.create(item.getID(), item.getAmount()))
	if _collectItems.is_empty():
		onRewardEffDone()
		return
	var centre := size * 0.5
	for item in _collectItems:
		EventUiUtils.setLocalZOrder(item, 2)
		var target: Vector2 = centre - (item.pivot_offset if item is Control else Vector2.ZERO)
		item.create_tween().tween_property(item, "position", target, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(self):
			showRewardLayer())


func onRewardEffDone() -> void:
	resetRewards()
	setButtonTurnEnabled(true)
	setToken(Event27Manager.getInstance().getData().getToken())
	if _grandPrize:
		_grandPrize.setVisibleBtnMilestoneInfo(true)


func resetRewards() -> void:
	_cntClaimBubble = 0
	_rewards = []
	for item in _collectItems:
		if is_instance_valid(item):
			item.queue_free()
	_collectItems = []
	if _grandPrize:
		_grandPrize.clearDropItems()


func showRewardLayer(callback: Callable = Callable()) -> void:
	var onClaimDone := func():
		if callback.is_valid():
			callback.call()
		onRewardEffDone()
	claimGifts(_rewards, onClaimDone)


func claimGifts(_gifts: Array, callback: Callable):
	var items := EventRewardUtils.convertItemGiftDataToRewardItemData(_rewards)
	return Event27Views.RewardLayer.showLayer(EventRewardUtils.collapseGifts(items), self, callback)


func getChest(chestId: int) -> Event27Views.Chest:
	for c in _chests:
		if c.getChestId() == chestId:
			return c
	return null


## InboxRewardLayerDelegate
func getNodeClaimGift(itemId: int) -> Control:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			return _imgGold
		ItemConstants.ITEM_ID.EVENT_27_TOKEN, ItemConstants.ITEM_ID.EVENT_32_TOKEN:
			return _imgToken
		ItemConstants.ITEM_ID.EVENT_27_SUB_TOKEN:
			return _grandPrize.getNodeClaimToken()
	return _btnInventory


func getBtnInventory() -> Control:
	return _btnInventory


func setButtonTurnEnabled(b: bool) -> void:
	for btn in _buttons:
		btn.enable(b)
	_layoutQuickTurn.mouse_filter = Control.MOUSE_FILTER_STOP if b else Control.MOUSE_FILTER_IGNORE
	GameUtils.setGrayScaleEnabled(ui("_imgQuickTurn"), not b)
	_btnInventory.visible = not b


## ActionUtils.createHorizontalShake(3, 0.1, 0.035, 10) twice
func shake() -> void:
	var base := position
	var t := create_tween()
	for k in 2:
		for i in 3:
			for d in [10.0, -10.0, -10.0, 10.0]:
				t.tween_property(self, "position:x", d, 0.035).as_relative()
			t.tween_interval(0.1)
	t.tween_callback(func(): position = base)


func highLight(widgets: Array) -> void:
	_hightLightLayer.visible = true
	EventUiUtils.setLocalZOrder(_hightLightLayer, 1)
	for u in _uis:
		EventUiUtils.setLocalZOrder(u, 0)
	for w in widgets:
		EventUiUtils.setLocalZOrder(w, 2)


func unHighLight() -> void:
	_hightLightLayer.visible = false
	EventUiUtils.setLocalZOrder(_hightLightLayer, 0)
	for u in _uis:
		EventUiUtils.setLocalZOrder(u, 0)
	EventUiUtils.setLocalZOrder(_layoutHud, 2)


func showMilestonesPopup() -> void:
	if has_node("milestone_popup"):
		return
	var layer := Event27Views.MilestonePopup.new()
	layer.name = "milestone_popup"
	add_child(layer)
	EventUiUtils.setLocalZOrder(layer, 100)
	layer.show_popup()


func getMilestonesPopup() -> Node:
	return get_node_or_null("milestone_popup")

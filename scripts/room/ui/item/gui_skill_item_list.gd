## GuiSkillItemList — src/game/room/ui/item/GuiSkillItemList.js (+ _ccs.GuiSkillItemList): the item bar under the top
## of the room. Items sit 4 per row in a 9-slice panel that slides up (hide) / down (show) inside a clipping
## container; the arrow tab toggles it. Tracker / speed up / freeze / defrost are always shown (0 = greyed).
## The auto-use tip pops at each room entry; after the last tracker / speed up, a one-time buy tip + a hand on "+".
## Tutorial (GameUtils.isInTutorial / tutorialData.inTutorial): no empty always-visible items, no panel / show-hide tab /
## quick buy (startTutorial), no tips; FINISHED_HAND_TIPS / UPDATE_HAND_TIPS move or drop the tutorial's hand.
class_name GuiSkillItemList
extends Control

const ID := ItemConstants.ITEM_ID
const ALWAYS_VISIBLE_ITEM_IDS := [ID.TRACKER, ID.SPEED_UP, ID.FREEZE, ID.DEFROST]
const DISPLAY_ORDER_ITEM_IDS := [ID.TRACKER, ID.SPEED_UP, ID.FREEZE, ID.DEFROST, ID.ANTI_BOMB, ID.BOMB, ID.BOMB_5,
	ID.X2EXP, ID.BUFF_25, ID.BUFF_50, ID.BUFF_100, ID.SUMMON_BOSS, ID.AUTO_SHOOT]
const CONTAINER_SIZE := Vector2(270, 334.7358)
const BG_HEIGHT := 59.0
const MAX_ITEM_DISPLAY := 4

var PanelContainer_: Control
var imageBg: NinePatchRect
var showAndHide: Control
var iconShowAndHide: TextureRect
var btnQuickBuy: TextureButton = null
var listSkills: Array = []  # ButtonItemSkill
var coolDownTimeMap: Dictionary = {}  # itemId -> start time (ms)
var imageBgHeightOri := BG_HEIGHT
var ITEM_WIDTH := 55.0
var ITEM_HEIGHT := 55.0
var _optimizeLayout := false
var _isShowing := false
var _posY := 0.0  # imageBg top (Godot y) when shown
var _moveTween: Tween = null
var _itemListInitialized := false
var _pendingFreeTrialRevealItemIds: Array = []  # the trial items waiting for the item flight (beginFreeItemTrialReveal)


func _init() -> void:
	name = "guiSkillItemList"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = CONTAINER_SIZE  # UIUtils.setContainer(this, PanelContainer)
	pivot_offset = Vector2(size.x * 0.5, 0)  # anchor (0.5, 1)
	PanelContainer_ = Control.new()
	PanelContainer_.name = "PanelContainer"
	PanelContainer_.clip_contents = true
	PanelContainer_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PanelContainer_.size = CONTAINER_SIZE
	add_child(PanelContainer_)
	imageBg = NinePatchRect.new()
	imageBg.name = "imageBg"
	imageBg.texture = ResMgr.getFrame("ingame_bg_menu_left.png")
	imageBg.patch_margin_left = 38
	imageBg.patch_margin_top = 36
	imageBg.patch_margin_right = 40
	imageBg.patch_margin_bottom = 38
	imageBg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imageBg.size = Vector2(CONTAINER_SIZE.x * 0.98, BG_HEIGHT)
	imageBg.position = Vector2((CONTAINER_SIZE.x - imageBg.size.x) * 0.5, 0)  # anchor (0.5, 1) at the top
	PanelContainer_.add_child(imageBg)
	showAndHide = Control.new()
	showAndHide.name = "showAndHide"
	showAndHide.size = Vector2(120.012, 56.9533)
	showAndHide.mouse_filter = Control.MOUSE_FILTER_STOP
	imageBg.add_child(showAndHide)
	iconShowAndHide = TextureRect.new()
	iconShowAndHide.name = "iconShowAndHide"
	iconShowAndHide.texture = ResMgr.getFrame("ingame_arrow_Green.png")
	iconShowAndHide.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	iconShowAndHide.size = Vector2(61, 47)
	iconShowAndHide.pivot_offset = iconShowAndHide.size * 0.5
	iconShowAndHide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	showAndHide.add_child(iconShowAndHide)
	iconShowAndHide.position = Vector2(showAndHide.size.x * 0.5, showAndHide.size.y * (1 - 0.4649)) - iconShowAndHide.pivot_offset
	_layoutShowAndHide()
	showAndHide.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed) \
				or (GameUtils.isRealTouch(e) and not e.pressed):
			_onShowAndHidePressed())
	imageBg.visible = false
	_posY = imageBg.position.y


func _ready() -> void:
	EventBus.addListenerToNode(self, RoomModule.FREE_ITEM_TRIAL_UPDATED, func(_r): _onFreeItemTrialUpdated())
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(id):
		if id == -1:  # a whole INVENTORY_LIST (LobbyModule.cmdReceiveInventory), not one item changed here
			syncItemsFromInventory())


## showAndHide: anchor (0.5, 0) at 50 % / 1 % of imageBg (kept at the bottom when the panel grows)
func _layoutShowAndHide() -> void:
	showAndHide.position = Vector2(imageBg.size.x * 0.5 - showAndHide.size.x * 0.5, imageBg.size.y * 0.99 - showAndHide.size.y)


func _onShowAndHidePressed() -> void:
	if _isShowing:
		hide_()
	else:
		show_()


## initItemSkillListInRoom(items): the buttons for the items (+ always-visible ones), the quick-buy "+" last
func initItemSkillListInRoom(listSkillsData: Array) -> void:
	imageBg.visible = true
	listSkillsData = prepareItemsForDisplay(listSkillsData)
	_setBgOpacity(1.0)
	for s in listSkills:
		if is_instance_valid(s):
			s.queue_free()
	listSkills = []
	for item in listSkillsData:
		var b := createItem(item)
		imageBg.add_child(b)
		listSkills.append(b)
	updateHeightImageBg(listSkillsData.size() + 1)
	if btnQuickBuy:
		btnQuickBuy.queue_free()
	btnQuickBuy = TextureButton.new()
	btnQuickBuy.name = "btnQuickBuy"
	btnQuickBuy.texture_normal = ResMgr.getFrame("btn_add_circle.png")
	if btnQuickBuy.texture_normal:
		btnQuickBuy.size = btnQuickBuy.texture_normal.get_size()
	btnQuickBuy.pivot_offset = btnQuickBuy.size * 0.5
	btnQuickBuy.pressed.connect(_onBtnQuickBuyClick)
	imageBg.add_child(btnQuickBuy)
	layoutItems()
	var numRow := ceili((listSkillsData.size() + 1) / float(MAX_ITEM_DISPLAY))
	if numRow <= 1:
		_setBgOpacity(0)
		_setVisibleBtnShowHide(false)
	else:
		_setBgOpacity(1.0)
		_setVisibleBtnShowHide(true)
		show_()
	showTip.call_deferred()
	_itemListInitialized = true
	_ensureFreeTrialItems()
	updateItemFactor()


func createItem(item: ItemData) -> ButtonItemSkill:
	var s := 0.9
	var b := ButtonItemSkill.new(item.getId(), item.getAmount())
	b.scale = Vector2.ONE * s
	b.name = str(item.getId())
	b.setEnableItem(true)
	ITEM_WIDTH = b.size.x * (s + 0.08)
	ITEM_HEIGHT = b.size.y * (s + 0.15)
	return b


## meow.utils.layoutGrid(nodes, centre, ITEM_WIDTH, ITEM_HEIGHT, 4, null, align left) in imageBg (Cocos y up)
func layoutItems() -> void:
	var paddingLeft := (imageBg.size.x - ITEM_WIDTH * MAX_ITEM_DISPLAY) * 0.5
	var y := (imageBg.size.y - showAndHide.size.y) * 0.5 + showAndHide.size.y * 0.8
	if _optimizeLayout:
		y = showAndHide.size.y * 0.1 + (imageBg.size.y - showAndHide.size.y * 0.25) * 0.5
	var center := Vector2(paddingLeft + ITEM_WIDTH * 0.5, y)
	var nodes: Array = listSkills.duplicate()
	if btnQuickBuy:
		nodes.append(btnQuickBuy)
	var align := 1
	if nodes.size() <= 1:
		align = 0
		center.x = imageBg.size.x * 0.45
	var nRow := ceili(nodes.size() / float(MAX_ITEM_DISPLAY))
	var yFirst := center.y + (nRow - 1) / 2.0 * ITEM_HEIGHT
	var anchorX := 0.0 if align == 1 else 0.5
	for r in nRow:
		var first := r * MAX_ITEM_DISPLAY
		var n := mini(nodes.size() - first, MAX_ITEM_DISPLAY)
		var xFirst := center.x - anchorX * (n - 1) * ITEM_WIDTH
		for i in n:
			var node: Control = nodes[first + i]
			var p := Vector2(xFirst + ITEM_WIDTH * i, yFirst - r * ITEM_HEIGHT)
			node.position = Vector2(p.x, imageBg.size.y - p.y) - node.size * 0.5  # anchor (0.5, 0.5)
	for node in nodes:
		EventBus.dispatchCustomEvent("UPDATE_HAND_TIPS", node)


func isAlwaysVisibleItem(itemId: int) -> bool:
	return ALWAYS_VISIBLE_ITEM_IDS.has(itemId)


## the summon boss only while Event16 is on; the empty always-visible ones not in the tutorial
func _isItemAvailableForDisplay(item: ItemData) -> bool:
	if item == null:
		return false
	if item.getId() == ID.SUMMON_BOSS and not Event16Data.getInstance().isAvailable():
		return false
	if isAlwaysVisibleItem(item.getId()) and not _inTutorial():
		return true
	return item.getAmount() > 0


## the four permanent shortcuts are added, unavailable items dropped, duplicates removed, then sorted
func prepareItemsForDisplay(items: Array) -> Array:
	var byId := {}
	var result := []
	for item in items:
		if not _isItemAvailableForDisplay(item) or byId.has(item.getId()):
			continue
		byId[item.getId()] = item
		result.append(item)
	for itemId in ALWAYS_VISIBLE_ITEM_IDS:
		if byId.has(itemId) or _inTutorial():
			continue
		var it: ItemData = ItemsManager.getInstance().getItemInventory(itemId)
		byId[itemId] = it if it else ItemData.create(itemId, 0, -1)
		result.append(byId[itemId])
	return sortItems(result)


static func _displayId(item) -> int:
	return item.getId() if item is ItemData else item.itemId


func sortItems(items: Array) -> Array:
	var original := {}
	for i in items.size():
		original[_displayId(items[i])] = i
	var out := items.duplicate()
	ItemsManager._stableSort(out, func(a, b):
		var ia := DISPLAY_ORDER_ITEM_IDS.find(_displayId(a))
		var ib := DISPLAY_ORDER_ITEM_IDS.find(_displayId(b))
		ia = ia if ia >= 0 else 999999
		ib = ib if ib >= 0 else 999999
		return (ia - ib) if ia != ib else original[_displayId(a)] - original[_displayId(b)])
	return out


## rows x ITEM_HEIGHT + the original height (none when the last row has one item: the tab sits next to it)
func updateHeightImageBg(numItems: int) -> void:
	var numRow := ceili(numItems / float(MAX_ITEM_DISPLAY))
	var h := imageBgHeightOri
	_optimizeLayout = false
	if numRow >= 1 and numItems % MAX_ITEM_DISPLAY == 1:
		h = 0
		_optimizeLayout = true
	imageBg.size.y = numRow * ITEM_HEIGHT + h
	_layoutShowAndHide()


func updatePos(reset: bool) -> void:
	if reset:
		updateHeightImageBg(listSkills.size() + 1)
		if not _isShowing:
			show_(func(): updatePos(true))
		else:
			var numRow := ceili((listSkills.size() + 1) / float(MAX_ITEM_DISPLAY))
			if numRow == 1:
				_setBgOpacity(0)
				_setVisibleBtnShowHide(false)
			else:
				_setBgOpacity(1.0)
				_setVisibleBtnShowHide(true)
	layoutItems()


## the item started: its "using" ring runs, the amount goes down (not for a free trial item: the server did not
## take one while I hold the trial gun)
func startUsingItem(itemID: int) -> void:
	var b: ButtonItemSkill = getSkillById(itemID)
	if b and b.item and not b.item.isUsing():
		b.item.startCountdown(ItemSkill.TypeCountDown.Using)
		if not b.isFreeTrialItem():
			# the server takes the super mode cost (itemNeed), like the button: the JS removeItemFromInventory(itemID, 1)
			# left the inventory 1 short a use, and the next bar built from it (a new room) showed more than the server
			var per := RoomModule.getInstance().getMyNumItemPerUse(itemID)
			b.item.use()
			ItemsManager.getInstance().addItemInventoryAmount(itemID, -per)  # game.userData.removeItemFromInventory


func canUseItem(itemID: int) -> bool:
	var b: ButtonItemSkill = getSkillById(itemID)
	return b != null and b.item != null and not b.item.isUsing()


func EnableItem(itemID: int, b: bool) -> void:
	var s: ButtonItemSkill = getSkillById(itemID)
	if s:
		s.setEnableItem(b)


func disableListItem(ids: Array) -> void:
	for id in ids:
		EnableItem(id, false)


func setEnableAllSkillBuff(b: bool) -> void:
	for s in listSkills:
		if s and ItemsManager.getInstance().checkFreemodeBuffItem(s.itemId):
			s.setEnableItem(b)


func setSpeedUpEnabled(enabled: bool) -> void:
	EnableItem(ID.SPEED_UP, enabled)


func checkAutoUseAllSkillBuff() -> void:
	for s in listSkills:
		if s and ItemsManager.getInstance().checkFreemodeBuffItem(s.itemId) and s.isAutoUse:
			s.useItem(true)
			return


func lockAll(b: bool) -> void:
	for s in listSkills:
		if s:
			s.updateLock(b)


func setVisibleItems(v: bool) -> void:
	for s in listSkills:
		if is_instance_valid(s):
			s.visible = v
	if btnQuickBuy:
		btnQuickBuy.visible = v and not TutorialData.getInstance().inTutorialV2()


func blockAllSkillBomb(b: bool) -> void:
	for s in listSkills:
		if s and (s.itemId == ID.BOMB or s.itemId == ID.BOMB_5):
			s.setEnableItem(b)


func blockItem(id: int, b: bool) -> void:
	EnableItem(id, b)


## coolDown(itemID): the cooldown ring starts (an empty item is removed or reset instead)
func coolDown(itemID: int) -> void:
	var s: ButtonItemSkill = getSkillById(itemID)
	if s == null:
		return
	coolDownTimeMap[itemID] = Time.get_ticks_msec()
	if s.item:
		# the using ring ends even without items left, e.g. the server turned a trial item off at a gun change
		s.item.remainTime = 0
		if s.getAmount() <= 0 and not s.isFreeTrialItem():
			_handleDepletedItem(s)
			return
		EnableItem(itemID, true)
		s.item.startCountdown(ItemSkill.TypeCountDown.Cooldown)


## the last tracker / speed up used: the buy tip 0.5 s later (once per user)
func updateItemSkillAfterUsed(itemId: int) -> void:
	var s: ButtonItemSkill = getSkillById(itemId)
	if s:
		if (s.itemId == ID.BOMB or s.itemId == ID.BOMB_5) and s.item:
			# the inventory loses the same (the JS kept it, a new room showed the bombs used)
			ItemsManager.getInstance().addItemInventoryAmount(s.itemId, -RoomModule.getInstance().getMyNumItemPerUse(s.itemId))
			s.item.use()
		if s.getAmount() <= 0 and not s.isFreeTrialItem():
			if (s.itemId == ID.SPEED_UP or s.itemId == ID.TRACKER) and not TutorialData.getInstance().inTutorialV2():
				get_tree().create_timer(0.5).timeout.connect(func():
					if is_instance_valid(self):
						checkPlayBuyTips(itemId))
			_handleDepletedItem(s)


func _removeSkillWidget(s: ButtonItemSkill, updateLayout: bool = true) -> void:
	EventBus.dispatchCustomEvent("FINISHED_HAND_TIPS", s)
	listSkills.erase(s)
	s.queue_free()
	if updateLayout:
		updatePos(true)
	EventBus.dispatchCustomEvent("FINISHED_HAND_TIPS", self)


func _handleDepletedItem(s: ButtonItemSkill) -> void:
	if s == null:
		return
	s.setQuantity(0)
	s.enableAutoUse(false)
	if isAlwaysVisibleItem(s.itemId) and not _inTutorial():
		EventBus.dispatchCustomEvent("FINISHED_HAND_TIPS", s)
		s.setEnableItem(true)
		return
	_removeSkillWidget(s)


func getSkillById(id: int) -> ButtonItemSkill:
	for s in listSkills:
		if is_instance_valid(s) and s.itemId == id:
			return s
	return null


func skipGameLoopUsingSkillItem() -> void:
	for s in listSkills:
		if is_instance_valid(s) and s.item:
			s.item.stopCountdown()


## opacity 0 hides only the panel (cascade off), the items stay; always 0 in the tutorial
func _setBgOpacity(a: float) -> void:
	if a > 0 and TutorialData.getInstance().inTutorialV2():
		a = 0
	imageBg.self_modulate.a = a


## the show / hide tab: never in the tutorial
func _setVisibleBtnShowHide(v: bool) -> void:
	if v and TutorialData.getInstance().inTutorialV2():
		v = false
	showAndHide.visible = v


## GameUtils.isInTutorial (version 1 or 2)
static func _inTutorial() -> bool:
	return TutorialData.getInstance().inTutorial()


## startTutorial (RoomScene._startTutorial): no quick buy, no show / hide tab, no panel
func startTutorial() -> void:
	if btnQuickBuy:
		btnQuickBuy.visible = false
	_setVisibleBtnShowHide(false)
	_setBgOpacity(0)


## refreshItemsAfterTutorial (the version 1 tutorial is over): the items again, the empty shortcuts too
func refreshItemsAfterTutorial() -> void:
	updateItems()


## _shouldPreserveMissingSkillWidget: the auto shoot button stays out of the inventory (in the tutorial: while it has some)
func _shouldPreserveMissingSkillWidget(s: ButtonItemSkill) -> bool:
	if s == null or s.itemId != ID.AUTO_SHOOT:
		return false
	if not _inTutorial():
		return true
	return s.getAmount() > 0


## show: the panel slides down to its place (EaseExponentialOut 0.7 s)
func show_(callback: Callable = Callable()) -> void:
	_isShowing = true
	updateStatus()
	lockAll(false)
	setVisibleItems(true)
	_slideTo(_posY, callback)


## hide: it slides up by its extra height so only the tab row stays
func hide_() -> void:
	_isShowing = false
	updateStatus()
	lockAll(true)
	setVisibleItems(false)
	var dy := maxf(imageBg.size.y - imageBgHeightOri, 0)
	_slideTo(_posY - dy, Callable())


func _slideTo(y: float, callback: Callable) -> void:
	if _moveTween and _moveTween.is_valid():
		_moveTween.kill()
	_moveTween = imageBg.create_tween()
	_moveTween.tween_property(imageBg, "position:y", y, 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if callback.is_valid():
		_moveTween.tween_callback(callback)


func updateStatus() -> void:
	iconShowAndHide.flip_v = _isShowing


func updateItemFactor() -> void:
	for s in listSkills:
		s.updateItemFactor()
	refreshFreeItemTrialUI()


func canChangSuperMode() -> bool:
	for s in listSkills:
		if not s.canChangSuperMode():
			return false
	return true


func addItemQuantity(itemID: int, amount: float) -> void:
	var s: ButtonItemSkill = getSkillById(itemID)
	if s:
		s.setQuantity(s.item.quantity + amount)
		s.refreshAvailability()
	else:
		addNewSkillItem(itemID, amount)


## setItemQuantityFromInventory(itemID): the button shows the inventory's count (a new button when it has some)
func setItemQuantityFromInventory(itemID: int) -> void:
	var amount := ItemsManager.getInstance().getItemAmount(itemID)
	var s: ButtonItemSkill = getSkillById(itemID)
	if s:
		s.setQuantity(amount)
		s.refreshAvailability()
	else:
		addNewSkillItem(itemID, amount)


## syncItemsFromInventory: the server's inventory list landed in the room (a reward popup closed, a use refused for no
## item, ...): each button takes the server's count, the new items get a button, the emptied ones go like a used up
## item (not while running: its cooldown removes it). Not in the JS (the bar kept its own count until the next room).
func syncItemsFromInventory() -> void:
	if not _itemListInitialized or _inTutorial():
		return
	var items := prepareItemsForDisplay(ItemsManager.getInstance().getItemsInventoryByCategory(ItemConstants.CATEGORY.FREEMODE, false))
	var listed := {}
	for it in items:
		listed[it.getId()] = true
		setItemQuantityFromInventory(it.getId())
	for s in listSkills.duplicate():
		if s == null or not is_instance_valid(s) or listed.has(s.itemId) or _shouldPreserveMissingSkillWidget(s):
			continue
		s.setQuantity(0)
		if not s.isUsing() and not s.isFreeTrialItem() and not s.isFreeTrialSynthetic:
			_handleDepletedItem(s)
		else:
			s.refreshAvailability()


## the medal shop quick buy popup over the room (it asks MEDAL_SHOP_INFO_NEW itself)
func _onBtnQuickBuyClick() -> void:
	removeTips()
	if RoomScene.instance:
		MedalShopQuickBuyPopup.showPopup(RoomScene.instance)


## updateItems: sync the buttons with the inventory (new ones added, gone ones removed)
func updateItems() -> void:
	var items := prepareItemsForDisplay(ItemsManager.getInstance().getItemsInventoryByCategory(ItemConstants.CATEGORY.FREEMODE, false))
	var desired := {}
	for it in items:
		desired[it.getId()] = true
		var s: ButtonItemSkill = getSkillById(it.getId())
		if s:
			s.setQuantity(it.getAmount())
			s.refreshAvailability()
		else:
			addNewSkillItem(it.getId(), it.getAmount(), true)
	for s in listSkills.duplicate():
		if s == null or _shouldPreserveMissingSkillWidget(s):
			continue
		if not desired.has(s.itemId):
			_removeSkillWidget(s, false)
	listSkills = sortItems(listSkills)
	updatePos(true)


## a new button; it resumes the cooldown that was running when it was removed
func addNewSkillItem(itemID: int, amount: float, skipLayout: bool = false) -> void:
	if amount <= 0 and not (isAlwaysVisibleItem(itemID) and not _inTutorial()):
		return
	var s := createItem(ItemData.create(itemID, amount))
	imageBg.add_child(s)
	listSkills.append(s)
	listSkills = sortItems(listSkills)
	if not skipLayout:
		updatePos(true)
	var start: int = coolDownTimeMap.get(itemID, 0)
	if start <= 0:
		return
	var remain := s.item.coolDownTime - (Time.get_ticks_msec() - start) / 1000.0
	if remain > 0:
		s.item.startCountdown(ItemSkill.TypeCountDown.Cooldown, remain)


# ──────────────────────── Free item trial ────────────────────────

func _onFreeItemTrialUpdated() -> void:
	updateItemFactor()


## a button for each free item I do not own (quantity 0, marked synthetic so it can go again instead of becoming a
## fake owned item); like the JS, addNewSkillItem only makes it for the always-visible items
func _ensureFreeTrialItems() -> void:
	if not _itemListInitialized or not _isFreeItemTrialAvailableForCurrentGun():
		return
	for id in RoomModule.getInstance().freeItemTrial.get("freeItemIds", []):
		var itemId := int(id)
		if getSkillById(itemId):
			continue
		addNewSkillItem(itemId, 0)
		var s := getSkillById(itemId)
		if s:
			s.isFreeTrialSynthetic = true
			if isFreeItemTrialRevealPending(itemId):
				s.beginFreeTrialReveal()
				s.visible = false


## the trial buttons are locked until the item lands (the synthetic ones hidden), so "Free" never shows before the
## flight
func beginFreeItemTrialReveal(itemIds: Array) -> void:
	_pendingFreeTrialRevealItemIds = []
	for id in itemIds:
		_pendingFreeTrialRevealItemIds.append(int(id))
	for s in listSkills:
		if s == null or not is_instance_valid(s) or not isFreeItemTrialRevealPending(s.itemId):
			continue
		s.beginFreeTrialReveal()
		if s.isFreeTrialSynthetic and s.getAmount() <= 0:
			s.visible = false
		s.updateFreeTrialDisplay()


func isFreeItemTrialRevealPending(itemId: int) -> bool:
	return _pendingFreeTrialRevealItemIds.has(itemId)


## completeFreeItemTrialReveal(animatedItemId, playEffect): the pending buttons show / unlock, the landed one jellies
func completeFreeItemTrialReveal(animatedItemId: int, playEffect: bool) -> void:
	var pending := _pendingFreeTrialRevealItemIds.duplicate()
	_pendingFreeTrialRevealItemIds = []
	for s in listSkills:
		if s and is_instance_valid(s) and pending.has(s.itemId):
			s.visible = true
			s.completeFreeTrialReveal()
	updateItemFactor()
	var animated := getSkillById(animatedItemId)
	if playEffect and animated:
		animated.playFreeItemTrialRevealEffect()


func _isFreeItemTrialAvailableForCurrentGun() -> bool:
	var trial = RoomModule.getInstance().freeItemTrial
	if trial == null or int(trial.get("state", 0)) != ProtoEnum.ingame.FreeItemTrialState.FREE_ITEM_TRIAL_STATE_ACTIVE 			or RoomScene.instance == null or RoomScene.instance.myGun == null 			or float(trial.get("expireAt", 0)) <= RoomModule.nowMs():
		return false
	return int(trial.get("selectedGunPower", 0)) == RoomScene.instance.myGun.getPower()


func refreshFreeItemTrialUI() -> void:
	_ensureFreeTrialItems()
	for s in listSkills:
		if s and is_instance_valid(s):
			s.updateFreeTrialDisplay()
	_removeUnavailableFreeTrialItems()


## only the quantity-0 buttons made for the trial go; real inventory buttons stay
func _removeUnavailableFreeTrialItems() -> void:
	for i in range(listSkills.size() - 1, -1, -1):
		var s: ButtonItemSkill = listSkills[i]
		if s == null or not is_instance_valid(s) or not s.isFreeTrialSynthetic or s.getAmount() > 0 or s.isFreeTrialItem():
			continue
		listSkills.remove_at(i)
		s.queue_free()
		updatePos(true)


func turnOffConfiguredTrialItemAutoUse() -> void:
	var trial = RoomModule.getInstance().freeItemTrial
	var itemIds: Array = trial.get("freeItemIds", []) if trial else []
	for s in listSkills:
		if s and is_instance_valid(s) and itemIds.has(s.getItemID()):
			s.enableAutoUse(false)


## showQuickBuyButton (ad3af17844: the "+" after the tutorial)
func showQuickBuyButton() -> void:
	if btnQuickBuy and is_instance_valid(btnQuickBuy):
		btnQuickBuy.visible = true


## getImageBgWorldPos: the centre of the panel (Cocos world)
func getImageBgWorldPos() -> Vector2:
	return GameUtils.toWorld(imageBg, imageBg.size * 0.5)


func turnOffAllAutoUse() -> void:
	for s in listSkills:
		if s:
			s.enableAutoUse(false)


func haveSkillBuffAutoUse() -> bool:
	for s in listSkills:
		if s and ItemsManager.getInstance().checkFreemodeBuffItem(s.itemId) and s.isAutoUse:
			return true
	return false


func itemsIsAutoUse(itemIds: Array) -> bool:
	for s in listSkills:
		if itemIds.has(s.itemId) and s.isAutoUse:
			return true
	return false


func activeItem(itemId: int) -> void:
	for s in listSkills:
		if s and s.getItemID() == itemId:
			s.active()


func deactiveItem(itemId: int) -> void:
	for s in listSkills:
		if s and s.getItemID() == itemId:
			s.deactive()


func jellyImageBg() -> void:
	imageBg.pivot_offset = Vector2(imageBg.size.x * 0.5, 0)
	var t := imageBg.create_tween()
	t.tween_property(imageBg, "scale", Vector2(1.07, 0.93), 5 / 30.0)
	t.tween_property(imageBg, "scale", Vector2(0.96, 1.04), 4 / 30.0)
	t.tween_property(imageBg, "scale", Vector2.ONE, 3 / 30.0)


# ──────────────────────── Tips (auto use / buy) ────────────────────────

var tip: NotificationItem = null
var _arrow: Node2D = null
var _tipTween: Tween = null


## addTip: a 360 x 70 toast card, font 25, 5 s, "txt_auto_use_description"
func addTip() -> void:
	tip = NotificationItem.new("system_toast_bg.png")
	tip.name = "tip"
	tip.setContentSize(Vector2(360, 70))
	tip.setMessageFontName(Utility.getDefaultFont())
	tip.setMessageFontSize(25)
	tip.setNameFontSize(20)
	tip.setMargin(15)
	tip.setLifeTime(5)
	tip.visible = false
	tip.setType(NotificationItem.TYPE_MESSAGE_ONLY)
	tip.setMessage(Localization.text("txt_auto_use_description"))
	tip.adjustSize()
	CCZOrder.addChild(self, tip, 10)  # addChild(tip, 10)


## showTip: at the show / hide button's anchor point (0.5, 0: its bottom centre), pops (0.75 -> 1.1 -> 1), stays its
## life time, fades bigger; the hand goes too
func showTip() -> void:
	if TutorialData.getInstance().inTutorialV2():
		return
	if tip == null or not is_instance_valid(tip):
		addTip()
	var c := get_global_transform_with_canvas().affine_inverse() * (showAndHide.get_global_transform_with_canvas() * (showAndHide.size * Vector2(0.5, 1)))
	tip.position = c - tip.size * 0.5
	tip.visible = true
	tip.modulate.a = 0
	tip.scale = Vector2.ONE * 0.75
	if _tipTween and _tipTween.is_valid():
		_tipTween.kill()
	_tipTween = tip.create_tween()
	_tipTween.tween_property(tip, "modulate:a", 1.0, 0.1)
	_tipTween.parallel().tween_property(tip, "scale", Vector2.ONE * 1.1, 0.2)
	_tipTween.tween_property(tip, "scale", Vector2.ONE, 0.2)
	_tipTween.tween_interval(tip.getLifeTime())
	_tipTween.tween_property(tip, "modulate:a", 0.0, 0.2)
	_tipTween.parallel().tween_property(tip, "scale", Vector2.ONE * 1.1, 0.2)
	_tipTween.tween_callback(func():
		if _arrow and is_instance_valid(_arrow):
			removeTips())


func getTip() -> NotificationItem:
	return tip


## checkPlayBuyTips(itemId): "TUTORIAL_BUY_ITEM_TIPS" (the item name) at the show / hide button for 10 s with a hand on it, once
func checkPlayBuyTips(itemId: int) -> void:
	var key := str(RoomModule.getInstance().myUserId) + "_play_buy_items_tips"
	if UserData.getBoolFromKey(key, false) or btnQuickBuy == null:
		return
	UserData.setBoolFromKey(key, true)
	var cfg := ItemsManager.getInstance().getItemConfig(itemId)
	var itemName := cfg.getName() if cfg else ""
	if tip == null or not is_instance_valid(tip):
		addTip()
	tip.setLifeTime(10)
	tip.setMessage(Localization.text("TUTORIAL_BUY_ITEM_TIPS").replace("%s", itemName))
	tip.adjustSize()
	showTip()  # the JS tip.y = btnQuickBuy.y - 50 is overwritten by showTip: the tip sits at the show / hide button
	addArrow(btnQuickBuy, Vector2(50, -20), 15)


func removeTips() -> void:
	if tip and is_instance_valid(tip):
		tip.queue_free()
	tip = null
	if _arrow and is_instance_valid(_arrow):
		_arrow.queue_free()
	_arrow = null


func getArrow() -> Node2D:
	return _arrow


## addArrow(node, dpos, rotation): AnimationUtils.createHandTips — a hand tapping the node (room_guideline.png) with a
## pulsing glow (tut_high_light.png); dpos is the hand's offset (Cocos)
func addArrow(desNode: Control, dpos: Vector2, rot: float) -> void:
	if _arrow and is_instance_valid(_arrow):
		_arrow.queue_free()
	var n := Node2D.new()
	n.name = "_arrow"
	CCZOrder.addChild(self, n, 200)  # addChild(_arrow, 200): over the items of the bar and the tip, inside the HUD
	n.position = get_global_transform_with_canvas().affine_inverse() * (desNode.get_global_transform_with_canvas() * (desNode.size * 0.5))
	var glow := Sprite2D.new()
	glow.name = "glow"
	glow.texture = ResMgr.getFrame("tut_high_light.png")
	glow.scale = Vector2.ZERO
	n.add_child(glow)
	var gt := glow.create_tween().set_loops()
	gt.tween_interval(0.5)
	gt.tween_callback(func():
		glow.scale = Vector2.ZERO
		glow.modulate.a = 1.0)
	gt.tween_property(glow, "scale", Vector2.ONE, 0.5)
	gt.parallel().tween_property(glow, "modulate:a", 0.0, 0.5)
	var hand := Sprite2D.new()
	hand.name = "hand"
	hand.texture = ResMgr.getFrame("room_guideline.png")
	hand.centered = false
	if hand.texture:
		var sz := hand.texture.get_size()
		hand.offset = Vector2(-0.25 * sz.x, -(1.0 - 0.5) * sz.y)  # setAnchorPoint(0.25, 0.5) (addArrow overrides 0.85)
	hand.scale = Vector2.ONE * 0.8
	hand.rotation_degrees = rot
	var d := Vector2(dpos.x, -dpos.y)
	hand.position = d
	n.add_child(hand)
	var ht := hand.create_tween().set_loops()
	ht.tween_property(hand, "position", Vector2.ZERO, 0.5)
	ht.tween_property(hand, "position", d, 0.5)
	n.scale = Vector2.ZERO
	n.create_tween().tween_property(n, "scale", Vector2.ONE, 0.15)
	_arrow = n

## MedalShopUI — ported from src/game/medal-shop/ui/MedalShopUI.js (game.MedalShopUI, built in code like the JS)
## Full-screen shop: background, back button, gold / gem / medal frames (+ -> shop / quest), falling title, tip bar
## for equipment / fish tabs, 3 tabs (MedalShopTab) switched by a TripleButtonTab, call-out tip, inventory shortcut
## after a purchase. game.medalShopUI = MedalShopUI.getCurrent().
## Positions follow the JS (Cocos, y up, on the 640 × visible-height layer) converted with _cc().
## TODO(GĐ3): payment shop (gold / gem "+"), EffectTakeItemLayer fly-to-inventory effect, online reward
##            (DailyHUD), out of gold / gem popups opening the shop.
class_name MedalShopUI
extends Control

const DY := 10.0
const DISTANCE_FROM_BOTTOM := 130.0

static var _current: MedalShopUI = null

var _frameMedal: CurrencyFrame
var _frameGold: CurrencyFrame
var _frameDiamond: CurrencyFrame
var _title: TextureRect
var _expTipLayout: ColorRect
var _txtExpTip: Label
var _btnExit: TextureButton
var _btnInventory: TextureButton
var _btnTab: TripleButtonTab
var _itemsTab: MedalShopTab
var _equipmentsTab: MedalShopTab
var _fishSkinTab: MedalShopTab
var _tip: GuiCallOut
var _level := 0
var _items: Array = []
var _tabLoaded := {}
var _firstLoadItems := false
var _elementTopPosY := 0.0
var _isHiding := false


static func getCurrent() -> MedalShopUI:
	return _current if is_instance_valid(_current) else null


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_current = self
	_build()


func _exit_tree() -> void:
	if _current == self:
		_current = null


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide_layer()


## Cocos point (y up) of this full-screen layer -> Godot local
func _cc(p: Vector2) -> Vector2:
	return Vector2(p.x, size.y - p.y)


func _build() -> void:
	if size == Vector2.ZERO:
		size = GameUtils.getWinSize(self)
	var w := size.x
	var h := size.y
	_tabLoaded = {MedalShopData.Tab.ITEMS: false, MedalShopData.Tab.EQUIPMENT: false, MedalShopData.Tab.FISH_SKIN: false}
	# background: Utility.scaleBgrToFull stretches it to the screen (the awning stays at the top on tablets)
	var bg := TextureRect.new()
	bg.texture = load(Res.background_shop) as Texture2D
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# back button: anchor (0, 0.5) at (w / 2 - 295, 130 / 4 + 28)
	_elementTopPosY = h * 0.94 - 35
	_btnExit = _button("btn_exit_blue.png")
	_btnExit.position = _cc(Vector2(w / 2 - 295, DISTANCE_FROM_BOTTOM / 4 + 28)) - Vector2(0, _btnExit.size.y * 0.5)
	_btnExit.pressed.connect(hide_layer)
	# currency frames, anchor (1, 0.5)
	_frameGold = _frame("common_gold.png", _onFrameGoldClicked, Vector2(w * 0.3, _elementTopPosY - 5))
	_frameMedal = _frame("icon_medal.png", _onFrameMedalClicked, Vector2(w * 0.96, _elementTopPosY - 5))
	_frameDiamond = _frame("common_diamond.png", _onFrameDiamondClicked, Vector2(w * 0.63, _elementTopPosY - 5))
	# title
	_title = TextureRect.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.texture = ResMgr.getTexture("title_medal_shop.png")
	if _title.texture:
		_title.size = _title.texture.get_size()
	_title.pivot_offset = _title.size * 0.5
	_title.z_index = 2
	add_child(_title)
	var titleY := _elementTopPosY - 35 - _title.size.y * 0.5 - DY
	_title.position = _cc(Vector2(w * 0.5, titleY)) - _title.size * 0.5
	if _title.size.x > w * 0.85:
		_title.scale = Vector2.ONE * (w * 0.85 / _title.size.x)
	# equipment / aquarium tip bar under the title
	var tipH := 60.0
	_expTipLayout = ColorRect.new()
	_expTipLayout.color = Color("#0085b6")
	_expTipLayout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_expTipLayout.size = Vector2(w, tipH)
	_expTipLayout.z_index = 2
	var tipY := titleY - _title.size.y * 0.5 - tipH / 2
	_expTipLayout.position = _cc(Vector2(w * 0.5, tipY)) - _expTipLayout.size * 0.5
	add_child(_expTipLayout)
	_txtExpTip = Utility.createText("", 28)
	Utility.setTextColor(_txtExpTip, Color.YELLOW)
	_txtExpTip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_expTipLayout.add_child(_txtExpTip)
	# inventory shortcut (shown for 6 s after a purchase)
	_btnInventory = _button("btn_inventory.png")
	_btnInventory.scale = Vector2(0.8, 0.8)
	_btnInventory.position = _cc(Vector2(w * 0.1, h * 0.96)) - _btnInventory.size * 0.5
	_btnInventory.visible = false
	_btnInventory.pressed.connect(func():
		InventoryLayer.showInventoryUI())
	# tabs: top centre under the title (items) / under the tip bar (others), down to 130 px above the bottom
	var itemsTop := titleY - _title.size.y * 0.5 - DY
	var otherTop := tipY - tipH * 0.5 - DY
	_itemsTab = _tab(MedalShopData.Tab.ITEMS, itemsTop)
	_equipmentsTab = _tab(MedalShopData.Tab.EQUIPMENT, otherTop)
	_fishSkinTab = _tab(MedalShopData.Tab.FISH_SKIN, otherTop)
	# triple tab button
	_btnTab = TripleButtonTab.new()
	_btnTab.scale = Vector2(0.85, 0.85)
	_btnTab.position = _cc(Vector2(w * 0.575, 61))
	_btnTab.setText(TripleButtonTab.TAB.LEFT, Localization.text("txt_consumable_items"))
	_btnTab.setText(TripleButtonTab.TAB.MIDDLE, Localization.text("txt_equippable_items"))
	_btnTab.setText(TripleButtonTab.TAB.RIGHT, Localization.text("txt_fish_items"))
	_btnTab.setCallback(TripleButtonTab.TAB.LEFT, activeTab.bind(MedalShopData.Tab.ITEMS))
	_btnTab.setCallback(TripleButtonTab.TAB.MIDDLE, activeTab.bind(MedalShopData.Tab.EQUIPMENT))
	_btnTab.setCallback(TripleButtonTab.TAB.RIGHT, activeTab.bind(MedalShopData.Tab.FISH_SKIN))
	_btnTab.name = "tab_medal_shop"
	_btnTab.setButtonNames("btn_tab_items", "btn_tab_equipment", "btn_tab_fish_skin")
	add_child(_btnTab)
	EventBus.addListenerToNode(self, DailyModule.EVENT_ONLINE_REWARD_CLAIMED, onClamOnlineReward)
	EventBus.addListenerToNode(self, CustomEvent.CLAIM_CLAM, onClaimClam)
	# tip
	_tip = GuiCallOut.create("", GuiCallOut.TYPE_TOP_RIGHT)
	_tip.setFontSize(16 if GC.MARKET in [LangsConfig.CONFIG[LangsConfig.MM], LangsConfig.CONFIG[LangsConfig.TH]] else 20)
	_tip.setFrameOpacity(200)
	_tip.visible = false
	_tip.z_index = 10
	add_child(_tip)


func _button(file: String) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = ResMgr.getTexture(file)
	if b.texture_normal:
		b.size = b.texture_normal.get_size()
	b.pivot_offset = b.size * 0.5
	add_child(b)
	b.button_down.connect(func(): Sound.playSoundEffect(SoundEffects.button_click))
	return b


func _frame(icon: String, onClick: Callable, cocosPos: Vector2) -> CurrencyFrame:
	var f := CurrencyFrame.create("ui_pannel_capsule_small.png", icon, 0.6, onClick)
	f.setFont(Utility.getNumberFont(), 27)
	f.enableOutline(Color8(9, 65, 101), 2)
	f.scale = Vector2(0.95, 0.95)
	f.position = _cc(cocosPos)
	add_child(f)
	return f


func _tab(kind: int, topCocosY: float) -> MedalShopTab:
	var t := MedalShopTab.new(kind)
	t.position = _cc(Vector2(size.x * 0.5, topCocosY))
	t.setListSize(Vector2(size.x * 0.95, topCocosY - DY - DISTANCE_FROM_BOTTOM))
	t.visible = false
	t.z_index = 1
	add_child(t)
	return t


# ──────────────────────── Currency ────────────────────────

func _onFrameGoldClicked() -> void:
	_hideShop()
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)


func _onFrameMedalClicked() -> void:
	_hideShop()
	QuestModule.getInstance().showQuestLayer()


func _onFrameDiamondClicked() -> void:
	_hideShop()
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_DIAMOND)


func _hideShop() -> void:
	var inv := InventoryLayer.getCurrent()
	if inv:
		inv.hide_layer()
	hide_layer()


func setLevel(level: int) -> void:
	_level = level
	for t in [_itemsTab, _equipmentsTab, _fishSkinTab]:
		t.refreshLevelRequired(level)
		t.setLevel(level)


func setMedal(v: float) -> void:
	_frameMedal.setString(MeowUtils.formatNumber(v, 7, true))


func setDiamond(v: float) -> void:
	_frameDiamond.setString(MeowUtils.formatNumber(v, 7, true))


func setGold(v: float) -> void:
	_frameGold.setString(MeowUtils.formatNumber(v, 7, true))


# ──────────────────────── Items / tabs ────────────────────────

func firstLoadItems(items: Array) -> void:
	if items.is_empty() or _firstLoadItems:
		return
	_firstLoadItems = true
	reloadItems(items)


func reloadItems(items: Array) -> void:
	_items = items
	for k in _tabLoaded:
		_tabLoaded[k] = false
	for pair in [[_itemsTab, MedalShopData.Tab.ITEMS], [_equipmentsTab, MedalShopData.Tab.EQUIPMENT],
			[_fishSkinTab, MedalShopData.Tab.FISH_SKIN]]:
		if pair[0].visible:
			pair[0].reloadItems(items)
			_tabLoaded[pair[1]] = true
			break
	updateReddot()


func deActiveAllTabs() -> void:
	_btnTab.deActiveAllTabs()
	for t in [_itemsTab, _equipmentsTab, _fishSkinTab]:
		t.visible = false


func activeTab(tab: int) -> void:
	deActiveAllTabs()
	match tab:
		MedalShopData.Tab.EQUIPMENT:
			_showTab(_equipmentsTab, tab)
			_btnTab.activeTab(TripleButtonTab.TAB.MIDDLE)
			_updateExpTip(true, "txt_shop_equipment_tip")
		MedalShopData.Tab.FISH_SKIN:
			_showTab(_fishSkinTab, tab)
			_btnTab.activeTab(TripleButtonTab.TAB.RIGHT)
			_updateExpTip(true, "txt_shop_aquarium_tip")
		_:
			_showTab(_itemsTab, MedalShopData.Tab.ITEMS)
			_btnTab.activeTab(TripleButtonTab.TAB.LEFT)
			_updateExpTip(false)


func _showTab(t: MedalShopTab, tab: int) -> void:
	if not _tabLoaded.get(tab, false):
		t.reloadItems(_items)
		_tabLoaded[tab] = true
	t.visible = true


func _updateExpTip(v: bool, key: String = "") -> void:
	_expTipLayout.visible = v
	if v:
		_txtExpTip.text = Localization.text(key)
		Utility._settings(_txtExpTip).font_size = 28
		_txtExpTip.remove_meta(&"_defaultFontSize")
		TextUtils.fitTextWidth(_txtExpTip, size.x - 10)


func _activeTabNode() -> MedalShopTab:
	for t in [_itemsTab, _equipmentsTab, _fishSkinTab]:
		if t.visible:
			return t
	return null


func getItemById(id: int) -> MedalShopItemUI:
	var t := _activeTabNode()
	return t.getItemById(id) if t else null


func scrollToItem(itemId: int) -> void:
	get_tree().create_timer(0.4).timeout.connect(func():
		var t := _activeTabNode()
		if t:
			t.scrollToItemId(itemId))


func reloadItem(item: MedalShopData.Item) -> void:
	if item == null:
		return
	var ui := getItemById(item.getId())
	if ui:
		ui.setCountdown(item.getCountdown())
		ui.setRedDotVisisble(item.haveRedDot(_level))


func updateReddot() -> void:
	var C := ItemConstants.CATEGORY
	var im := ItemsManager.getInstance()
	var tabItems := false
	var tabEquip := false
	var tabFish := false
	for item in _items:
		if not item.haveRedDot(_level):
			continue
		var id: int = item.getItemId()
		if im.checkItemGroup(id, ItemConstants.GROUP.CONSUMABLE):
			tabItems = true
		if im.checkItemCategory(id, C.WING) or im.checkItemCategory(id, C.GUN_SKIN):
			tabEquip = true
		if im.checkItemCategory(id, C.FISH_SKIN):
			tabFish = true
	_btnTab.setReddotVisible(TripleButtonTab.TAB.LEFT, tabItems)
	_btnTab.setReddotVisible(TripleButtonTab.TAB.MIDDLE, tabEquip)
	_btnTab.setReddotVisible(TripleButtonTab.TAB.RIGHT, tabFish)


## onClamOnlineReward(gold): coins fly to the gold frame, the free gift counts down again
func onClamOnlineReward(reward) -> void:
	spawnGold(int(reward))
	updateOnlineRewardState()
	updateReddot()


func updateOnlineRewardState() -> void:
	var info := DailyModuleData.getInstance().getDailyOnlineReward()
	var item := getItemById(ItemConstants.ITEM_ID.ONLINE_REWARD)
	if item and info:
		item.setAmount(info.getGold())
		item.setCountdown(info.getRemainTime())
		item.setRedDotVisisble(info.getRemainTime() <= 0)


func spawnGold(goldAmount: int) -> void:
	var win := GameUtils.getWinSize(self)
	var toPos := _frameGold.getIconPosition()
	var n := goldAmount if goldAmount < 10 else 10 + floori(sqrt(sqrt(minf(goldAmount, 100000))))
	ActionUtils.collectItems(self, "", GameUtils.getAnimFrames(ItemConstants.ITEM_ID.GOLD), n, win * 0.5, toPos,
		Callable(), 1.0, null, Vector2(75, 75), func():
			setGold(LobbyModule.getInstance().getMyUserInfo().get("gold", 0)))


## CLAIM_CLAM with gifts: the clam opens over the shop (DailyHUD.openClam), the gifts fly to the counters
func onClaimClam(cmd) -> void:
	if cmd == null or cmd.gifts.is_empty():
		return
	var clamId: int = cmd.clamId if cmd.clamId != null else DailyModuleData.CLAM_TYPE_1
	ClamOpenEffect.play(self, clamId, cmd.gifts, 2.0, Callable(), getItemDesPosition)


## where a claimed item flies: its currency frame (Cocos world point)
func getItemDesPosition(itemId: int) -> Vector2:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			return _frameGold.getIconPosition()
		ItemConstants.ITEM_ID.GEM:
			return _frameDiamond.getIconPosition()
		ItemConstants.ITEM_ID.MEDAL:
			return _frameMedal.getIconPosition()
	var win := GameUtils.getWinSize(self)
	return Vector2(win.x * 0.5, 0)


# ──────────────────────── Buy results ────────────────────────

func onBuyItemSuccess(id: int, _amount: int) -> void:
	showNotifyBuySuccess(id)
	showBtnInventory()


## SystemModule.notifyBot(message): a toast
func showNotifyBuySuccess(id: int) -> void:
	var itemId := MedalShopData.getInstance().shopId2ItemId(id)
	var config := ItemsManager.getInstance().getItemConfig(itemId)
	if config == null:
		return
	var msg := Localization.text("TXT_TAKE_GIFT_SUCCESS") if itemId == ItemConstants.ITEM_ID.ONLINE_REWARD \
		else Localization.text("TXT_BUY_ITEM_SUCCESS").replace("@itemName@", config.getName())
	GuiSystemToast.showSystemToast(msg)


func onBuyItemFailed(returnCode: int, id: int) -> void:
	var unit := MedalShopData.getInstance().getPriceUnit(id)
	if returnCode == MedalShopData.BUY_FAILED_NOT_ENOUGH_MEDAL:
		if unit == ItemConstants.ITEM_ID.GOLD:
			PopupManager.showPopupOutOfGold(hide_layer)
			return
		if unit == ItemConstants.ITEM_ID.GEM:
			PopupManager.showPopupOutOfGem(hide_layer)
			return
	var itemId := MedalShopData.getInstance().shopId2ItemId(id)
	var msg := MedalShopData.getBuyResultMessage(returnCode, itemId)
	var okFunc := _onFrameMedalClicked if returnCode == MedalShopData.BUY_FAILED_NOT_ENOUGH_MEDAL else Callable()
	PopupManager.showPopupInform(msg, "emo_6.png", false, "popup_medal_shop_buy_result", okFunc)


func showBtnInventory() -> void:
	_btnInventory.visible = true
	_btnInventory.modulate.a = 0.0
	var t := _btnInventory.create_tween()
	t.tween_property(_btnInventory, "modulate:a", 1.0, 0.2)
	t.tween_interval(6)
	t.tween_property(_btnInventory, "modulate:a", 0.0, 0.2)
	t.tween_callback(func():
		_btnInventory.visible = false
		_btnInventory.modulate.a = 1.0)


# ──────────────────────── Show / hide / tip ────────────────────────

## show(): fade in, the title / frames / inventory button fall 250 px (staggered)
func show_layer() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.1)
	var dy := 250.0
	var d := 0.4 * 1.2
	for pair in [[_title, 0.0], [_frameGold, 0.3], [_frameDiamond, 0.4], [_frameMedal, 0.5]]:
		var n: CanvasItem = pair[0]
		var y0: float = n.position.y
		n.position.y = y0 - dy
		var t := n.create_tween()
		t.tween_interval(pair[1])
		t.tween_property(n, "position:y", y0 + 10, d)
		t.tween_property(n, "position:y", y0 - 10, d * 0.25)
		t.tween_property(n, "position:y", y0, d * 0.2)


func hide_layer() -> void:
	if _isHiding:
		return
	_isHiding = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.2)
	t.tween_callback(queue_free)


func showTip(worldPos: Vector2, tip: String, autoHideTime: float = -1) -> void:
	_tip.setString(tip)
	var p := GameUtils.toLocal(self, worldPos)
	_tip.position = p
	_tip.setType(GuiCallOut.TYPE_TOP_RIGHT if p.x <= size.x * 0.5 else GuiCallOut.TYPE_TOP_LEFT)
	_tip.show_callout(autoHideTime)


func hideTip() -> void:
	_tip.hide_callout()

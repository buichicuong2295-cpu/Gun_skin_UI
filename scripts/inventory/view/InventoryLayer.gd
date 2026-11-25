## InventoryLayer — ported from src/game/inventory/view/InventoryLayer.js (layout Ccs.InventoryLayer)
## Full-screen inventory: shop background, falling title, bottom bar (back + group tabs), one tab per group laid out
## between the title and the bottom bar, call-out tip. game.inventoryUI = InventoryLayer.getCurrent().
## Shown by LobbyModule.showInventoryUI -> InventoryLayer.showInventoryUI().
## Aquarium tab: FishSkinTabUI (full screen, z 3 under the bottom bar).
## Entering clears the INVENTORY unlock-feature red dot.
## TODO(GĐ3): latest bought group from the medal shop.
class_name InventoryLayer
extends BaseNode

const DY := 10.0  # distance between button back and title

static var _current: InventoryLayer = null

var _consumableItemTab: InventoryConsumableTabUI = null
var _equippableItemTab: InventoryEquipableTabUI = null
var _voucherTab: InventoryVoucherTabUI = null
var _fishSkinTab: FishSkinTabUI = null
var _currActiveTab = null
var _tabLoaded := {}
var _tip: GuiCallOut = null
var _isHiding := false


static func getCurrent() -> InventoryLayer:
	return _current if is_instance_valid(_current) else null


## LobbyModule.showInventoryUI: one layer on the running scene (inventory refreshed first)
static func showInventoryUI() -> InventoryLayer:
	if PrototypeQA.enabled():
		PrototypeQA.open_wardrobe()
		return null
	var scene := PopupManager.getParentForPopup()
	if scene == null:
		return null
	var layer := scene.get_node_or_null("inventory_ui") as InventoryLayer
	if layer == null:
		layer = InventoryLayer.new()
		layer.name = "inventory_ui"
		layer.z_index = PopupManager.POPUP_ZORDER
		scene.add_child(layer)
	layer.show_layer()
	layer.reload()
	layer.activeTab(ItemConstants.GROUP.CONSUMABLE)
	return layer


## ItemsManager.getFindMoreFunc(getItemFromFeature(id), id): where to get more of an item
## TODO(GĐ4): guild quest (see ItemsManager.getItemFromFeature)
static func getFindMoreFunc(itemId: int) -> Callable:
	return ItemsManager.getFindMoreFunc(ItemsManager.getInstance().getItemFromFeature(itemId), itemId)


func _add_pearl_wardrobe_button() -> void:
	var button := Button.new()
	button.text = "Skin sự kiện"
	button.add_theme_font_size_override("font_size", 18)
	add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -164
	button.offset_right = -14
	button.offset_top = 88
	button.offset_bottom = 130
	button.pressed.connect(func():
		load("res://scenes/event/skin_puzzle_demo/lobby_icon.gd").open_collection_shop(null, true))


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Ccs.InventoryLayer)
	mouse_filter = Control.MOUSE_FILTER_STOP  # the layer takes every touch (hides the tip)
	_initStates()
	_initData()


func _ready() -> void:
	_current = self
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.INVENTORY, false)
	var lobby := ScreenMgr.getCurrScreen()
	if lobby is LobbyLayer:
		(lobby as LobbyLayer).refreshReddotInventory()
	_addTabs()
	_addTip()
	if (PrototypeQA.enabled() or (OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX)):
		_add_pearl_wardrobe_button()
	# LobbyModule.cmdReceiveInventory -> game.inventoryUI.reload(itemSet)
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_UPDATED, func(_v): reload())
	gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			hideTip())


func _exit_tree() -> void:
	if _current == self:
		_current = null
	InventoryManager.getInstance().resetNew()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide_layer()


func _initStates() -> void:
	var bg: TextureRect = ui("_imgBg")
	var tex := load(Res.background_shop) as Texture2D
	if tex:
		bg.texture = tex
	UIUtils.loadTexture(ui("_title"), "title_inventory.png")
	# the bottom bar and its buttons stay above the tabs
	var bottom: Control = ui("_imgBgBottom")
	bottom.z_index = 4


func _initData() -> void:
	_tabLoaded = {ItemConstants.GROUP.CONSUMABLE: false, ItemConstants.GROUP.EQUIPABLE: false,
		ItemConstants.GROUP.AQUARIUM: false, ItemConstants.GROUP.VOUCHER: false}


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnBack"):
		hide_layer()
	elif sender == ui("_btnConsumable"):
		activeTab(ItemConstants.GROUP.CONSUMABLE)
	elif sender == ui("_btnEquipable"):
		activeTab(ItemConstants.GROUP.EQUIPABLE)
	elif sender == ui("_btnVoucher"):
		activeTab(ItemConstants.GROUP.VOUCHER)
	elif sender == ui("_btnAquarium"):
		activeTab(ItemConstants.GROUP.AQUARIUM)


## tabs fill the height between the title and the bottom bar, bottom centre on top of the bar
func _addTabs() -> void:
	var title: Control = ui("_title")
	var bottom: Control = ui("_imgBgBottom")
	var w := size.x
	var titleTop := title.position.y + title.pivot_offset.y  # Godot y of the title's anchor (its top)
	var height := (size.y - titleTop) - title.size.y - DY * 2 - bottom.size.y
	_consumableItemTab = InventoryConsumableTabUI.new(w, height)
	_consumableItemTab.position = Vector2(w * 0.5, size.y - bottom.size.y)
	_consumableItemTab.visible = false
	_consumableItemTab.z_index = 1
	add_child(_consumableItemTab)
	_equippableItemTab = InventoryEquipableTabUI.new(w, height)
	_equippableItemTab.position = _consumableItemTab.position
	_equippableItemTab.visible = false
	_equippableItemTab.z_index = 1
	add_child(_equippableItemTab)
	# full screen, over the title (z 3), under the bottom bar (z 4)
	_fishSkinTab = FishSkinTabUI.new()
	_fishSkinTab.name = "_fishSkinTab"
	_fishSkinTab.visible = false
	_fishSkinTab.z_index = 3
	add_child(_fishSkinTab)
	_voucherTab = InventoryVoucherTabUI.new(w, height)
	_voucherTab.position = _consumableItemTab.position
	_voucherTab.visible = false
	_voucherTab.z_index = 1
	add_child(_voucherTab)
	# the bottom bar (z 4) also takes the taps first: input follows the tree order, not z_index, and the full-screen
	# aquarium tab (added after the layout) ate the tab buttons' taps (no way back from "Hồ cá")
	bottom.owner = null
	bottom.reparent(self)
	move_child(bottom, -1)


func _hideAllTabs() -> void:
	_consumableItemTab.visible = false
	_equippableItemTab.visible = false
	_voucherTab.visible = false
	_fishSkinTab.visible = false
	for g in [ItemConstants.GROUP.CONSUMABLE, ItemConstants.GROUP.EQUIPABLE, ItemConstants.GROUP.AQUARIUM, ItemConstants.GROUP.VOUCHER]:
		_processTab(g, false)


func _processTab(tabId: String, isActive: bool) -> void:
	var pairs := {ItemConstants.GROUP.EQUIPABLE: ["_btnEquipable", "_txtEquipable"],
		ItemConstants.GROUP.CONSUMABLE: ["_btnConsumable", "_txtConsumable"],
		ItemConstants.GROUP.AQUARIUM: ["_btnAquarium", "_txtAquarium"],
		ItemConstants.GROUP.VOUCHER: ["_btnVoucher", "_txtVoucher"]}
	if not pairs.has(tabId):
		return
	var btn: BaseButton = ui(pairs[tabId][0])
	var text: Label = ui(pairs[tabId][1])
	btn.disabled = isActive
	Utility.setTextColor(text, Color("#FFFFFF") if isActive else Color("#137ED8"))
	Utility.setOutline(text, Color("#137ED8") if isActive else Color("#27304E"), 1)


func activeTab(tabId: String) -> void:
	hideTip()
	_hideAllTabs()
	var tabHeight := 0.0
	if tabId == ItemConstants.GROUP.EQUIPABLE:
		if not _tabLoaded.get(tabId, false):
			_equippableItemTab.reload(InventoryUtils.getInventoryEquipItems())
			_equippableItemTab.equip(ItemSet.getMine())
			_tabLoaded[tabId] = true
		_equippableItemTab.visible = true
		_equippableItemTab.show_tab()
		_currActiveTab = _equippableItemTab
		tabHeight = _equippableItemTab.getTabSize().y
	elif tabId == ItemConstants.GROUP.AQUARIUM:
		if not _tabLoaded.get(tabId, false):
			_reloadFishSkinTab()
			equip(ItemSet.getMine())
			_tabLoaded[tabId] = true
		_fishSkinTab.visible = true
		_currActiveTab = _fishSkinTab
	elif tabId == ItemConstants.GROUP.VOUCHER:
		if not _tabLoaded.get(tabId, false):
			_voucherTab.reload(GiftVoucherManager.getInstance().getTotalVouchers())
			_tabLoaded[tabId] = true
		_voucherTab.visible = true
		_voucherTab.show_tab()
		_currActiveTab = _voucherTab
		tabHeight = _voucherTab.getTabSize().y
	else:
		# CONSUMABLE (and the default)
		if not _tabLoaded.get(ItemConstants.GROUP.CONSUMABLE, false):
			_consumableItemTab.reload(InventoryUtils.getInventoryConsumableItems())
			_tabLoaded[ItemConstants.GROUP.CONSUMABLE] = true
		_consumableItemTab.visible = true
		_consumableItemTab.show_tab()
		_currActiveTab = _consumableItemTab
		tabId = ItemConstants.GROUP.CONSUMABLE
		tabHeight = _consumableItemTab.getTabSize().y
	_processTab(tabId, true)
	# _imgBgPreview.height = winH - tabHeight - bottom height + 100
	var preview: Control = ui("_imgBgPreview")
	preview.offset_bottom = preview.offset_top + (size.y - tabHeight - (ui("_imgBgBottom") as Control).size.y + 100)


## reload(itemSet): every loaded tab is rebuilt on next activation, the visible one now
func reload() -> void:
	for k in _tabLoaded:
		_tabLoaded[k] = false
	if _consumableItemTab and _consumableItemTab.visible:
		_consumableItemTab.reload(InventoryUtils.getInventoryConsumableItems())
		_tabLoaded[ItemConstants.GROUP.CONSUMABLE] = true
		_consumableItemTab.show_tab()
	if _equippableItemTab and _equippableItemTab.visible:
		_equippableItemTab.reload(InventoryUtils.getInventoryEquipItems())
		_tabLoaded[ItemConstants.GROUP.EQUIPABLE] = true
		_equippableItemTab.show_tab()
	if _voucherTab and _voucherTab.visible:
		_voucherTab.reload(GiftVoucherManager.getInstance().getTotalVouchers())
		_tabLoaded[ItemConstants.GROUP.VOUCHER] = true
		_voucherTab.show_tab()
	if _fishSkinTab and _fishSkinTab.visible:
		_reloadFishSkinTab()
		_tabLoaded[ItemConstants.GROUP.AQUARIUM] = true
	equip(ItemSet.getMine())


## the fish skins I own, else every fish with its default skin
func _reloadFishSkinTab() -> void:
	var aquariumItems := InventoryUtils.getInventoryAquariumItems()
	if aquariumItems.size() > 0:
		_fishSkinTab.reload(aquariumItems)
	else:
		_fishSkinTab.loadDefault()


## game.inventoryUI.showVoucherInfo(info)
func showVoucherInfo(info: GiftVoucherManager.Info) -> void:
	if _voucherTab:
		_voucherTab.showVoucherInfo(info)


func getVoucherTab() -> InventoryVoucherTabUI:
	return _voucherTab


func equip(itemSet: ItemSet) -> void:
	if itemSet == null:
		return
	if _fishSkinTab:
		_fishSkinTab.equip(itemSet)
	if _equippableItemTab:
		_equippableItemTab.equip(itemSet)


func equipFromFittingRoom(itemId: int) -> void:
	_equippableItemTab.equipFromFittingRoom(itemId)


func onEquipResponse(returnCode: int, itemSet: ItemSet) -> void:
	if returnCode == InventoryNetworkHandler.RETURN_CODE_EQUIP_SUCCESS:
		equip(itemSet)


## show(): fade in 0.4 s, the title falls 250 px
func show_layer() -> void:
	var dy := 250.0
	var duration := 0.4
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, duration)
	var title: Control = ui("_title")
	var y0 := title.position.y
	title.position.y = y0 - dy
	# meow.cc.actionMaker.falldown(duration * 1.2, dy)
	var d := duration * 1.2
	var t := title.create_tween()
	t.tween_property(title, "position:y", y0 + 10, d)
	t.parallel().tween_property(title, "scale", Vector2(1.1, 0.9), d * 0.25).set_delay(d * 0.75)
	t.tween_property(title, "position:y", y0 - 10, d * 0.25)
	t.parallel().tween_property(title, "scale", Vector2(0.99, 0.99), d * 0.25)
	t.tween_property(title, "position:y", y0, d * 0.2)
	t.tween_callback(func(): title.scale = Vector2.ONE)


## hide(callback): fade out and remove; callback right away (JS order); the equipped set is sent
func hide_layer(callback: Callable = Callable()) -> void:
	if _isHiding:
		return
	_isHiding = true
	InventoryNetworkHandler.getInstance().sendEquipRequest(ItemSet.getMine().getItemIds())
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.2)
	t.tween_callback(queue_free)
	if callback.is_valid():
		callback.call()


func showItemInfo(itemId: int) -> void:
	_consumableItemTab.showItemInfo(itemId)


func _addTip() -> void:
	_tip = GuiCallOut.create("", GuiCallOut.TYPE_TOP_RIGHT)
	_tip.setFontSize(16 if GC.MARKET in [LangsConfig.CONFIG[LangsConfig.MM], LangsConfig.CONFIG[LangsConfig.TH]] else 20)
	_tip.visible = false
	_tip.z_index = 10
	add_child(_tip)


## showTip(position (Cocos world), tip, opacity)
func showTip(position_: Vector2, tip: String, opacity: int = -1) -> void:
	_tip.setString(tip)
	var p := GameUtils.toLocal(self, position_)
	_tip.position = p
	_tip.setType(GuiCallOut.TYPE_TOP_RIGHT if p.x <= size.x * 0.5 else GuiCallOut.TYPE_TOP_LEFT)
	if opacity >= 0:
		_tip.setFrameOpacity(opacity)
	_tip.show_callout()


func hideTip() -> void:
	if is_instance_valid(_tip) and _tip.visible:
		_tip.hide_callout()

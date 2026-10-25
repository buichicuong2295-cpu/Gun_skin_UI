## CheatMenu — ported from src/game/cheat/views/CheatMenu.js (layout Ccs.CheatMenu)
## The developer cheat popup (non-live): a scrolling list of collapsible sections — quick buttons (tutorial, endless
## boss skip, disconnect), raw command, profile (gold / gem / medal / level add or set, quick values, quests, new day,
## guild unlock, remove device, assistive touch, IAP cheat flag, offers, cache, FPS, membership, piggy voucher, web pay
## A/B), item (picker by category tabs, set / add amount), event token (picker, add), server (address / dev / sandbox /
## live / happy), global country ip, Telegram chat id, map saga, a script box (GDScript Expression instead of JS eval).
## Not ported (Cocos / native only): LogLayer, PerformanceMonitor, restartVM (toasts say so / no-op).
class_name CheatMenu
extends PopupBehavior

const LIST_MARGIN := 5.0  # ccui.ListView item margin of the layout
const CELL_SIZE := Vector2(120, 120)  # cellSizeForTable
const TABLE_COLUMNS := 5
const TABLE_MARGIN := 5.0
const TOKEN_CELL := 80.0
const TOKEN_COLUMNS := 5
const TOKEN_MARGIN := 12.0
const IID := ItemConstants.ITEM_ID
const CAT := ItemConstants.CATEGORY
const COUNTRIES := {"IN": LangsConfig.IN, "ID": LangsConfig.ID, "RU": LangsConfig.RU, "MY": LangsConfig.MY,
	"GL": LangsConfig.GL, "SA": LangsConfig.SA, "KW": LangsConfig.KW, "AE": LangsConfig.AE, "EG": LangsConfig.EG,
	"TR": LangsConfig.TR, "PK": LangsConfig.PK, "KH": LangsConfig.KH, "LA": LangsConfig.LA, "TH": LangsConfig.TH,
	"PH": LangsConfig.PH}

static var selectedPropertyIdx := 0

var _manager: CheatModule = null
var _listView: ScrollList = null
var _editBoxCmd: LineEdit = null
var _editBoxVoucherCmd: LineEdit = null
var _editBoxCustomValue: LineEdit = null
var _editBoxItem: LineEdit = null
var _editBoxToken: LineEdit = null
var _editBoxAddress: LineEdit = null
var _editBoxIP: LineEdit = null
var _editBoxScript: LineEdit = null
var _editBoxChatId: LineEdit = null
var _customValue = null  # editBox.__value: the quick value picked (null = none, 0 = typed by hand)
var _selectedPropertyIdx := 0
var _listPropertyWidgets: Array = []
var _propertyNames := ["Gold", "Gem", "Sò", "Xu", "Level"]
var _itemSelectedId := 0
var _tokenSelectedId: int = IID.EVT04_TOKEN
var _selectedItemTabIdx := -1
var _selectItemBtnTabs: Array = []
var _itemIdsByCategory := {}
var _itemIds: Array = []
var _tableViewItems: ScrollList = null
var _gridViewToken: ScrollList = null
var _collapses: Dictionary = {}  # header name -> CollapseHelper
var _exitCallback := Callable()


static func create() -> CheatMenu:
	return CheatMenu.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.CheatMenu)
	name = "CheatMenu"


func _ready() -> void:
	super()
	_initPopup()
	_initCCS()
	_initDeviceId()
	_initCmd()
	_initVoucherCmd()
	_initProfile()
	_initServer()
	_initGlobalCountry()
	_initScript()
	_initItem()
	_initLayoutSelect()
	_initLayoutSelectToken()
	_initCollapseHelper()


func ovr_rootNode() -> Control:
	return ui("_layoutPopup")


func _initCCS() -> void:
	_selectItemBtnTabs = []
	for i in range(1, 8):
		_selectItemBtnTabs.append(ui("_btnTab%d" % i))
	# _layoutPopup at the window centre, 50 lower
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	(ui("_layoutPopup") as Control).position.y += 50
	(ui("_layoutPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_listView = CheatMenuUtils.listViewToScrollList(ui("_listView"), LIST_MARGIN)


func _initClickedEvents(child: Control, onClicked: Callable) -> void:
	if child == null:
		return
	CheatMenuUtils.onTap(child, onClicked)


func _row(path: String) -> Control:
	return ui(path) as Control


# ──────────────────────── Sections ────────────────────────

func _initDeviceId() -> void:
	(ui("_txtDeviceId") as Label).text = "Device ID: " + OS.get_unique_id()


func _initCmd() -> void:
	_editBoxCmd = CheatMenuUtils.addEditbox(ui("_layoutBoxCmd"), ui("_txtCmd"), "Ex. add_item;10001;100")
	_editBoxCmd.text_submitted.connect(func(_t): _onSendCmdPressed())
	_initClickedEvents(ui("_layoutSendCmd"), _onSendCmdPressed)


## the piggy voucher login day box (_layoutVoucherCmd: needs the regenerated CheatMenu layout)
func _initVoucherCmd() -> void:
	if not hasUi("_layoutBoxVoucherCmd") or not hasUi("_txtVoucherCmd"):
		return
	_editBoxVoucherCmd = CheatMenuUtils.addEditbox(ui("_layoutBoxVoucherCmd"), ui("_txtVoucherCmd"), "Input day in month (ex: 15)")
	if hasUi("_layoutSendVoucherCmd"):
		_initClickedEvents(ui("_layoutSendVoucherCmd"), _onSendVoucherCmdPressed)


func _onSendVoucherCmdPressed() -> void:
	var day := _editBoxVoucherCmd.text if _editBoxVoucherCmd else ""
	if day != "":
		_manager.sendCmd("piggyvoucherreset")
		_manager.sendCmd("piggyvoucherlogin;" + day)


func _initProfile() -> void:
	_editBoxCustomValue = CheatMenuUtils.addEditbox(ui("_layoutBoxCustomValue"), ui("_txtCustomValue"), "Ex. 100 or 1e4")
	_editBoxCustomValue.text_changed.connect(func(_t): editBoxReturn(_editBoxCustomValue))
	_listPropertyWidgets = (ui("_listViewProperty") as Control).get_children()
	for i in _listPropertyWidgets.size():
		CheatMenuUtils.onTap(_listPropertyWidgets[i], _setLayoutPropertySelected.bind(i))
	_setLayoutPropertySelected(selectedPropertyIdx)
	for widget in (ui("_listViewPropertyQuickValue") as Control).get_children():
		CheatMenuUtils.onTap(widget, func():
			var valueStr: String = (widget.get_node("_txtValue") as Label).text
			_customValue = _abbreviateStringToValue(valueStr)
			_updateEditBoxCustomValueString())

	# tut
	_initClickedEvents(ui("_layoutTutorialFreemode"), func():
		TutorialData.getInstance().sendTutorialFinish()
		_close())
	_initClickedEvents(ui("_layoutTutorialNew"), func(): _manager.sendCmd("tutorialflow;new"))
	_initClickedEvents(ui("_layoutTutorialOld"), func(): _manager.sendCmd("tutorialflow;old"))
	_initClickedEvents(ui("_layoutTutorialCoupon"), func(): _manager.sendCmd("tutorialcoupon;1"))
	_initClickedEvents(ui("_layoutTutorialDisconnect"), func(): Net.disconnectServer(true))  # NetworkConnector.disconnect(true)
	_initClickedEvents(ui("_layoutEndlessBoss"), func():
		var step := EndlessBossManager.getInstance().getData().getStepFinished()
		EndlessBossManager.getInstance().skip(step))

	_initClickedEvents(ui("_layoutAddPropertyValue"), _onAddPropertyValuePressed)
	_initClickedEvents(ui("_layoutSetPropertyValue"), _onSetPropertyValuePressed)
	_initClickedEvents(ui("_layoutFinishQuests"), _onFinishQuestsPressed)
	_initClickedEvents(ui("_layoutNewDay"), _onNewDayPressed)
	_initClickedEvents(ui("_layoutAssistiveTouch"), _onAssistiveTouchPressed)
	_initClickedEvents(ui("_layoutRemoveDevice"), _onRemoveDevicePressed)
	_initClickedEvents(ui("_layoutUnlockGuild"), _onUnlockGuildPressed)
	_initClickedEvents(ui("_layoutPay"), _onPayPressed)
	_initClickedEvents(ui("_layoutOffer"), _onOfferZLPPressed)
	_initClickedEvents(ui("_layoutLog"), _onLayoutLogPressed)
	_initClickedEvents(ui("_layoutShowFPS"), _onLayoutShowFPSPressed)
	_initClickedEvents(ui("_layoutShowPerformance"), _onLayoutShowPerformancePressed)
	_initClickedEvents(ui("_layoutPiggyVoucher"), _onLayoutPiggyVoucherPressed)
	for pair in [["_layoutVoucher_1", 1], ["_layoutVoucher_11", 2], ["_layoutVoucher_21", 3]]:
		if hasUi(pair[0]):
			_initClickedEvents(ui(pair[0]), _onLayoutPiggyVoucherPhasePressed.bind(pair[1]))
	_initClickedEvents(ui("_layoutMemshipReset"), _onLayoutMemshipResetPressed)
	_initClickedEvents(ui("_layoutMapAquarium"), _onLayoutMapAquariumPressed)
	_initClickedEvents(ui("_layoutClearCache"), _onLayoutClearCachePressed)
	if hasUi("_layoutClearBC"):  # (not in the current layout)
		_initClickedEvents(ui("_layoutClearBC"), _onLayoutClearBCPressed)
	_initClickedEvents(ui("_layoutMemshipReset4"), _onLayoutMemshipReset4Pressed)
	_initClickedEvents(ui("_layoutSetChatId"), _onSetChatIdPressed)
	_initClickedEvents(ui("_layoutUseDefaultChatId"), _onUseDefaultChatIdPressed)
	_initClickedEvents(ui("_layoutABWebPay"), _onABWebPayPressed)
	_initClickedEvents(ui("_layoutRestartVM"), _onRestartVMPressed)
	_updateTextFPS()
	_updateTextPerformance()
	_updateABWebPayText()
	_updateTextClearBC()
	# the broadcast queue fills from the server while the menu is open
	var bcTimer := Timer.new()
	bcTimer.wait_time = 0.5
	bcTimer.autostart = true
	bcTimer.timeout.connect(_updateTextClearBC)
	add_child(bcTimer)

	# Tele ChatID
	_editBoxChatId = CheatMenuUtils.addEditbox(ui("_layoutBoxChatId"), ui("_txtChatId"), "Ex. 198989898")
	var teleChatId := CheatModule.getInstance().getTeleChatId()
	if teleChatId == "":
		teleChatId = CheatModule.getInstance().getDefaultChatId()
	_editBoxChatId.text = teleChatId


func _setLayoutPropertySelected(idx: int) -> void:
	_selectedPropertyIdx = idx
	selectedPropertyIdx = idx
	for i in _listPropertyWidgets.size():
		var imgBg := (_listPropertyWidgets[i] as Node).get_node_or_null("_img") as Control
		if imgBg:
			imgBg.visible = i == _selectedPropertyIdx
	_updateEditBoxCustomValueString()


func _updateEditBoxCustomValueString() -> void:
	if _customValue == null:
		return
	var propertyName: String = _propertyNames[_selectedPropertyIdx] if _selectedPropertyIdx < _propertyNames.size() else ""
	_editBoxCustomValue.text = MeowUtils.formatNumber(_customValue, 18) + " " + propertyName


## the user typed in the custom value box: the quick value is dropped
func editBoxReturn(editBox: LineEdit) -> void:
	if editBox != _editBoxCustomValue:
		return
	_customValue = 0


func _initItem() -> void:
	setItem(IID.BUFF_25)
	_editBoxItem = CheatMenuUtils.addEditbox(ui("_layoutBoxItem"), ui("_txtItem"), "Ex. 1000")
	_editBoxItem.text = "1"  # Default is 1
	_editBoxToken = CheatMenuUtils.addEditbox(ui("_layoutBoxToken"), ui("_txtToken"), "Ex. 1000")
	_editBoxToken.text = "1"
	_initClickedEvents(ui("_layoutImageItem"), _onItemPressed)
	_initClickedEvents(ui("_layoutSetItem"), _onSetItemPressed)
	_initClickedEvents(ui("_layoutAddItem"), _onAddItemPressed)
	_initClickedEvents(ui("_layoutImageToken"), _onEventTokenPressed)
	_initClickedEvents(ui("_layoutAddToken"), _onAddEventTokenPressed)


func setItem(itemId: int) -> void:
	if not CheatMenuUtils.setIcon(ui("_imgItem"), ItemUtils.getItemImage(itemId), 90, 90):
		return
	_itemSelectedId = itemId


func setToken(tokenId: int) -> void:
	if not CheatMenuUtils.setIcon(ui("_imgToken"), ItemUtils.getItemImage(tokenId), 75, 75):
		return
	_tokenSelectedId = tokenId


func getItemSelectedId() -> int: return _itemSelectedId
func getTokenSelectedId() -> int: return _tokenSelectedId


func _initServer() -> void:
	_editBoxAddress = CheatMenuUtils.addEditbox(ui("_layoutAddress"), ui("_txtAddress"), "Ex.192.168.5.1:1025")
	_initClickedEvents(ui("_layoutConnect"), _onConnectPressed)
	_initClickedEvents(ui("_layoutDev"), _onDevPressed)
	_initClickedEvents(ui("_layoutSandbox"), _onSandboxPressed)
	_initClickedEvents(ui("_layoutLive"), _onLivePressed)
	_initClickedEvents(ui("_layoutHappy"), _onHappyPressed)


func _initGlobalCountry() -> void:
	_editBoxIP = CheatMenuUtils.addEditbox(ui("_layoutIP"), ui("_txtIP"), "Ex.1.10.10.1")
	_initClickedEvents(ui("_layoutChange"), _onChangeIP)
	for code in ["IN", "ID", "RU", "MY", "GL", "SA", "KW", "AE", "EG", "TR", "PK", "KH", "LA", "TH", "PH"]:
		_initClickedEvents(ui("_layout" + code), _onCountryPressed.bind(code))


func _initScript() -> void:
	_editBoxScript = CheatMenuUtils.addEditbox(ui("_layoutBoxScript"), ui("_txtScript"), "Expression. Ex: print(\"\")")
	_editBoxScript.max_length = 1000
	_initClickedEvents(ui("_layoutRunScript"), _onRunScriptPressed)


func _initCollapseHelper() -> void:
	_collapses["_layoutCmdHeader"] = CollapseHelper.create(ui("_layoutCmdHeader"), ui("_layoutCmd"), _listView).expand()
	_collapses["_layoutProfileHeader"] = CollapseHelper.create(ui("_layoutProfileHeader"), ui("_layoutProfile"), _listView).expand()
	_collapses["_layoutItemHeader"] = CollapseHelper.create(ui("_layoutItemHeader"), ui("_layoutItem"), _listView).expand()
	_collapses["_layoutTokenHeader"] = CollapseHelper.create(ui("_layoutTokenHeader"), ui("_layoutToken"), _listView).expand()
	_collapses["_layoutMapSagaHeader"] = CollapseHelper.create(ui("_layoutMapSagaHeader"), ui("_layoutMapSaga"), _listView)
	if hasUi("_layoutVoucherCmdHeader") and hasUi("_layoutVoucherCmd"):
		_collapses["_layoutVoucherCmdHeader"] = CollapseHelper.create(ui("_layoutVoucherCmdHeader"), ui("_layoutVoucherCmd"), _listView).expand()
	_collapses["_layoutGlobalCountryHeader"] = CollapseHelper.create(ui("_layoutGlobalCountryHeader"), ui("_layoutGlobalCountry"), _listView)


func getCollapseHelper(headerName: String) -> CollapseHelper:
	return _collapses.get(headerName)


func getListView() -> ScrollList:
	return _listView


# ──────────────────────── Item / token pickers ────────────────────────

func _initLayoutSelect() -> void:
	var sel: Control = ui("_layoutSelect")
	sel.visible = false
	sel.mouse_filter = Control.MOUSE_FILTER_STOP
	sel.gui_input.connect(_onTapRelease.bind(func(): sel.visible = false))
	_itemIdsByCategory = CheatModule.getInstance().getListItemSelect()
	# ck.TableView.createWithListView(_scrollViewSelect): a ScrollList of 5-cell rows in its place, window wide
	var sv: ScrollContainer = ui("_scrollViewSelect")
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.visible = false
	_tableViewItems = ScrollList.new()
	_tableViewItems.name = "_tableViewItems"
	_tableViewItems.separation = TABLE_MARGIN
	_tableViewItems.item_align = ScrollList.ItemAlign.CENTER
	sel.add_child(_tableViewItems)

	var allCategories: Array = _itemIdsByCategory.keys()
	var categories: Array = [CAT.GUN_SKIN, CAT.WING, CAT.HUD, CAT.TRAIL, CAT.GEM, [CAT.FISH_SKIN, CAT.BACKGROUND_FREEMODE_SKIN]]
	var flat: Array = []
	for c in categories:
		if c is Array:
			flat.append_array(c)
		else:
			flat.append(c)
	categories.append(allCategories.filter(func(cat): return not flat.has(cat)))
	for i in _selectItemBtnTabs.size():
		var btn: BaseButton = _selectItemBtnTabs[i]
		btn.set_meta(&"_category", categories[i] if i < categories.size() else [])
		btn.pressed.connect(_onSelectItemTabIdx.bind(i))


## the picker covers the window (setContentSize(winSize)), the table in the middle, the tabs above it
func _layoutSelectFullScreen(sel: Control) -> void:
	var win := get_viewport_rect().size
	sel.scale = Vector2.ONE
	sel.size = win
	sel.global_position = Vector2.ZERO
	if _tableViewItems and sel == ui("_layoutSelect"):
		var h := (ui("_scrollViewSelect") as Control).size.y
		_tableViewItems.size = Vector2(win.x, h)
		_tableViewItems.position = Vector2(0, (win.y - h) * 0.5)
		var tabs: Control = ui("_layoutTabs")
		tabs.position = Vector2((win.x - tabs.size.x) * 0.5, _tableViewItems.position.y - tabs.size.y)
	if _gridViewToken and sel == ui("_layoutSelectToken"):
		var h2 := (ui("_scrollViewSelectToken") as Control).size.y
		_gridViewToken.size = Vector2(win.x, h2)
		_gridViewToken.position = Vector2(0, (win.y - h2) * 0.5)


func _onSelectItemTabIdx(index: int) -> void:
	if _selectedItemTabIdx == index:
		return
	_selectedItemTabIdx = index
	var btn: BaseButton = _selectItemBtnTabs[index]
	for i in _selectItemBtnTabs.size():
		(_selectItemBtnTabs[i] as BaseButton).disabled = i == index
	var categories = btn.get_meta(&"_category")
	if not (categories is Array):
		categories = [categories]
	_itemIds = []
	for category in categories:
		_itemIds.append_array(_itemIdsByCategory.get(category, []))
	_reloadTable()


## TableView.reloadData: rows of 5 CheatItemCells, tap a cell = pick the item
func _reloadTable() -> void:
	_tableViewItems.clear_items()
	var rowW := TABLE_COLUMNS * CELL_SIZE.x + (TABLE_COLUMNS - 1) * TABLE_MARGIN
	var row: Control = null
	for i in _itemIds.size():
		if i % TABLE_COLUMNS == 0:
			row = Control.new()
			row.size = Vector2(rowW, CELL_SIZE.y)
			row.custom_minimum_size = row.size
			_tableViewItems.add_item(row)
		var cellBox := Control.new()
		cellBox.size = CELL_SIZE
		cellBox.position = Vector2((i % TABLE_COLUMNS) * (CELL_SIZE.x + TABLE_MARGIN), 0)
		row.add_child(cellBox)
		var item := CheatItemCell.create()
		item.position = CELL_SIZE * 0.5
		cellBox.add_child(item)
		item.setID(_itemIds[i])
		var itemId: int = _itemIds[i]
		CheatMenuUtils.onTap(cellBox, func():
			setItem(itemId)
			(ui("_layoutSelect") as Control).visible = false)
	_tableViewItems.scroll_to_top()


func getTableItemCount() -> int:
	return _itemIds.size()


func _initLayoutSelectToken() -> void:
	var sel: Control = ui("_layoutSelectToken")
	sel.visible = false
	sel.mouse_filter = Control.MOUSE_FILTER_STOP
	sel.gui_input.connect(_onTapRelease.bind(func(): sel.visible = false))
	var sv: ScrollContainer = ui("_scrollViewSelectToken")
	sv.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.visible = false
	_gridViewToken = ScrollList.new()
	_gridViewToken.name = "_gridViewToken"
	_gridViewToken.separation = TOKEN_MARGIN
	_gridViewToken.item_align = ScrollList.ItemAlign.CENTER
	sel.add_child(_gridViewToken)
	var listTokens := getListCheatableEventTokens()
	var rowW := TOKEN_COLUMNS * TOKEN_CELL + (TOKEN_COLUMNS - 1) * TOKEN_MARGIN
	var row: Control = null
	for i in listTokens.size():
		var tokenId: int = listTokens[i]
		if i % TOKEN_COLUMNS == 0:
			row = Control.new()
			row.size = Vector2(rowW, TOKEN_CELL)
			row.custom_minimum_size = row.size
			_gridViewToken.add_item(row)
		var box := Control.new()
		box.size = Vector2(TOKEN_CELL, TOKEN_CELL)
		box.position = Vector2((i % TOKEN_COLUMNS) * (TOKEN_CELL + TOKEN_MARGIN), 0)
		row.add_child(box)
		var tokenWidget := ItemCell.create()
		tokenWidget.position = box.size * 0.5
		box.add_child(tokenWidget)
		tokenWidget.setID(tokenId)
		tokenWidget.getTxtAmount().visible = false
		tokenWidget._txtDays.visible = false
		tokenWidget.setBgrVisible(true)
		tokenWidget._pnlBackground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CheatMenuUtils.fitMin(tokenWidget._pnlBackground, TOKEN_CELL, TOKEN_CELL)
		CheatMenuUtils.onTap(box, func():
			setToken(tokenId)
			sel.visible = false)


func showLayoutSelectItem() -> void:
	var sel: Control = ui("_layoutSelect")
	sel.visible = true
	_layoutSelectFullScreen(sel)
	_onSelectItemTabIdx(0 if _selectedItemTabIdx < 0 else _selectedItemTabIdx)


func showLayoutSelectToken() -> void:
	var sel: Control = ui("_layoutSelectToken")
	sel.visible = true
	_layoutSelectFullScreen(sel)


func getListCheatableEventTokens() -> Array:
	var cheatModule := CheatModule.getInstance()
	return ItemsManager.getInstance().getItemsConfigByCategories([CAT.EVENT_TOKEN]) \
		.map(func(e): return e.getId()) \
		.filter(func(id): return cheatModule.convertTokenIdToString(id) != "")


# ──────────────────────── Data ────────────────────────

func setData() -> void:
	if _manager == null:
		return
	var address := Net.serverInfo.getAddress()
	var strAddress := "%s:%d" % [address["ip"], int(address["port"])]
	_editBoxAddress.text = strAddress
	(ui("_txtServerHeader") as Label).text = "Server(%s)" % strAddress


func setManager(manager: CheatModule) -> void:
	_manager = manager
	updateStatusCheatPay()


func getManager() -> CheatModule:
	return _manager


func setExitCallback(callback: Callable) -> void:
	_exitCallback = callback


func _exit_tree() -> void:
	if _exitCallback.is_valid():
		_exitCallback.call()


# ──────────────────────── Handlers ────────────────────────

func _onItemPressed() -> void:
	showLayoutSelectItem()


func _onEventTokenPressed() -> void:
	showLayoutSelectToken()


func _onAddEventTokenPressed() -> void:
	_manager.addToken(_tokenSelectedId, CheatMenuUtils.getNumberValue(_editBoxToken))


func _onSetItemPressed() -> void:
	_manager.setItem(_itemSelectedId, CheatMenuUtils.getNumberValue(_editBoxItem))


func _onAddItemPressed() -> void:
	_manager.addItem(_itemSelectedId, CheatMenuUtils.getNumberValue(_editBoxItem))


func _onSendCmdPressed() -> void:
	var cmd := _editBoxCmd.text
	if cmd != "":
		_manager.sendCmd(cmd)


func _onConnectPressed() -> void:
	var parts := _editBoxAddress.text.split(":")
	var ip := parts[0]
	var port := int(parts[1]) if parts.size() > 1 else 0
	_manager.connectServer(ip, port)


func _onDevPressed() -> void:
	_manager.changeServer(GC.SERVER_DEV)


func _onSandboxPressed() -> void:
	_manager.changeServer(GC.SERVER_SANDBOX)


func _onLivePressed() -> void:
	var popup := PopupManager.showPopupConfirm("ConfirmChangeToServerLive", "Change to SERVER LIVE, do you sure ?", "emo_6.png",
		func(): _manager.changeServer(GC.SERVER_LIVE))
	if popup:
		popup.setStringYes("Chơi lun")
		popup.setStringNo("Không chơi")


func _onHappyPressed() -> void:
	_manager.changeServer(GC.SERVER_HAPPY)


func _onCountryPressed(code: String) -> void:
	_manager.changeCountry(COUNTRIES.get(code, LangsConfig.NONE))


## eval(script): a GDScript Expression run on this menu (e.g. `_manager.sendCmd("gold;1")`)
func _onRunScriptPressed() -> void:
	var script := _editBoxScript.text.replace("“", "\"").replace("”", "\"").replace("‘", "'").replace("’", "'")
	var expr := Expression.new()
	if expr.parse(script) != OK:
		print("Error: ", expr.get_error_text())
		return
	var result = expr.execute([], self)
	if expr.has_execute_failed():
		print("Error: ", expr.get_error_text())
	else:
		print("Result: ", result)


func _onFinishQuestsPressed() -> void:
	_manager.finishQuests()


func _onNewDayPressed() -> void:
	_manager.newDay()


func _onAssistiveTouchPressed() -> void:
	_manager.toggleAssistiveTouch()


func _onRemoveDevicePressed() -> void:
	_manager.removeDevice()


func _onUnlockGuildPressed() -> void:
	_manager.unlockGuild()


func _onPayPressed() -> void:
	_manager.updateCheatPay()
	updateStatusCheatPay()


func _onOfferZLPPressed() -> void:
	_manager.cheatOfferZLP()


## LogLayer.toggleShow: no in-game log layer in the port (Godot output / user://logs)
func _onLayoutLogPressed() -> void:
	GuiSystemToast.showSystemToast("Log layer: see the Godot output (user://logs)")


## FPS.setDisplayStats(!cc.director.isDisplayStats()): the DebugOverlay autoload, saved
func _onLayoutShowFPSPressed() -> void:
	var layer := get_node_or_null("/root/DebugOverlay")
	if layer:
		layer.setDisplayStats(not layer.isDisplayStats())
	_updateTextFPS()


## PerformanceMonitor (web only) is not ported
func _onLayoutShowPerformancePressed() -> void:
	GuiSystemToast.showSystemToast("PerformanceMonitor: not available (use the DebugOverlay, F3)")


func _updateTextPerformance() -> void:
	(ui("_txtShowPerformance") as Label).text = "PER: OFF"


func _onLayoutMemshipResetPressed() -> void:
	_manager.sendCmd("memshipcheck")


func _onLayoutMemshipReset4Pressed() -> void:
	for i in 4:
		_manager.sendCmd("memshipcheck")


func _onLayoutPiggyVoucherPressed() -> void:
	_manager.sendCmd("piggyvoucherreset")


func _onLayoutPiggyVoucherPhasePressed(phase: int) -> void:
	_manager.sendCmd("piggyvoucherphase;%d" % phase)


func _onLayoutClearBCPressed() -> void:
	if not BroadcastManager.getInstance().forceShowNextBroadcast():
		print("[CheatMenu] Next Broadcast: empty queue or no BroadcastLayer")
	_updateTextClearBC()


func _updateTextClearBC() -> void:
	if hasUi("_txtClearBC"):  # (not in the current layout)
		(ui("_txtClearBC") as Label).text = "Next
Broadcast (%d)" % BroadcastManager.getInstance().getQueueSize()


func _onLayoutClearCachePressed() -> void:
	_manager.clearLocalStorage()


func _updateTextFPS() -> void:
	var layer := get_node_or_null("/root/DebugOverlay")
	(ui("_txtShowFPS") as Label).text = "FPS: ON" if layer and layer.visible else "FPS: OFF"


func _updateABWebPayText() -> void:
	var isDirectWebPay := bool(LobbyModule.getInstance().getData().get("directWebPay", false))
	var web := "shop.zingplay" if isDirectWebPay else "pay.zingplay"
	(ui("_txtABWebPay") as Label).text = "ABWebPay:\n" + web


func _onLayoutMapAquariumPressed() -> void:
	_manager.unlockMapSaga("fishcatch;1;16;20")


func _onSetChatIdPressed() -> void:
	_manager.setTeleChatId(_editBoxChatId.text)


func _onUseDefaultChatIdPressed() -> void:
	var defaultChatId := _manager.getDefaultChatId()
	var popup := PopupManager.popupInform("Dùng chat default (" + defaultChatId + ") nhé?")
	if popup:
		popup.setOkFunc(func():
			_manager.setTeleChatId(defaultChatId)
			_editBoxChatId.text = defaultChatId)


func _onABWebPayPressed() -> void:
	var isDirectWebPay := bool(LobbyModule.getInstance().getData().get("directWebPay", false))
	_manager.sendCmd("strategyset;WebPay;" + ("1" if isDirectWebPay else "0"))


## restartVM: native (JSB) only
func _onRestartVMPressed() -> void:
	pass


func updateStatusCheatPay() -> void:
	(ui("_txtPay") as Label).text = "CheatIAP:\nOn" if _manager.getCheatPay() else "CheatIAP:\nOff"


func _onChangeIP() -> void:
	_manager.connectGlobalCountryIP(_editBoxIP.text)


## 1K, 1, 10, 1M -> 1000, 1, 10, 1000000
func _abbreviateStringToValue(s: String) -> float:
	if s.ends_with("K"):
		return s.substr(0, s.length() - 1).to_float() * 1000
	if s.ends_with("M"):
		return s.substr(0, s.length() - 1).to_float() * 1000000
	if s.ends_with("B"):
		return s.substr(0, s.length() - 1).to_float() * 1000000000
	return s.to_float()


func _onAddPropertyValuePressed() -> void:
	_updatePropertyValue("add")


func _onSetPropertyValuePressed() -> void:
	_updatePropertyValue("set")


func _updatePropertyValue(type: String) -> void:
	var value: float = _customValue if _customValue != null and _customValue != 0 else CheatMenuUtils.getNumberValue(_editBoxCustomValue)
	print("value ", value)
	var add := type == "add"
	match _selectedPropertyIdx:
		0:
			if add: _manager.addCoin(value)
			else: _manager.setCoin(value)
		1:
			if add: _manager.addGem(value)
			else: _manager.setGem(value)
		2:
			if add: _manager.addMedal(value)
			else: _manager.setMedal(value)
		3:
			if add: _manager.addMemPoint(value)
			else: NotificationLayer.getInstance().notifyBot("Chỉ có add thêm, không có Set")
		4:
			if add: _manager.addLevel(value)
			else: _manager.setLevel(value)

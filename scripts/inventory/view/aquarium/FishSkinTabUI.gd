## FishSkinTabUI — ported from src/game/inventory/view/aquarium/FishSkinTabUI.js (layout Res.FishSkinTabUI_CCS)
## The aquarium tab of the inventory (full screen, InventoryLayer z 3): room background on top with the chosen skin
## swimming across it (Fish.setUpForReview with that skin) or the chosen background skin, fish name + skin bonus +
## total exp bonus of the fish type; grid of fish types (FishCellUI, 3 per row, ccui.ListView -> ScrollList); skin
## bar of the selected fish (FishSkinCellUI, horizontal ScrollList). Choosing an owned skin puts it in my item set
## (ItemSet.addItem / useFishSkinDefault), sent with PROFILE_INVENTORY_EQUIP when the inventory closes.
## The list views need the layer's size: they are built in _ready (the JS ctor runs with cc.winSize).
## Not ported: the sprite sheet loading of _loadResourcesByFish / _unloadResources (Godot loads the frames on use);
## the jackpot / mini jackpot previews (JackpotCrab classes; those fish types are not in fish_skin_config.json) use the
## plain Fish.
class_name FishSkinTabUI
extends BaseNode

const FT := RoomConstants.FishType

var _marginY := 20.0
var _marginBottom := 250.0

var _firstFish := 1
var _skinSelected := 0
var _fishSelected := 0
var _fishReview: Fish = null
var _reviewTween: Tween = null
var _itemData = null  # Array of ItemData (reload) or null
var _itemSet: ItemSet = null
var _items: Array = []  # FishCellUI
var _skins: Array = []  # FishSkinCellUI
var _listView: ScrollList = null
var _listViewSkins: ScrollList = null


func _init() -> void:
	super()
	_initCCS()
	_initData()


func _ready() -> void:
	_initLayout()


## JS ctor: _init + _localize, once the layer has its size
func _initLayout() -> void:
	_initListView()
	_initListViewSkin()
	_initState()
	_initZOrder()
	_localize()


func _localize() -> void:
	var txtTotal: Label = ui("_txtTotal")
	txtTotal.text = Localization.text("txt_total") + ":"
	(ui("_txtAttributes") as Control).position.x = txtTotal.position.x + _textWidth(txtTotal) + 5


func _initData() -> void:
	_firstFish = 1
	_skinSelected = 0
	_fishSelected = 0
	_fishReview = null
	_itemData = null
	_itemSet = null


func _initCCS() -> void:
	syncAllChild(Res.FishSkinTabUI_CCS)


## the Cocos width of a Text: its text, not the layout box
static func _textWidth(label: Label) -> float:
	return label.get_minimum_size().x


## _imgTableBg.y = _imgTableBg.height = winH - _imgRoomBg.width (anchor top): from under the room to the bottom
func _initState() -> void:
	# _imgRoomBg turns about its anchor point (0, 0.5), a ratio of its size: the layout's pivot_offset is the 1136 px
	# design's (320.92), its height follows the screen (56.5 %), so on a taller screen it turned about a point above its
	# middle and setCocosHeight kept that wrong ratio (room shifted 30 px left, 33 px up on a 640x1254 phone)
	var roomBg: Control = ui("_imgRoomBg")
	roomBg.pivot_offset = Vector2(0.0, roomBg.size.y * 0.5)
	var tableBg: Control = ui("_imgTableBg")
	tableBg.anchor_top = 0
	tableBg.anchor_bottom = 1
	tableBg.offset_top = _roomBgWidth()
	tableBg.offset_bottom = 0
	# setSwallowTouches(true): the layout's images already stop the touches (MOUSE_FILTER_STOP)
	for n in ["_imgRoomBg", "_imgTableBg", "_imgBgListSkin"]:
		(ui(n) as Control).mouse_filter = Control.MOUSE_FILTER_STOP


## _imgRoomBg.width: the Cocos width of the rotated room picture (its height on screen)
func _roomBgWidth() -> float:
	return (ui("_imgRoomBg") as Control).size.x


## ListView anchor (0.5, 1) at (winW / 2, winH - room - 30), 82 % wide, down to 50 px above the skin bar's bottom
func _initListView() -> void:
	_items = []
	var roomW := _roomBgWidth()
	var bgListSkinY := UIUtils.getCocosY(ui("_imgBgListSkin"))
	var w := size.x * 0.82
	var h := size.y - roomW - bgListSkinY - 50
	_listView = ScrollList.new()
	_listView.name = "_listView"
	_listView.separation = 0
	_listView.position = Vector2(size.x * 0.5 - w * 0.5, roomW + 30)
	_listView.size = Vector2(w, h)
	_listView.item_clicked.connect(_onFishRowClicked)
	CCZOrder.addChild(getRootNode(), _listView, 1)


## horizontal ListView in the middle of the skin bar: bar width, 80 % of its height, 17 px between the skins
func _initListViewSkin() -> void:
	_skins = []
	var bar: Control = ui("_imgBgListSkin")
	_listViewSkins = ScrollList.new()
	_listViewSkins.name = "_listViewSkins"
	_listViewSkins.axis = ScrollList.Axis.HORIZONTAL
	_listViewSkins.item_align = ScrollList.ItemAlign.CENTER  # ListView GRAVITY_CENTER_VERTICAL
	_listViewSkins.separation = 17
	_listViewSkins.size = Vector2(bar.size.x, bar.size.y * 0.8)
	_listViewSkins.position = bar.size * 0.5 - _listViewSkins.size * 0.5
	_listViewSkins.item_clicked.connect(_onSkinClicked)
	bar.add_child(_listViewSkins)


## setLocalZOrder of the room / table pictures (0) and the list (1, added with it): same z, Cocos leaves them in place
func _initZOrder() -> void:
	CCZOrder.setLocalZOrder(ui("_imgBgListSkin"), 2)
	CCZOrder.setLocalZOrder(ui("_txtFishName"), 4)
	CCZOrder.setLocalZOrder(ui("_txtAttributes"), 4)


## a tap on a row of the grid: the fish cell under the pointer (its board's touch)
func _onFishRowClicked(row: Control) -> void:
	var p := get_global_mouse_position()
	for c in row.get_children():
		if c is FishCellUI and (c.ui("_imgBoard") as Control).get_global_rect().has_point(p):
			c._onWidgetTouched()
			return


## a tap on a skin slot: its skin's board
func _onSkinClicked(slot: Control) -> void:
	for c in slot.get_children():
		if c is FishSkinCellUI:
			c.onChooseSkin()
			return


func clearFish() -> void:
	_items = []
	_listView.clear_items()


func _loadListFishDefault() -> void:
	var configs := InventoryManager.getInstance().getListFishConfig()
	if configs.is_empty():
		return
	_firstFish = configs[0].getFishType() if configs[0] else 1
	clearFish()
	var nItemPerRow := 3
	var layout: Control = null
	for i in configs.size():
		var config: FishSkinConfig = configs[i]
		var fishType := config.getFishType()
		var amountSkinAvailable := config.getAmountSkinAvailable()
		var item := FishCellUI.new()
		item.reset()
		item.setDelegate(self)
		item.setFishType(fishType)
		item.setNew(config.isNew())
		item.setAmountSkinAvailable(amountSkinAvailable)
		if i % nItemPerRow == 0:
			if layout:
				_listView.add_item(layout)
			layout = Control.new()  # ccui.Layout RELATIVE
			layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
			layout.size = Vector2(_listView.size.x, item.size.y + _marginY)
			layout.custom_minimum_size = layout.size
		layout.add_child(item)
		_alignInRow(item, i % nItemPerRow, layout)
		_items.append(item)
	if layout:
		_listView.add_item(layout)  # a full row before add_item: ScrollList passes the cells' mouse events
	# margin bottom
	var marginBottom := Control.new()
	marginBottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marginBottom.size = Vector2(_listView.size.x, _marginBottom)
	marginBottom.custom_minimum_size = marginBottom.size
	_listView.add_item(marginBottom)
	_listView.scroll_to_top()  # jumpToTop


## Utility.getLayoutParameterByIndex: PARENT_LEFT / CENTER_IN_PARENT / PARENT_RIGHT, centred vertically
func _alignInRow(item: Control, index: int, row: Control) -> void:
	var x := 0.0
	match index:
		1:
			x = (row.size.x - item.size.x) * 0.5
		2:
			x = row.size.x - item.size.x
	item.position = Vector2(x, (row.size.y - item.size.y) * 0.5)


func clearFishSkin() -> void:
	_skins = []
	_listViewSkins.clear_items()


func loadFishSkin(fishType: int, skins: Array) -> void:
	var fishSkinConfigs := _getSkinsData(fishType, skins)
	clearFishSkin()
	_listViewSkins.add_item(FishSkinTabUI.createMileStoneSlot(Vector2(10, 0)))
	for config: FishSkinItemConfig in fishSkinConfigs:
		var skinId := config.getSkinId()
		var skinData: ItemData = getSkinDataById(skinId)
		var skin := FishSkinCellUI.new()
		var milestone := FishSkinTabUI.createMileStoneSlot(skin.getContentSize())
		skin.reset()
		skin.setDelegate(self)
		skin.setNew(config.isNew())
		skin.updateInfo(fishType, skinId)
		skin.position = milestone.size * 0.5 - skin.size * 0.5  # anchor (0.5, 0.5) at the slot's centre
		if skinData:
			skin.setStateNormal()
			skin.setExpireTime(skinData.getExp())
		if config.isSelected():
			skin.setStateSelected()
		milestone.add_child(skin)
		_listViewSkins.add_item(milestone)
		_skins.append(skin)


func onSelectedFish(fishType: int, reload: bool = false) -> void:
	if _fishSelected == fishType and not reload:
		return
	_fishSelected = fishType
	for item in _items:
		if is_instance_valid(item):
			if item.getFishType() == fishType:
				var fishSkin: int = _itemSet.getFishSkinByType(fishType) if _itemSet else -1
				if fishSkin <= 0:
					fishSkin = InventoryManager.getInstance().getSkinDefaultWithType(fishType)
				item.setStateSelected()
				showFishSkin(fishType)
				showFishSkinReview(fishType, fishSkin)
			else:
				item.setStateNone()
	var txtFishChosen: Label = ui("_txtFishChosen")
	if fishType == FT.BACKGROUND:
		txtFishChosen.text = Localization.text("txt_background_freemode")
	else:
		txtFishChosen.text = Localization.text("fish_name_%d" % fishType)


func onSelectSkin(fishType: int, skinId: int) -> void:
	if _skinSelected == skinId:
		return
	_skinSelected = skinId
	for skin in _skins:
		if is_instance_valid(skin):
			if not skin.isUnavailable():
				skin.setStateNormal()
			if skin.getId() == skinId:
				skin.setStateSelected()
				updateIconFish(fishType, skinId)
				setUsingSkin(skinId)
				showFishSkinReview(fishType, skinId)


func getFishCellByType(fishType: int) -> FishCellUI:
	for item in _items:
		if is_instance_valid(item) and item.getFishType() == fishType:
			return item
	return null


func showFishSkin(fishType: int) -> void:
	loadFishSkin(fishType, InventoryManager.getInstance().getFishSkinsWithType(fishType))


func getSkinDataById(id: int) -> ItemData:
	if _itemData:
		for item in _itemData:
			if item and item.getId() == id:
				return item
	return null


func reload(items: Array) -> void:
	_itemData = items
	_getFishesData(items)
	_loadListFishDefault()


func reSelect(id: int) -> void:
	var itemConfig := ItemsManager.getInstance().getItemConfig(id)
	var fishType: int = itemConfig.getFishType() if itemConfig and itemConfig.getCategory() == ItemConstants.CATEGORY.FISH_SKIN else FT.NONE
	onSelectedFish(fishType, true)
	updateIconFish(fishType, id)


func loadDefault() -> void:
	_getFishesData([])
	_loadListFishDefault()


func updateIconFish(fishType: int, fishSkinId: int) -> void:
	var fishItem := getFishCellByType(fishType)
	if fishItem:
		fishItem.setUsingSkin(fishSkinId)


func setUsingSkin(skinId: int) -> void:
	if InventoryUtils.checkItemIsFishSkinDefault(skinId):
		var itemConfig := ItemsManager.getInstance().getItemConfig(skinId)
		var fishType: int = itemConfig.getFishType() if itemConfig and itemConfig.getCategory() == ItemConstants.CATEGORY.FISH_SKIN else FT.NONE
		ItemSet.getMine().useFishSkinDefault(fishType)
	else:
		_addItemToItemSet(skinId)


## LobbyModule.addItemToItemSet(itemId): the owned item goes into my set (by category)
static func _addItemToItemSet(itemId: int) -> void:
	var item := ItemsManager.getInstance().getItemInventory(itemId)
	var itemConfig := ItemsManager.getInstance().getItemConfig(itemId)
	if item == null or itemConfig == null:
		return
	ItemSet.getMine().addItem(item)


func equip(itemSet: ItemSet) -> void:
	_itemSet = itemSet
	for fishType in InventoryManager.getInstance().getListFishType():
		var fishCell := getFishCellByType(fishType)
		var fishSkinId := _itemSet.getFishSkinByType(fishType)
		if fishCell and fishSkinId > 0:
			fishCell.setUsingSkin(fishSkinId)
	# selected the first fish
	onSelectedFish(_firstFish, true)


func _getFishesData(items: Array) -> void:
	var manager := InventoryManager.getInstance()
	manager.resetFishSkin()
	manager.processStateNewFishSkin()
	for itemInfo in items:
		if itemInfo:
			var itemId: int = itemInfo.getId()
			var itemConfig := ItemsManager.getInstance().getItemConfig(itemId)
			var fishType: int = itemConfig.getFishType() if itemConfig and itemConfig.getCategory() == ItemConstants.CATEGORY.FISH_SKIN else FT.NONE
			var fishConfig := manager.getFishSkinConfig(fishType)
			if fishConfig:
				fishConfig.addSkin(itemId)
	manager.sortFish()


## the skins of a fish type: owned first, then the selected one, new, exp bonus (each sort stable like V8's)
func _getSkinsData(fishType: int, skins: Array) -> Array:
	var array := []
	var itemsManager := ItemsManager.getInstance()
	var skinSelected: int = _itemSet.getFishSkinByType(fishType) if _itemSet else -1
	if skinSelected <= 0:
		skinSelected = InventoryManager.getInstance().getSkinDefaultWithType(fishType)
	for id in skins:
		var skinData := getSkinDataById(id)
		var skinConfig := FishSkinItemConfig.new()
		var itemConfig := itemsManager.getItemConfig(id)
		var isAvailable := skinData != null or InventoryUtils.checkItemIsFishSkinDefault(id)
		skinConfig.setSkinId(id)
		skinConfig.setSelected(id == skinSelected)
		skinConfig.setNew(InventoryManager.getInstance().isNewItem(id))
		skinConfig.setValue(InventoryUtils.getAttributeValue(itemConfig, ItemConstants.ATTRIBUTE_TYPE.BONUS_FISH_EXP) if itemConfig else 0.0)
		skinConfig.setAvailable(isAvailable)
		array.append(skinConfig)
	# sort value
	ItemsManager._stableSort(array, func(s1: FishSkinItemConfig, s2: FishSkinItemConfig): return s2.getValue() - s1.getValue())
	# sort new
	ItemsManager._stableSort(array, func(s1: FishSkinItemConfig, s2: FishSkinItemConfig): return int(s2.isNew()) - int(s1.isNew()))
	# sort selected
	ItemsManager._stableSort(array, func(s1: FishSkinItemConfig, s2: FishSkinItemConfig): return int(s2.isSelected()) - int(s1.isSelected()))
	# sort available
	ItemsManager._stableSort(array, func(s1: FishSkinItemConfig, s2: FishSkinItemConfig): return int(s2.isAvailable()) - int(s1.isAvailable()))
	return array


## JS show(): nothing to do
func show_tab() -> void:
	pass


func showFishSkinReview(fishType: int, fishSkinId: int) -> void:
	if fishSkinId < 0:
		return
	if fishType < 0:
		showBackgroundSkinReview(fishSkinId)
		return
	if is_instance_valid(_fishReview):
		_stopReviewActions()
		_reviewTween = _fishReview.create_tween()
		_reviewTween.tween_property(_fishReview, "modulate:a", 0.0, 0.2)
		_reviewTween.tween_callback(showFishAnim.bind(fishType, fishSkinId))
	else:
		showFishAnim(fishType, fishSkinId)


func showBackgroundSkinReview(backgroundSkinId: int) -> void:
	if not _loadResourcesByFish(FT.BACKGROUND, backgroundSkinId):
		return
	_setDisplayFish(FT.BACKGROUND, backgroundSkinId)
	var config := ItemsManager.getInstance().getItemConfig(backgroundSkinId)
	if config == null:
		return
	var backgroundIndex := config.getBackgroundIndex()
	if backgroundIndex <= 0 or backgroundIndex > RoomBackground.NORMAL_BACKGROUNDS.size():
		return
	var tex := load(RoomBackground.NORMAL_BACKGROUNDS[backgroundIndex - 1]) as Texture2D
	if tex == null:
		return
	var roomBg: TextureRect = ui("_imgRoomBg")
	roomBg.texture = tex
	# _imgRoomBg.height = this.width (the layout stretches it with the screen height: fixed height now, same place)
	roomBg.set_anchor(SIDE_TOP, 0.0, false)
	roomBg.set_anchor(SIDE_BOTTOM, 0.0, false)
	UIUtils.setCocosHeight(roomBg, size.x)


## stopAllActions of the review fish
func _stopReviewActions() -> void:
	if _reviewTween and _reviewTween.is_valid():
		_reviewTween.kill()
	_reviewTween = null


func showFishAnim(fishType: int, fishSkinId: int) -> void:
	if is_instance_valid(_fishReview):
		_stopReviewActions()
		_fishReview.queue_free()
	_fishReview = null
	_setDisplayFish(fishType, fishSkinId)
	if _loadResourcesByFish(fishType, fishSkinId):
		_fishReview = _createByFishSkinId(fishType, fishSkinId)
		match fishType:
			FT.MINI_JACKPOT:
				showAnimMiniJackpot()
			FT.JACKPOT:
				showAnimJackpot()
			_:
				showAnimNormalFish(fishType)


## Fish.createByFishSkinId: a fish of that type with that skin (Fish takes the skin of RoomModule.getFishSkin, set for
## the time of setUpForReview), picture only, at z 4 in the layout
func _createByFishSkinId(fishType: int, fishSkinId: int) -> Fish:
	var fish := Fish.new()
	fish.name = "_fishReview"
	fish.modulate.a = 0.0
	CCZOrder.addChild(getRootNode(), fish, 4)
	var rm := RoomModule.getInstance()
	var prev := rm.getFishSkin(fishType)
	rm.setFishSkin(fishType, fishSkinId)
	fish.setUpForReview(fishType)
	rm.setFishSkin(fishType, prev)
	return fish


## Fish.getFishContentSize: the frame sprite's size
static func _fishContentSize(fish: Fish) -> Vector2:
	if fish.spriteFish and fish.spriteFish.texture:
		return fish.spriteFish.texture.get_size()
	return Vector2.ZERO


## swims left to right across the room at 85.5 % of the height (Cocos y): fade in 0.75 s while moving 6.25 s, fade
## out / leave in 1.5 s, again
func showAnimNormalFish(fishType: int) -> void:
	if not is_instance_valid(_fishReview):
		return
	var fish := _fishReview
	var px := 0.0
	var py := size.y * (1.0 - 0.855)
	var w := _fishContentSize(fish).x
	fish.modulate.a = 0.0
	fish.rotation_degrees = 90
	fish.position = Vector2(px, py)
	_reviewTween = fish.create_tween().set_loops()
	_reviewTween.tween_property(fish, "modulate:a", 1.0, 0.75)
	_reviewTween.parallel().tween_property(fish, "position:x", size.x * 0.7 + w * 0.7 + 50, 6.25)
	_reviewTween.tween_property(fish, "modulate:a", 0.0, 0.75)
	_reviewTween.parallel().tween_property(fish, "position:x", size.x + w * 0.5, 1.5)
	_reviewTween.tween_callback(func(): fish.position = Vector2(px, py))
	match fishType:
		FT.FISH_COC, FT.FISH_CATHANTAI:
			fish.scale = Vector2(0.8, 0.8)


## appears in the middle, goes right, then back and forth between 100 px of the edges, flipped at each turn
func showAnimMiniJackpot() -> void:
	if not is_instance_valid(_fishReview):
		return
	var fish := _fishReview
	var py := size.y * (1.0 - 0.835)
	var right := size.x - 100
	var flipX := func(): fish.scale.x *= -1
	fish.scale = Vector2(0.75, 0.75)
	fish.rotation_degrees = 90
	fish.position = Vector2(size.x * 0.5, py)
	fish.modulate.a = 1.0
	_reviewTween = fish.create_tween()
	_reviewTween.tween_callback(fish.appear)
	_reviewTween.tween_interval(1.5)
	_reviewTween.tween_property(fish, "position:x", right, 3)
	_reviewTween.tween_callback(flipX)
	_reviewTween.tween_callback(func():
		_reviewTween = fish.create_tween().set_loops()
		_reviewTween.tween_property(fish, "position:x", 100.0, 6)
		_reviewTween.tween_callback(flipX)
		_reviewTween.tween_property(fish, "position:x", right, 6)
		_reviewTween.tween_callback(flipX))


func showAnimJackpot() -> void:
	if not is_instance_valid(_fishReview):
		return
	_fishReview.scale = Vector2(0.8, 0.8)
	_fishReview.position = Vector2(size.x * 0.1, size.y * (1.0 - 0.45))
	_fishReview.modulate.a = 1.0


func _setDisplayFish(fishType: int, fishSkinId: int) -> void:
	# fish name
	var itemConfig := ItemsManager.getInstance().getItemConfig(fishSkinId)
	var txtFishName: Label = ui("_txtFishName")
	var txtSkinAttribute: Label = ui("_txtSkinAttribute")
	if itemConfig:
		txtFishName.text = itemConfig.getName()
		txtSkinAttribute.position.x = txtFishName.position.x + _textWidth(txtFishName) + 5
		var skinAttributeStr := InventoryUtils.getAttributesDescription(itemConfig)
		if skinAttributeStr != "":
			if fishType != FT.BACKGROUND:
				skinAttributeStr += " " + Localization.text("fish_name_%d" % fishType)
			txtSkinAttribute.text = "(" + skinAttributeStr + ")"
		else:
			txtSkinAttribute.text = ""
	# fish exp bonus
	var strExpBonus := ""
	var expBonus := InventoryUtils.getFishBuff(fishType)
	if fishType == FT.BACKGROUND:
		strExpBonus = InventoryUtils.getAttributeText(ItemConstants.ATTRIBUTE_TYPE.BONUS_EXP, expBonus, false)
	else:
		strExpBonus = InventoryUtils.getAttributeText(ItemConstants.ATTRIBUTE_TYPE.BONUS_FISH_EXP, expBonus, false)
		strExpBonus += " " + Localization.text("fish_name_%d" % fishType)
	(ui("_txtAttributes") as Label).text = strExpBonus


## JS: the sprite sheets of the fish (web: download the group first, then showFishAnim). Godot loads the frames on use.
func _loadResourcesByFish(_fishType: int, _fishSkinId: int) -> bool:
	return true


func _exit_tree() -> void:
	_stopReviewActions()


## FishSkinTabUI.createMileStoneSlot(size): an empty slot of the skin bar, the skin in its middle
static func createMileStoneSlot(sz: Vector2) -> Control:
	var slot := Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size = sz
	slot.custom_minimum_size = sz
	return slot

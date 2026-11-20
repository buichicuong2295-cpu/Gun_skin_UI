## InventoryEquipableTabUI — ported from src/game/inventory/view/InventoryEquipableTabUI.js (layout
## Ccs.InventoryEquipableTabUI) + FittingRoomBehavior + FittingRoomSuperMode.
## Fitting room on top (gun base with avatar, gun skin (room Gun / GunSkin), wings (Wings), HUD base / border,
## shield, 3 gems; 7 slots that unequip on tap; super mode buttons), grid of equipable items by category below.
## Tapping an owned item equips it (sent when the inventory closes); trial = preview only (_tryingSet).
## The node's origin is the panel's bottom centre.
## TODO(GĐ3): bullet trail preview (motion streak / sun particle / frame trails), buffs frame (equipped attributes),
##            spine HUD avatars, reborn armorial, auto best super mode of the gun skin, gun skin sort (sortSkins).
class_name InventoryEquipableTabUI
extends BaseNode

const CAT := ItemConstants.CATEGORY

var _tab: InventoryTabUI = null
var _tryingSet: ItemSet = ItemSet.new()
var _gunSkin: Gun = null
var _equippedGunSkin: ItemData
var _eventGunArt: TextureRect
var _eventSkinProgress: RefCounted
var _wings: Node2D = null
var _avatar: Avatar = null
var _slots := {}  # name -> InventoryItemSlotUI
var _superModeId := -1
var _gemIds := [-1, -1, -1]


func _init(width: float = 640, height: float = 1000) -> void:
	super()
	syncAllChild(Ccs.InventoryEquipableTabUI)
	_tryingSet.clear()
	_tab = InventoryTabUI.new(ui("_tab"))
	_tab.setGroup(ItemConstants.GROUP.EQUIPABLE)
	_tab.setDelegate(self)
	_addAvatar()
	_addGunSkin()
	_addSlots()
	_initBtnSuperMode()
	_idle()
	var gunBase: Control = ui("_gunBase")
	gunBase.mouse_filter = Control.MOUSE_FILTER_STOP
	gunBase.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and _gunSkin:
			_gunSkin.attack())
	_adjustWithSize(width, height)


func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.INVENTORY_TRIAL_SKIN, trial)
	if (PrototypeQA.enabled() or (OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX)):
		_eventSkinProgress = load("res://scenes/event/skin_puzzle_demo/progress.gd").shared()
		_eventSkinProgress.connect(&"changed", _refreshGunSkin)


func _adjustWithSize(width: float, height: float) -> void:
	var pnl: Control = ui("_pnl")
	pnl.offset_left = -width * 0.5
	pnl.offset_right = width * 0.5
	pnl.offset_top = -height
	pnl.offset_bottom = 0
	_tab.setPanelSize(width, height - (ui("_fittingRoom") as Control).size.y)


func _idle() -> void:
	var shield: Control = ui("_imgShield")
	shield.pivot_offset = shield.size * 0.5
	var t := shield.create_tween().set_loops()
	t.tween_property(shield, "scale", Vector2(1.2, 1.2), 1.1)
	t.tween_property(shield, "scale", Vector2.ONE, 1.1)


## the anchor point (centre) of _avatarBorder in _gunBase, from its anchors / offsets (valid before the first layout)
func _borderPos() -> Vector2:
	var b: Control = ui("_avatarBorder")
	var base: Control = ui("_gunBase")
	var bs := Vector2(base.offset_right - base.offset_left, base.offset_bottom - base.offset_top)
	var tl := Vector2(b.anchor_left * bs.x + b.offset_left, b.anchor_top * bs.y + b.offset_top)
	var br := Vector2(b.anchor_right * bs.x + b.offset_right, b.anchor_bottom * bs.y + b.offset_bottom)
	return (tl + br) * 0.5


func _addAvatar() -> void:
	_avatar = Avatar.create(LobbyModule.getInstance().getMyUserInfo().get("avatar", ""), Avatar.AVATAR_TYPE_CIRCLE)
	_avatar.position = _borderPos()
	_avatar.adaptWithSize(70, 70)
	_avatar.setBorderVisible(false)
	_avatar.z_index = 2
	(ui("_gunBase") as Control).add_child(_avatar)


func _addGunSkin() -> void:
	_gunSkin = Gun.new()
	_gunSkin.rotation_degrees = -45
	_gunSkin.position = _borderPos()
	_gunSkin.visible = false
	_gunSkin.z_index = 1
	var base: Control = ui("_gunBase")
	base.add_child(_gunSkin)
	_eventGunArt = TextureRect.new()
	_eventGunArt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eventGunArt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_eventGunArt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_eventGunArt.size = Vector2(255, 240)
	_eventGunArt.position = _borderPos() + Vector2(42, -73) - _eventGunArt.size * 0.5
	_eventGunArt.z_index = _gunSkin.z_index
	_eventGunArt.hide()
	base.add_child(_eventGunArt)


func _addWings(type: int) -> void:
	if _wings and is_instance_valid(_wings):
		_wings.queue_free()
	_wings = Wings.create(type)
	if _wings == null:
		return
	_wings.position = _borderPos()
	_wings.rotation_degrees = -45
	_wings.scale = Vector2(0.85, 0.85)
	_wings.visible = false
	(ui("_gunBase") as Control).add_child(_wings)
	(ui("_gunBase") as Control).move_child(_wings, 0)


func _slot(n: String) -> InventoryItemSlotUI:
	return _slots[n]


func _addSlots() -> void:
	var defs := [["_gunSkinSlot", "inventory_icon_gunskin_default.png", CAT.GUN_SKIN],
		["_wingsSlot", "inventory_icon_wings_default.png", CAT.WING],
		["_hudSlot", "inventory_icon_hud_default.png", CAT.HUD],
		["_trailSlot", "inventory_icon_bullet_default.png", CAT.TRAIL],
		["_gem00Slot", "inventory_icon_gem_default.png", CAT.GEM],
		["_gem01Slot", "inventory_icon_gem_default.png", CAT.GEM],
		["_gem02Slot", "inventory_icon_gem_default.png", CAT.GEM]]
	for d in defs:
		var s := InventoryItemSlotUI.new(ui(d[0]))
		s.setIconEmptyFile(d[1])
		s.setTouchedCallback(_onSlotTouched.bind(d[0], d[2]))
		_slots[d[0]] = s


## tap a slot: unequip it and show its category
func _onSlotTouched(slotName: String, category: String) -> void:
	var mine := ItemSet.getMine()
	match slotName:
		"_gunSkinSlot":
			var eventSkin := _getEquippedEventGunSkin()
			if not eventSkin.is_empty():
				if _eventSkinProgress.equip_variant(eventSkin["collection"], -1) and is_instance_valid(RoomScene.instance):
					RoomScene.instance.refresh_event_skin_art()
			else:
				mine.setGunSkin(null)
				reloadEquip()
				setGunSkin(null)
		"_wingsSlot":
			mine.setWing(null)
			reloadEquip()
			setWings(null)
		"_hudSlot":
			mine.setHUD(null)
			reloadEquip()
			setHUD(null)
		"_trailSlot":
			mine.setTrail(null)
			reloadEquip()
			setTrail(null)
		"_gem00Slot":
			mine.setGem00(null)
			reloadEquip()
			setGem(0, null)
		"_gem01Slot":
			mine.setGem01(null)
			reloadEquip()
			setGem(1, null)
		"_gem02Slot":
			mine.setGem02(null)
			reloadEquip()
			setGem(2, null)
	_tab.activeTabCategory(category)


func reloadEquip() -> void:
	setItemEquipState(ItemSet.getMine())


# ──────────────────────── Equip ────────────────────────

func equip(itemSet: ItemSet) -> void:
	if itemSet == null:
		return
	equipItemSet(itemSet)
	setItemEquipState(itemSet)


func setItemEquipState(itemSet: ItemSet) -> void:
	for item in getItemsUI():
		item.setUnEquipped()
	for id in itemSet.getItemIds():
		var item := _tab.getItem(id)
		if item:
			item.setEquipped()


func equipItemSet(itemSet: ItemSet) -> void:
	setGunSkin(itemSet.getGunSkin())
	setWings(itemSet.getWing())
	setHUD(itemSet.getHUD())
	setTrail(itemSet.getTrail())
	setShield(itemSet.getShield())
	setGem(0, itemSet.getGem00())
	setGem(1, itemSet.getGem01())
	setGem(2, itemSet.getGem02())


## FittingRoomBehavior.equipFromFittingRoom(itemId)
func equipFromFittingRoom(itemId: int) -> void:
	var itemData := ItemsManager.getInstance().getItemInventory(itemId)
	if itemData == null:
		return
	match ItemsManager.getInstance().getItemCategory(itemId):
		CAT.GUN_SKIN:
			setGunSkin(itemData)
		CAT.WING:
			setWings(itemData)
		CAT.TRAIL:
			setTrail(itemData)
		CAT.HUD:
			setHUD(itemData)
		CAT.GEM:
			var empty := getSlotGemEmpty()
			var slot := empty if empty >= 0 else InventoryItemSlotUI.SLOT_GEM_02
			var prev: ItemData = [_tryingSet.getGem00(), _tryingSet.getGem01(), _tryingSet.getGem02()][slot]
			setGem(slot, itemData)
			if prev:
				_tryingSet.removeGemById(prev.getId())
				EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UN_TRIAL_SKIN, prev.getId())
	setItemEquipState(ItemSet.getMine())


func setGunSkin(gunSkin: ItemData, isTrial: bool = false) -> void:
	_gunSkin.setGunSkin(gunSkin.getId() if gunSkin else -1)
	if isTrial:
		_tryingSet.setGunSkin(gunSkin)
		_eventGunArt.hide()
		_gunSkin.visible = gunSkin != null
		return
	_equippedGunSkin = gunSkin
	var trialSkin := _tryingSet.getGunSkin()
	_tryingSet.setGunSkin(null)
	_refreshGunSkin()
	if trialSkin:
		EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UN_TRIAL_SKIN, trialSkin.getId())


func _getEquippedEventGunSkin() -> Dictionary:
	if _eventSkinProgress == null:
		return {}
	return load("res://scenes/event/skin_puzzle_demo/variant_art.gd").equipped_gun_skin(_eventSkinProgress)


func _refreshGunSkin() -> void:
	var eventSkin := _getEquippedEventGunSkin()
	if eventSkin.has("spine_skin") and (_equippedGunSkin == null or _equippedGunSkin.getId() != int(eventSkin["base_id"])):
		eventSkin = {}
	var art := eventSkin.get("art") as Texture2D
	var slot := _slot("_gunSkinSlot")
	if art:
		slot.setIcon(art.resource_path, eventSkin["base_id"], eventSkin["name"])
	elif _equippedGunSkin:
		var id := _equippedGunSkin.getId()
		slot.setIcon(_icon(id), id)
	else:
		slot.setIcon("")

	if _tryingSet.getGunSkin() == null:
		var animated := eventSkin.has("spine_skin")
		_gunSkin.apply_costume_skin(str(eventSkin.get("spine_skin", "")))
		_eventGunArt.texture = art
		_eventGunArt.visible = art != null and not animated
		_gunSkin.visible = (art == null or animated) and _equippedGunSkin != null


func setWings(wings: ItemData, isTrial: bool = false) -> void:
	if wings == null:
		if not isTrial:
			_slot("_wingsSlot").setIcon("")
		if _wings and is_instance_valid(_wings):
			_wings.visible = false
		return
	var id := wings.getId()
	_addWings(id)
	if _wings:
		_wings.visible = true
	if not isTrial:
		var trialId: int = _tryingSet.getWing().getId() if _tryingSet.getWing() else -1
		_slot("_wingsSlot").setIcon(_icon(id), id)
		unTrialItem(CAT.WING, trialId)
	else:
		_tryingSet.setWing(wings)


func setHUD(hud: ItemData, isTrial: bool = false) -> void:
	var gunBase: Control = ui("_gunBase")
	var border: TextureRect = ui("_avatarBorder")
	if hud == null:
		if not isTrial:
			_slot("_hudSlot").setIcon("")
		_avatar.visible = false
		border.visible = false
		UIUtils.loadTexture(gunBase, "inventory_base_gun.png")
		return
	border.visible = true
	_avatar.visible = true
	var id := hud.getId()
	var config := ItemsManager.getInstance().getItemConfig(id)
	if not isTrial:
		var trialId: int = _tryingSet.getHUD().getId() if _tryingSet.getHUD() else -1
		_slot("_hudSlot").setIcon(_icon(id), id)
		unTrialItem(CAT.HUD, trialId)
	else:
		_tryingSet.setHUD(hud)
	var hudData: Dictionary = config.data.get("hud", {}) if config else {}
	UIUtils.loadTexture(gunBase, hudData.get("freemodeBase", ""))
	UIUtils.loadTexture(border, hudData.get("freemodeAvatar", ""))


## TODO(GĐ3): bullet trail preview
func setTrail(trail: ItemData, isTrial: bool = false) -> void:
	if trail == null:
		if not isTrial:
			_slot("_trailSlot").setIcon("")
		return
	var id := trail.getId()
	if not isTrial:
		var trialId: int = _tryingSet.getTrail().getId() if _tryingSet.getTrail() else -1
		_slot("_trailSlot").setIcon(_icon(id), id)
		unTrialItem(CAT.TRAIL, trialId)
	else:
		_tryingSet.setTrail(trail)


func setShield(shield: ItemData) -> void:
	ui("_imgShield").visible = shield != null


## setGem00 / setGem01 / setGem02
func setGem(index: int, gem: ItemData, isTrial: bool = false) -> void:
	var slotName := "_gem0%dSlot" % index
	var img: Control = ui("_imgGem0%d" % index)
	if gem == null:
		if not isTrial:
			_slot(slotName).setIcon("")
		img.visible = false
		_gemIds[index] = -1
		return
	var id := gem.getId()
	if not isTrial:
		var cur: ItemData = [_tryingSet.getGem00(), _tryingSet.getGem01(), _tryingSet.getGem02()][index]
		_slot(slotName).setIcon(_icon(id), id)
		unTrialItem(CAT.GEM, cur.getId() if cur else -1)
	else:
		match index:
			0: _tryingSet.setGem00(gem)
			1: _tryingSet.setGem01(gem)
			2: _tryingSet.setGem02(gem)
	_gemIds[index] = id
	img.visible = true
	UIUtils.loadTexture(img, _icon(id))


func getSlotGemEmpty() -> int:
	for i in 3:
		if not (ui("_imgGem0%d" % i) as Control).visible:
			return i
	return -1


# ──────────────────────── Trial ────────────────────────

## CUSTOM_EVENT.INVENTORY_TRIAL_SKIN {id, category, isTrying}
func trial(data) -> void:
	if not (data is Dictionary):
		return
	var itemId: int = data["id"]
	var category: String = data["category"]
	var itemData := ItemData.create(itemId, 10, 10)
	if data.get("isTrying", false):
		unTrialItem(category, itemId)
		return
	if category == CAT.GEM:
		var empty := getSlotGemEmpty()
		if empty >= 0:
			setGem(empty, itemData, true)
		else:
			var gem02 := _tryingSet.getGem02()
			if gem02:
				EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UN_TRIAL_SKIN, gem02.getId())
			setGem(2, itemData, true)
		return
	var prev: ItemData = null
	match category:
		CAT.GUN_SKIN:
			prev = _tryingSet.getGunSkin()
			setGunSkin(itemData, true)
		CAT.WING:
			prev = _tryingSet.getWing()
			setWings(itemData, true)
		CAT.HUD:
			prev = _tryingSet.getHUD()
			setHUD(itemData, true)
		CAT.TRAIL:
			prev = _tryingSet.getTrail()
			setTrail(itemData, true)
	if prev:
		EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UN_TRIAL_SKIN, prev.getId())


func unTrialItem(category: String, itemId: int) -> void:
	var mine := ItemSet.getMine()
	match category:
		CAT.GUN_SKIN:
			var it := _tryingSet.getGunSkin()
			_tryingSet.setGunSkin(null)
			if it:
				setGunSkin(mine.getGunSkin())
		CAT.WING:
			var it := _tryingSet.getWing()
			_tryingSet.setWing(null)
			if it:
				setWings(mine.getWing())
		CAT.HUD:
			var it := _tryingSet.getHUD()
			_tryingSet.setHUD(null)
			if it:
				setHUD(mine.getHUD())
		CAT.TRAIL:
			var it := _tryingSet.getTrail()
			_tryingSet.setTrail(null)
			if it:
				setTrail(mine.getTrail())
		CAT.GEM:
			var gemId := _tryingSet.removeGemById(itemId)
			if gemId >= 0:
				var idx := _gemIds.find(gemId)
				if idx >= 0:
					setGem(idx, null)
				if _tryingSet.getNumGem() == 0:
					setGem(0, mine.getGem00())
					setGem(1, mine.getGem01())
					setGem(2, mine.getGem02())
	EventBus.dispatchCustomEvent(CustomEvent.INVENTORY_UN_TRIAL_SKIN, itemId)


func reloadTrialState() -> void:
	var ids := _tryingSet.getItemIds()
	for item in getItemsUI():
		if ids.has(item.getId()):
			item.setTrial(true)


# ──────────────────────── Super mode ────────────────────────

func _initBtnSuperMode() -> void:
	for i in 3:
		var btn: BaseButton = ui("_btnSuperMode%d" % (i + 1))
		btn.pressed.connect(setSuperModeId.bind(i))
		var txt: Label = ui("_txtSuperMode%d" % (i + 1))
		txt.set_meta(&"txtColor", Utility._settings(txt).font_color)


func setSuperModeId(superModeId: int) -> void:
	if superModeId == _superModeId:
		return
	_superModeId = superModeId
	for i in 3:
		var btn: BaseButton = ui("_btnSuperMode%d" % (i + 1))
		var txt: Label = ui("_txtSuperMode%d" % (i + 1))
		var active := i == superModeId
		btn.disabled = active
		Utility.setTextColor(txt, txt.get_meta(&"txtColor") if active else Color("#e5eef1"))
		Utility.setOutline(txt, Color.WHITE if active else Color("#3e3e3e"), 1)
	_gunSkin.setSuperModeId(superModeId)


# ──────────────────────── Tab ────────────────────────

func reload(items: Array) -> void:
	_tab.reload(items)
	reloadTrialState()
	setItemEquipState(ItemSet.getMine())


func getItemsUI() -> Array:
	return _tab.getCurrentItemUIs() if _tab else []


func getTabSize() -> Vector2:
	return _tab.getTabSize()


func show_tab() -> void:
	_tab.show()


func hide_tab() -> void:
	pass


static func _icon(id: int) -> String:
	var c := ItemsManager.getInstance().getItemConfig(id)
	return c.getIcon() if c else ""

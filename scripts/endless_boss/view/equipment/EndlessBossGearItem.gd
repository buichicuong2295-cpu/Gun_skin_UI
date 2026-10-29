## EndlessBossGearItem — ported from src/game/endless-boss/view/equipment/EndlessBossGearItem.js
## (+ EndlessBossUtils.animCollectGear) A gear cell: rarity background / tag, icon, level, equipped mark, upgrade
## arrow, evolve check / grey, new red dot, glows, broken mark; empty slot icon when no gear.
class_name EndlessBossGearItem
extends BaseNode

var _type := 0
## EndlessBossGearData, or a proto Gear-like Dictionary {rarity, level} (ranking of another player)
var _data = null
var _pressedCallback: Callable = Callable()
var _useEquippedState := false
var _useUpgradeState := false
var _useEvolveState := false
var _useCheatState := false
var _useNewState := false
var _isInPaymentShop := false
var _imgUpgradeOriginPos = null


static func create(data = null) -> EndlessBossGearItem:
	var item := EndlessBossGearItem.new()
	item.syncAllChild(Ccs.EndlessBossGearItem)
	EndlessBossUi.setContainer(item, item.ui("_root"))
	item._initItem()
	if data:
		item.setData(data.getType(), data)
	return item


## a gear item placed in a layout (nested ccs instance)
static func adoptFrom(placeholder: Control) -> EndlessBossGearItem:
	var item := EndlessBossGearItem.new()
	EventUiUtils.adopt(item, placeholder)
	item._initItem()
	return item


func _initItem() -> void:
	for n in ["_imgGlowDark", "_imgGlowLight", "_imgUpgrade", "_imgEquippedBgr", "_imgCheck", "_imgBroken", "_imgRedDot"]:
		(ui(n) as Control).visible = false


func getData(): return _data
func getID() -> int: return _data.getID() if _data and _data is EndlessBossGearData else -1
func getType() -> int: return _type


func setGearInfo(type: int, info) -> void:
	_type = type
	setData(type, info)


func setData(type: int, data) -> void:
	_type = type
	_data = data
	var config = EndlessBossConfig.EBGear.getConfig(type)
	if config == null:
		return
	var gearName: String = config.name
	var rarity := 0
	var level := 1
	if data is EndlessBossGearData:
		rarity = data.getRarityType()
		level = data.getLevel()
	elif data is Dictionary:
		rarity = int(data.get("rarity", 0))
		level = int(data.get("level", 1))
	if not _data:
		(ui("_imgBgrEmpty") as Control).visible = true
		(ui("_layoutBgr") as Control).visible = false
		UIUtils.loadTexture(ui("_imgIconEmpty"), _getImgName(gearName, 0))
		return
	(ui("_imgBgrEmpty") as Control).visible = false
	(ui("_layoutBgr") as Control).visible = true
	if not _isInPaymentShop:
		UIUtils.loadTexture(ui("_imgBgr"), _getImgName("bgr", rarity))
	UIUtils.loadTexture(ui("_imgTagBgr"), _getImgName("tag", rarity))
	UIUtils.loadTexture(ui("_imgTag"), _getImgName(gearName, 0))
	UIUtils.loadTexture(ui("_imgIcon"), _getImgName(gearName))
	if _data is EndlessBossGearData:
		updateEquippedState()
		updateUpgradeState()
		updateEvolveState()
		updateNewState()
		updateCheatState()
	(ui("_txtLevel") as Label).text = Localization.text("txt_level") + "." + str(level)


func _getImgName(subName: String, rarity: int = -1) -> String:
	if rarity >= 0:
		return "endless-boss-equip/gear_%s_%d.png" % [subName, rarity]
	return "endless-boss-equip/gear_%s.png" % subName


func setPressedCallback(callback: Callable) -> void:
	if not _pressedCallback.is_valid() and callback.is_valid():
		GameUtils.initPressableWidget(ui("_root"), _onPressed)
		GameUtils.initPressableWidget(ui("_imgChangeArrow"), _onPressed)
	_pressedCallback = callback


func _onPressed() -> void:
	if _pressedCallback.is_valid():
		_pressedCallback.call(self)


func setUseEquippedState(v: bool) -> void: _useEquippedState = v


func updateEquippedState() -> void:
	(ui("_imgEquippedBgr") as Control).visible = _useEquippedState and _data.isSelected()


func setUseUpgradeState(v: bool) -> void: _useUpgradeState = v


func updateUpgradeState() -> void:
	var img: Control = ui("_imgUpgrade")
	EndlessBossUi.stopMoveUpDown(img)
	if _useUpgradeState:
		if _imgUpgradeOriginPos == null:  # the offsets: the cell may not be in the tree yet (position not laid out)
			_imgUpgradeOriginPos = Vector2(img.offset_top, img.offset_bottom)
		img.offset_top = _imgUpgradeOriginPos.x
		img.offset_bottom = _imgUpgradeOriginPos.y
		img.visible = _data.getInventory().shouldShowUpgradeArrow(_data)
		EndlessBossUi.moveUpDownForever(img, 1.0, 3)
	else:
		img.visible = false


func setUseEvolveState(v: bool) -> void: _useEvolveState = v


## not usable for the evolve: grey (cascade colour of the root)
func updateEvolveState() -> void:
	if _useEvolveState:
		(ui("_root") as CanvasItem).modulate = Color.WHITE if _data.isEvolveEnabled() else Color("#7B7B7B")
		(ui("_imgCheck") as Control).visible = _data.isEvolveChosen()
	else:
		(ui("_imgCheck") as Control).visible = false


func setUseNewState(v: bool) -> void: _useNewState = v


func updateNewState() -> void:
	(ui("_imgRedDot") as Control).visible = _useNewState and _data.isNew()


func setUseCheatState(v: bool) -> void: _useCheatState = v


func updateCheatState() -> void:
	if _useCheatState:
		(ui("_imgCheck") as Control).visible = _data.isSelected()


func setGlowLightVisible(v: bool) -> void:
	var img: Control = ui("_imgGlowLight")
	img.visible = v
	if v:
		EndlessBossUi.scaleIdle(img, 0.9, 2, 0.1)
	else:
		EndlessBossUi._killTween(img, &"_ebIdleTween")


func setGlowDarkVisible(v: bool) -> void:
	(ui("_imgGlowDark") as Control).visible = v


## 1 s later: shows at x2 then shrinks to 0.95 (quintic out)
func setImgBrokenVisible(v: bool) -> void:
	var img: Control = ui("_imgBroken")
	if not v:
		img.visible = false
		return
	img.pivot_offset = img.size * 0.5
	var t := img.create_tween()
	t.tween_interval(1.0)
	t.tween_callback(func():
		img.visible = true
		img.scale = Vector2.ONE * 2)
	t.tween_property(img, "scale", Vector2.ONE * 0.95, 0.5).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


## isSelected2: the forge chosen gear (the selected frame 2 + the change arrow, a bigger icon)
func setInShopPaymentState(isSelected2: bool = false) -> void:
	_isInPaymentShop = true
	(ui("_imgTagBgr") as Control).visible = false
	(ui("_txtLevel") as Control).visible = false
	if not isSelected2:
		UIUtils.loadTexture(ui("_imgBgr"), "endless-boss-payment/chest-rate/gear_chosen_bg.png")
	else:
		(ui("_imgBgr") as Control).visible = false
		(ui("_imgSelected2") as Control).visible = true
		(ui("_imgChangeArrow") as Control).visible = true
		var icon: Control = ui("_imgIcon")
		icon.pivot_offset = icon.size * 0.5
		icon.scale = Vector2.ONE * 1.2


func setIsSelected(v: bool) -> void:
	(ui("_imgSelected") as Control).visible = v


func isSelected() -> bool:
	return (ui("_imgSelected") as Control).visible


## EndlessBossUtils.animCollectGear: up to 10 copies jump around fromPos then fly to toNode; "+amount" at the end.
## fromPos: Cocos world (null = screen centre)
static func animCollectGear(gearData, amount: int, fromPos, toNode: CanvasItem, parent: Node = null, scale: float = 1,
		delay: float = 0, callback: Callable = Callable()) -> void:
	if not gearData or amount <= 0:
		return
	if parent == null:
		parent = ScreenMgr.getCurrScreen()
	if not is_instance_valid(parent) or not is_instance_valid(toNode):
		return
	var win := GameUtils.getWinSize(parent)
	var from: Vector2 = fromPos if fromPos != null else win * 0.5
	amount = mini(amount, 10)
	var toPos := GameUtils.getWorldPosition(toNode)
	var duration := 1.0
	var dist := 200 if amount >= 20 else 150
	var high := dist * 0.5
	var part := 0
	var dt := 0.02 if amount >= 10 else 0.05
	for i in amount:
		var rx := randi_range(0, dist)
		var ry := randi_range(0, dist)
		var x := -rx if part == 0 or part == 3 else rx
		var y := ry if part == 0 or part == 1 else -ry
		var jumpTo := Vector2(from.x + 100, from.y) if amount == 1 else Vector2(from.x + x, from.y + y)
		var wait := delay + dt * i
		var item := create(gearData)
		parent.add_child(item)
		var p0 := GameUtils.toLocal(parent, from)
		var p1 := GameUtils.toLocal(parent, jumpTo)
		var p2 := GameUtils.toLocal(parent, toPos)
		item.position = p0 - item.pivot_offset
		item.modulate.a = 0
		item.scale = Vector2.ONE * scale
		var t := item.create_tween()
		t.tween_interval(wait)
		t.tween_callback(func(): item.modulate.a = 1)
		# cc.jumpTo(half, p1, high, 1) eased out: a parabola up then down to p1
		t.tween_method(func(k: float):
			var pos := p0.lerp(p1, k)
			pos.y -= high * 4 * k * (1 - k)
			item.position = pos - item.pivot_offset, 0.0, 1.0, duration * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(item, "position", p2 - item.pivot_offset, duration * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(item, "modulate:a", 0.0, 0.15)
		t.tween_callback(item.queue_free)
		part = (part + 1) % 4
		if i == amount - 1:
			parent.get_tree().create_timer(duration + wait).timeout.connect(func():
				if is_instance_valid(parent):
					GameUtils.animEarnItem(gearData.getItemID(), amount, parent, toPos)
				if callback.is_valid():
					callback.call())

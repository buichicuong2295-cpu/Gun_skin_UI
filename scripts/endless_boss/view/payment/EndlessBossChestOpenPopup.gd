## EndlessBossChestOpenPopup — ported from src/game/endless-boss/view/payment/EndlessBossChestOpenPopup.js
## The bought chests one by one: chest spine idle ("tap to open"), tap = open (rarity skin) then the gear pops out with
## its type / rarity title; tap again = next chest (fade), after the last one the popup hides. Skip = callback.
class_name EndlessBossChestOpenPopup
extends PopupBehavior

var _manager: EndlessBossManager = null
var _inventory: EndlessBossInventoryData = null
## endless_boss.ChestReward[]
var _chestRewards: Array = []
var _spineChest: EventSpine = null
var _gearWidget: EndlessBossGearItem = null
var _currentIndex := 0
var _chestID := 0
var _inventoryID := 0
var _rarity := 0
var _canOpen := false
var _canUpdateChest := false
var _onSkipCallback: Callable = Callable()


static func showPopup(parent: Node, data: Array) -> EndlessBossChestOpenPopup:
	var p := EndlessBossChestOpenPopup.new()
	p.syncAllChild(Ccs.EndlessBossChestOpenPopup)
	EndlessBossUi.preferOwnNodes(p)
	p._initPopup(0)
	p._manager = EndlessBossManager.getInstance()
	p._inventory = p._manager.getData().getInventory()
	p._gearWidget = EndlessBossGearItem.adoptFrom(p.ui("_gearWidget"))
	p._localize()
	p._initChest()
	ActionUtils.fadeIdle(p.ui("_txtTapToOpen"))
	GameUtils.initPressableWidget(p.ui("_btnSkip"), p._onBtnSkipPressed)
	(p.ui("_root") as Control).gui_input.connect(p._onRootInput)
	PopupManager.showLayer(p, "EndlessBossChestOpenPopup", parent)
	p.setData(data)
	return p


func _localize() -> void:
	(ui("_txtSkip") as Label).text = Localization.text("txt_skip")
	(ui("_txtTapToOpen") as Label).text = Localization.text("TXT_TOUCH_TO_OPEN")


## _root.addClickEventListener
func _onRootInput(e: InputEvent) -> void:
	var released: bool = (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
		and not e.pressed) or (e is InputEventScreenTouch and not e.pressed)
	if released:
		_onRootClicked()


func _onRootClicked() -> void:
	if _canOpen:
		playOpen()
	if _canUpdateChest:
		_currentIndex += 1
		if _currentIndex >= _chestRewards.size():
			hide_popup()
			return
		playUpdateChest()


func _initChest() -> void:
	_spineChest = EventSpine.attach(ui("_nodeChest"), Res.spine_endless_boss_chest)
	# the light beams are "screen" slots, drawn as normal (black) by spine-godot: additive is the closest
	var sprite := _spineChest.getSprite()
	if sprite:
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		sprite.screen_material = add
	_spineChest.setSkin("default")
	_spineChest.setAnimation(0, "wood_Idle", true)


func setData(data: Array) -> void:
	_chestRewards = data
	if _chestRewards.is_empty():
		return
	_currentIndex = 0
	updateChest()
	playIdle()


func updateChest() -> void:
	_canUpdateChest = false
	var chest = _chestRewards[_currentIndex]
	_chestID = int(chest.chestID)
	_inventoryID = int(chest.inventoryID)
	var gear := _inventory.getGear(_inventoryID)
	if not gear:
		return
	_gearWidget.setData(gear.getType(), gear)
	_rarity = gear.getRarityType()
	var txtType: Label = ui("_txtType")
	var typeConfig = EndlessBossConfig.EBGear.getConfig(gear.getType())
	if typeConfig:
		txtType.text = Localization.text(typeConfig.txtName)
	var rarityConfig = EndlessBossConfig.EBRarity.getConfig(_rarity)
	if rarityConfig:
		var header: Control = ui("_imgHeaderRarity")
		var txtRarity: Label = ui("_txtRarity")
		Utility.reloadImageTexture(header, _getImgName("header_rarity", _rarity))
		txtRarity.text = Localization.text("txt_endless_boss_rarity_" + str(_rarity))
		txtRarity.size = txtRarity.get_combined_minimum_size()
		# the header keeps its anchor point; the rarity text centred in it
		var anchor := header.position + header.pivot_offset
		var ratio := header.pivot_offset / header.size if header.size.x > 0 and header.size.y > 0 else Vector2(0.5, 0.5)
		header.size = Vector2(txtRarity.size.x + 40, 70)
		header.pivot_offset = header.size * ratio
		header.position = anchor - header.pivot_offset
		txtRarity.pivot_offset = txtRarity.size * 0.5
		txtRarity.position = Vector2(header.size.x * 0.5 - txtRarity.size.x * 0.5, txtRarity.position.y)
		Utility.setTextColor(txtRarity, Color(rarityConfig.colorTxtRarity))
		var ls := Utility._settings(txtType)
		ls.outline_size = 0
		ls.shadow_color = Color(0, 0, 0, 0)
		Utility.setOutline(txtType, Color(rarityConfig.colorTxtType), 4)
		EndlessBossUi.setShadow(txtType, Color(rarityConfig.colorTxtType), Vector2(0, -2))


func _getImgName(subName: String, rarity: int) -> String:
	return "endless-boss-equip/stat/gear_" + subName + "_" + str(rarity) + ".png"


func _spineConfig():
	var config = EndlessBossConfig.EBChest.getConfig(_chestID)
	return config.get("spine") if config else null


func playIdle() -> void:
	var spine = _spineConfig()
	if not spine or not spine.get("idle"):
		return
	_canOpen = true
	(ui("_txtTapToOpen") as Control).visible = true
	(ui("_nodeGear") as Control).visible = false
	(ui("_nodeTitle") as Control).visible = false
	_spineChest.setSkin("default")
	_spineChest.setAnimation(0, spine.idle, true)


func playUpdateChest() -> void:
	var root: Control = ui("_root")
	EndlessBossUi._killTween(root, &"_ebChestFade")
	var t := root.create_tween()
	root.set_meta(&"_ebChestFade", t)
	t.tween_property(root, "modulate:a", 0.0, 0.2)
	t.tween_callback(func():
		if not is_instance_valid(self):
			return
		updateChest()
		playIdle())
	t.tween_property(root, "modulate:a", 1.0, 0.2)


func playOpen() -> void:
	var spine = _spineConfig()
	if not spine or not spine.get("open"):
		return
	_canOpen = false
	(ui("_txtTapToOpen") as Control).visible = false
	_spineChest.setSkin("0" + str(_rarity))
	# setMix(idle, open, 0.2)
	var sprite := _spineChest.getSprite()
	if sprite and sprite.skeleton_data_res and sprite.skeleton_data_res.find_animation(spine.open):
		var entry = sprite.get_animation_state().set_animation(spine.open, false, 0)
		if entry:
			entry.set_mix_duration(0.2)
	var showRewardDuration := 0.3
	var nodeGear: Control = ui("_nodeGear")
	EndlessBossUi._killTween(nodeGear, &"_ebChestOpen")
	var t := nodeGear.create_tween()
	nodeGear.set_meta(&"_ebChestOpen", t)
	t.tween_interval(0.5)
	t.tween_callback(func():
		if not is_instance_valid(self):
			return
		nodeGear.visible = true
		_showReward(showRewardDuration))
	t.tween_interval(showRewardDuration)
	t.tween_callback(func():
		if not is_instance_valid(self):
			return
		(ui("_nodeTitle") as Control).visible = true
		_canUpdateChest = true)


func _showReward(duration: float) -> void:
	var w := _gearWidget
	EndlessBossUi._killTween(w, &"_ebChestReward")
	EventUiUtils.setPos(w, Vector2.ZERO)
	var to := w.position
	EventUiUtils.setPos(w, Vector2(0, -0.25 * (ui("_root") as Control).size.y))
	w.scale = Vector2.ONE * 0.2
	w.modulate.a = 0
	var t := w.create_tween().set_parallel(true)
	w.set_meta(&"_ebChestReward", t)
	t.tween_property(w, "position", to, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_property(w, "scale", Vector2.ONE, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_property(w, "modulate:a", 1.0, duration * 0.5)


func _onShowDone() -> void:
	super()
	_canOpen = true


func setOnSkipCallback(callback: Callable) -> void: _onSkipCallback = callback


func _onBtnSkipPressed() -> void:
	if _onSkipCallback.is_valid():
		_onSkipCallback.call()

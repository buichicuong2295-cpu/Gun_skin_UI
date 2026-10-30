## Event31Parts — small Event31 widgets (src/game/event/event31/view/): Hammer, Character, Chest, MapCost, MapType,
## ChestType. All are zero-size nodes on their ccs layout (origin = Cocos position).
class_name Event31Parts
extends RefCounted


static func _build(node: BaseNode, layout: String) -> void:
	node.syncAllChild(layout)
	node.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(node._rootNode)


## Event31Hammer.js (layout Ccs.Event31Hammer): "Open" x3 at speed 2, then the callback
class Hammer extends BaseNode:
	static func create() -> Hammer:
		var h := Hammer.new()
		Event31Parts._build(h, Ccs.Event31Hammer)
		h.ui("_spriteHammer").visible = false
		return h

	func play(callback: Callable) -> void:
		ui("_spriteHammer").visible = true
		Sound.playSoundEffect(SoundEffects.event31_xay_cau)
		EventUiUtils.playTimeline(self, "Open", 3, 2.0, callback)


## Event31Character.js (layout Ccs.Event31Character): idle / jump frame loops, "happy" x3
class Character extends BaseNode:
	var _imgChar: Sprite2D

	func _bind() -> void:
		_imgChar = ui("_imgChar")

	func _ready() -> void:
		playAnimIdle()

	func playAnimIdle() -> void:
		FrameAnim.play(_imgChar, ["e31_character_01.png", "e31_character_02.png"], 1.0 / 5, 0)
		EventUiUtils.playTimeline(self, "idle", 1)

	func playCCSAnimIdle() -> void:
		EventUiUtils.playTimeline(self, "idle", 1)

	func playAnimJump() -> void:
		FrameAnim.play(_imgChar, ["e31_character_11.png", "e31_character_12.png"], 1.0 / 5, 0)

	func playAnimHappy(callback: Callable) -> void:
		EventUiUtils.playTimeline(self, "happy", 3, 1.0, callback)


## Event31Chest.js (layout Ccs.Event31Chest): the map's final reward chest (+ "exchange" button)
class Chest extends BaseNode:
	var _info: Event31Data.MapFinalReward = null
	var _pressCallback: Callable
	var _pressItemCallback: Callable
	var _itemID := 0

	func _bind() -> void:
		(ui("_txtExchange") as Label).text = Localization.text("txt_exchange")
		GameUtils.initPressableWidget(ui("_imgItem"), _onItemTouched)
		ui("_btnExchange").visible = false
		TextUtils.fitTextWidth(ui("_txtExchange"), (ui("_btnExchange") as Control).size.x * 0.9)

	func onTouchEndEvent(sender: Control) -> void:
		if sender == ui("_btnExchange") and _pressCallback.is_valid():
			_pressCallback.call()

	func setVisibleBtnChange(v: bool) -> void:
		ui("_btnExchange").visible = v

	func setPressedChange(cb: Callable) -> void: _pressCallback = cb
	func setPressedItem(cb: Callable) -> void: _pressItemCallback = cb

	func _onItemTouched() -> void:
		if _pressItemCallback.is_valid():
			_pressItemCallback.call(_itemID)

	func setInfo(info: Event31Data.MapFinalReward) -> void:
		if not info:
			return
		_info = info
		setGift(info.getGifts()[0])

	func setGift(gift) -> void:
		var img: Control = ui("_imgItem")
		img.visible = true
		_itemID = gift.getID()
		var itemImage := Event31Data.getInstance().getCurrentMapConfig().getImgChest(_itemID)
		if itemImage != "":
			Utility.reloadImageTexture(img, itemImage)
		var text := GameUtils.formatTextAmountItem(_itemID, gift.getAmount(), 13, false)
		(ui("_txtItemAmount") as Label).text = text


## Event31MapCost.js (layout Ccs.Event31MapCost): map button with its name and cost
class MapCost extends BaseNode:
	var _pressCallback: Callable

	func setPressedCallback(cb: Callable) -> void:
		_pressCallback = cb
		GameUtils.initPressableWidget(ui("_panelContainer"), func():
			if _pressCallback.is_valid():
				_pressCallback.call())

	func setInfo(info: Event31Data.MapConfig) -> void:
		if not info:
			return
		var bg: NinePatchRect = ui("_imgBg")
		bg.texture = ResMgr.getTexture(info.getImgMap())  # reloadImageTextureWithOldSize
		(ui("_txtCost") as Label).text = str(int(info.getCost()))
		(ui("_txtTitle") as Label).text = Localization.text(info.getNameKey())


## Event31MapType.js (layout Ccs.Event31MapType): one island in the choose-map popup
class MapType extends BaseNode:
	var _delegate: Object = null
	var _info: Event31Data.MapConfig = null
	var _cost: MapCost = null

	static func create() -> MapType:
		var m := MapType.new()
		Event31Parts._build(m, Ccs.Event31MapType)
		m._cost = MapCost.new()
		EventUiUtils.adopt(m._cost, m.ui("_cost"))
		# the row's own panel (ui() gave the inner cost's _panelContainer: only the cost area selected the map)
		GameUtils.initPressableWidget(m._rootNode.get_node("_panelContainer"), func():
			if m._delegate:
				m._delegate.setMapSelected(m.getMapID()))
		return m

	## UIUtils.setContainer(this, _panelContainer): Cocos height of the row
	func getHeight() -> float:
		return (_rootNode.get_node("_panelContainer") as Control).size.y  # its own (110.78)

	func selected() -> void: ui("_imgTick").visible = true
	func unselected() -> void: ui("_imgTick").visible = false
	func getMapID() -> int: return _info.getId() if _info else 0
	func setDelegate(d: Object) -> void: _delegate = d

	func setInfo(info: Event31Data.MapConfig) -> void:
		_info = info
		if _cost:
			_cost.setInfo(info)
		(ui("_txtRewards") as Label).text = StrUtils.formatStr(Localization.text("txt_e31_gift_format"), [int(info.getBonusRate())])
		var finals := info.getSelectedFinalRewards()
		if not finals:
			return
		var gift = finals.getGifts()[0]
		var itemImage := info.getImgChest(gift.getID())
		if itemImage != "":
			Utility.reloadImageTexture(ui("_imgItem"), itemImage)
		(ui("_txtItemAmount") as Label).text = GameUtils.formatTextAmountItem(gift.getID(), gift.getAmount(), 13, false)


## Event31ChestType (Event31ChooseChestPopup.js, layout Ccs.Event31ChestType): one chest group to pick
class ChestType extends BaseNode:
	var _delegate: Object = null
	var _info: Event31Data.MapFinalReward = null
	var _chest: Chest = null

	static func create() -> ChestType:
		var c := ChestType.new()
		Event31Parts._build(c, Ccs.Event31ChestType)
		c._chest = Chest.new()
		EventUiUtils.adopt(c._chest, c.ui("_chest"))
		c._chest._bind()
		(c.ui("_txtExchange") as Label).text = Localization.text("txt_exchange")
		(c.ui("_txtSelected") as Label).text = Localization.text("txt_e31_selected")
		c.ui("_imgSelected").visible = false
		TextUtils.fitTextWidth(c.ui("_txtExchange"), (c.ui("_btnExchange") as Control).size.x * 0.9)
		GameUtils.initPressableWidget(c._rootNode.get_node("_panelContainer"), c.onSelect)  # (the inner chest has one too)
		return c

	func onTouchEndEvent(sender: Control) -> void:
		if sender == ui("_btnExchange"):
			onSelect()

	func onSelect() -> void:
		if _delegate:
			_delegate.setSelected(getID())

	func getHeight() -> float:
		return (_rootNode.get_node("_panelContainer") as Control).size.y  # 155: ui() gave the inner chest's (116)

	func selected() -> void: ui("_imgSelected").visible = true
	func unselected() -> void: ui("_imgSelected").visible = false
	func getID() -> int: return _info.getGroupId() if _info else 0
	func setDelegate(d: Object) -> void: _delegate = d

	func setInfo(info: Event31Data.MapFinalReward) -> void:
		if _chest:
			_chest.setInfo(info)
		_info = info
		var cfg := ItemsManager.getInstance().getItemConfig(info.getGifts()[0].getID())
		(ui("_txtName") as Label).text = cfg.getName() if cfg else ""  # ItemUtils.getName

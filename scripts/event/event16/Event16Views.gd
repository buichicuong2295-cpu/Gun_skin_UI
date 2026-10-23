## Event16Views — the widgets of the Event16 layer (src/game/event/event16/view/): FruitWidget (a required fruit of an
## exchange, red when short), FruitAmountWidget (my fruit count), RewardWidget (a reward, amount x multiple) and
## MilestoneWidget (one exchange row: fruits -> rewards, - / + multiple held to repeat, exchange button). The layouts
## are the theme's (Event16Manager.getCCS + retheme).
class_name Event16Views
extends RefCounted


static func _fruitTexture(fruitId: int) -> Texture2D:
	return Event16Manager.getInstance().getFrame(Event16Constants.getFruitImageFromId(fruitId))


## UIUtils.fitMax: the layout's image node keeps its rect (anchored); the texture keeps its aspect inside it and the
## node scale makes it fit w x h (the layouts carry their own scale, replaced here)
static func _fit(img: TextureRect, w: float, h: float) -> void:
	if img.texture == null:
		return
	var ts := img.texture.get_size()
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var shown := ts * minf(img.size.x / ts.x, img.size.y / ts.y) if img.size.x > 0 and img.size.y > 0 else ts
	var s := minf(w / shown.x, h / shown.y)
	img.pivot_offset = img.size * 0.5
	img.scale = Vector2(s, s)


static func _load(node: BaseNode, layout: String) -> void:
	node.syncAllChild(Event16Manager.getInstance().getCCS(layout))
	Event16Manager.getInstance().retheme(node)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Event16FruitWidget: a required fruit (centre origin)
class FruitWidget extends BaseNode:
	var _fruitId := -1
	var _currentAmount := 0
	var _requiredAmount := 0
	var _multiple := 1
	var _maxMultiple := 0

	func _init() -> void:
		super()
		Event16Views._load(self, "Event16Fruit")

	func getFruitId() -> int:
		return _fruitId

	func getContainerSize() -> Vector2:
		return (ui("_container") as Control).size

	func setData(fruitId: int, currentAmount: int, requiredAmount: int) -> void:
		_fruitId = fruitId
		var img: TextureRect = ui("_imgFruit")
		img.texture = Event16Views._fruitTexture(fruitId)
		var cs := getContainerSize()
		if Event16Manager.getInstance().getTheme() == Event16Constants.THEME.SUMMER:
			Event16Views._fit(img, cs.x - 5, cs.y - 5)
		else:
			Event16Views._fit(img, cs.x - 10, cs.y * 0.8)
		setRequiredAmount(requiredAmount)
		setCurrentAmount(currentAmount)

	func setCurrentAmount(amount: int) -> void:
		_currentAmount = amount
		_updateUI()

	func setRequiredAmount(amount: int) -> void:
		if amount <= 0:
			return
		_requiredAmount = amount
		(ui("_txtRequiredAmount") as Label).text = str(amount)

	func setMultiple(multiple: int) -> void:
		_multiple = multiple
		(ui("_txtRequiredAmount") as Label).text = str(_requiredAmount * multiple)
		_updateUI()

	func _updateUI() -> void:
		Utility.setTextColor(ui("_txtRequiredAmount"), Color.WHITE if meetRequirement() else Color("#ff6e6e"))

	func meetRequirement() -> bool:
		return _multiple <= _maxMultiple

	func calcMaxMultiple() -> int:
		_maxMultiple = _currentAmount / _requiredAmount if _requiredAmount > 0 else 0
		return _maxMultiple


## Event16FruitAmountWidget: one of my fruits and how many I have
class FruitAmountWidget extends BaseNode:
	var _fruitId := -1

	func _init(fruitId: int = -1, amount: int = 0) -> void:
		super()
		Event16Views._load(self, "Event16FruitAmount")
		_fruitId = fruitId
		var bg: Control = ui("_imgBg")
		var img: TextureRect = ui("_imgFruit")
		img.texture = Event16Views._fruitTexture(fruitId)
		var d := bg.size.y + (10.0 if Event16Manager.getInstance().getTheme() == Event16Constants.THEME.SUMMER else 0.0)
		Event16Views._fit(img, d, d)
		setAmount(amount)

	func getFruitId() -> int:
		return _fruitId

	func getBgSize() -> Vector2:
		return (ui("_imgBg") as Control).size

	func setAmount(amount: int) -> void:
		var t: Label = ui("_txtAmount")
		t.text = MeowUtils.formatNumber(amount, 5, true)
		TextUtils.fitTextWidth(t, 43)


## Event16RewardWidget: a reward item (fit in 70) and its amount below, coloured per theme
class RewardWidget extends Control:
	const DESIGN := 70.0
	var _itemId := 0
	var _amount := 0.0
	var _width := 90.0
	var _txt: Label
	var _img: TextureRect

	func _init(itemId: int, amount: float) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_itemId = itemId
		_amount = amount
		_img = TextureRect.new()
		_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := ItemUtils.getItemImage(itemId)
		_img.texture = Event16Manager.getInstance().getFrame(icon) if Event16Constants.isFruitId(itemId) \
			or itemId == ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET else ResMgr.getFrame(icon)
		if _img.texture:
			var ts := _img.texture.get_size()
			var s := maxf(DESIGN / ts.x, DESIGN / ts.y)  # fitMin
			s = minf(s, DESIGN / minf(ts.x, ts.y))
			_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_img.size = Vector2(DESIGN, DESIGN)
			_img.position = -_img.size * 0.5
		add_child(_img)
		_txt = Utility.createText("", 23)
		add_child(_txt)
		_adjustTheme()
		updateMultiple(1)

	## _initTip: the list taps (Event16Layer, ScrollList.item_clicked) land here
	func hitTip(globalPos: Vector2) -> bool:
		return ItemsManager.getInstance().getItemConfig(_itemId) != null and _img.get_global_rect().has_point(globalPos)

	## a blind box -> its info popup, else Event16Layer shows the item hint
	func onTap() -> void:
		if ItemsManager.getInstance().checkItemGroup(_itemId, ItemConstants.GROUP.BLIND_BOX):
			BlindBoxManager.getInstance().showBlindBoxInfoPopup(_itemId)
		else:
			EventBus.dispatchCustomEvent(Event16Manager.EVENT16_SHOW_ITEM_TIP, {"itemId": _itemId, "node": _img})

	func getWidth() -> float:
		return _width

	## addGlow(isBlindBox): the rotating aura behind an eternal reward (e16_aura_gunskin_2 for a blind box)
	func addGlow(isBlindBox: bool) -> void:
		var glow := TextureRect.new()
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.texture = ResMgr.getFrame("e16_aura_gunskin_2.png" if isBlindBox else "e16_aura_gunskin_1.png")
		if glow.texture == null:
			return
		glow.size = glow.texture.get_size()
		glow.position = -glow.size * 0.5
		glow.pivot_offset = glow.size * 0.5
		glow.scale = Vector2.ONE * 1.3
		glow.show_behind_parent = true  # addChild(glow, -1)
		add_child(glow)
		glow.create_tween().set_loops().tween_property(glow, "rotation_degrees", 360.0, 5.0).as_relative()  # rotateForever(5)


	func updateMultiple(multiple: int) -> void:
		_txt.text = GameUtils.formatTextAmountItem(_itemId, _amount * multiple)
		var ms := _txt.get_minimum_size()
		_txt.size = ms
		_txt.position = Vector2(-ms.x * 0.5, DESIGN / 2 + 10 - ms.y * 0.5)  # y = -design / 2 - 10 (Cocos)

	func _adjustTheme() -> void:
		var T := Event16Constants.THEME
		var conf := {T.TET: [0.9, null, "#74162a"], T.XMAS: [0.95, null, "#537d4c"], T.WOMAN: [0.9, "#ffffff", "#8f3c4e"],
			T.LABOUR: [0.85, "#ffffff", "#8f3c4e"], T.SUMMER: [0.85, "#ffffff", "#273BAD"],
			T.MID_AUTUMN: [0.8, "#ffffff", "#4e5ba5"], T.HALLOWEEN: [0.8, "#ffffff", "#002A38"], T.FRUIT: [0.9, "#a45f39", null],
			T.FALL: [0.85, "#ffffff", "#6e7c26"], T.LOVE: [0.85, "#b13e11", null], T.QIXI_FESTIVAL: [0.85, "#FFFFFF", "#25409C"],
			T.LAC_VIET: [0.85, "#FFFFFF", "#97381E"], T.BLACK_FRIDAY: [0.85, "#FFFFFF", "#1A1A1A"]}
		var theme := Event16Manager.getInstance().getTheme()
		if theme == T.TET:
			_width = 80
		var c: Array = conf.get(theme, [1.0, null, null])
		scale = Vector2.ONE * float(c[0])
		if c[1] != null:
			Utility.setTextColor(_txt, Color(c[1]))
		if c[2] != null:
			Utility.setOutline(_txt, Color(c[2]), 2)


## Event16MilestoneWidget: one exchange row
class MilestoneWidget extends BaseNode:
	var _milestoneId := -1
	var _fruitWidgets: Array = []
	var _rewardWidgets: Array = []
	var _multiple := 1
	var _maxMultiple := 0
	var _holdDir := 0
	var _holdStep := 1
	var _holdTimer := 0.0

	func getRewardWidgets() -> Array:
		return _rewardWidgets

	func _init() -> void:
		super()
		Event16Views._load(self, "Event16Milestone")
		var lm: Control = ui("_layoutMilestone")
		custom_minimum_size = Vector2(lm.size.x, lm.size.y + 8)
		size = custom_minimum_size
		ui("_frameEternal1").visible = false
		(ui("_txtReward") as Label).text = Localization.text("REWARD_TILE")
		(ui("_btnExchange") as BaseButton).pressed.connect(onClickExchange)
		for pair in [["_btnAdd", 1], ["_btnMinus", -1]]:
			var b: BaseButton = ui(pair[0])
			var dir: int = pair[1]
			b.button_down.connect(func():
				_holdDir = dir
				_holdStep = 1
				_holdTimer = 0.0
				_tryStep())
			b.button_up.connect(func(): _holdDir = 0)
		set_process(true)

	## held + / -: one step now, then every 0.1 s by a growing step
	func _process(dt: float) -> void:
		if _holdDir == 0:
			return
		_holdTimer += dt
		if _holdTimer >= 0.1:
			_holdTimer = 0
			_tryStep()

	func _tryStep() -> void:
		_adjustMultiple(_holdDir * _holdStep)
		_holdStep += 1

	func _adjustMultiple(v: int) -> void:
		var n := _multiple + v
		if n <= 0:
			n = 1
			_holdDir = 0
		elif n > _maxMultiple:
			n = maxi(_maxMultiple, 1)
			_holdDir = 0
		_multiple = n
		_updateItemState()

	func getMilestoneId() -> int:
		return _milestoneId

	func setData(m: Event16Data.Milestone, currentFruit: Dictionary) -> void:
		_milestoneId = m.getMilestoneId()
		_createFruitWidgets(m.getRequiredFruitInfo(), currentFruit)
		_createRewards(m.getRewards())
		_updateMaxMultiple()
		_multiple = 1
		_updateItemState()

	## layoutHorizontal: centred around a point, step dx
	static func _row(nodes: Array, center: Vector2, dx: float) -> void:
		var n := nodes.size()
		for i in n:
			nodes[i].position = center + Vector2((i - (n - 1) * 0.5) * dx, 0)

	func _createFruitWidgets(info: Dictionary, current: Dictionary) -> void:
		var lay: Control = ui("_layoutFruits")
		for id in info:
			var f := FruitWidget.new()
			f.setData(int(id), int(current.get(int(id), 0)), int(info[id]))
			lay.add_child(f)
			_fruitWidgets.append(f)
		_row(_fruitWidgets, Vector2(lay.size.x / 2, lay.size.y * (1 - 0.65)), 52)

	func _createRewards(rewards: Array) -> void:
		var lay: Control = ui("_layoutRewards")
		var special := false
		var blindBox := false
		var w: RewardWidget = null
		for r in rewards:
			w = RewardWidget.new(r.getID(), r.getAmount())
			lay.add_child(w)
			_rewardWidgets.append(w)
			# check special item
			if EndlessBossUtils.isEternalConfig(ItemsManager.getInstance().getItemConfig(r.getID())):
				special = true
				w.addGlow(ItemsManager.getInstance().checkItemGroup(r.getID(), ItemConstants.GROUP.BLIND_BOX))
			if ItemsManager.getInstance().checkItemGroup(r.getID(), ItemConstants.GROUP.BLIND_BOX):
				blindBox = true
		if w:
			var center := Vector2(lay.size.x / 2, lay.size.y * (1 - 0.6))
			if Event16Manager.getInstance().getTheme() == Event16Constants.THEME.HALLOWEEN:
				center.x += 10
			_row(_rewardWidgets, center, w.getWidth() * w.scale.x + 5)
		setSpecialMilestone(special, blindBox)

	## the eternal frame of a special exchange (the first one, or eternal rewards)
	func setSpecialMilestone(on: bool, isBlindBox: bool) -> void:
		var f: TextureRect = ui("_frameEternal1")
		f.visible = on
		var tex := Event16Manager.getInstance().getFrame("e16_frame_eternity_3.png" if isBlindBox else "e16_frame_eternity_1.png")
		if tex:
			f.texture = tex
		match Event16Manager.getInstance().getTheme():
			Event16Constants.THEME.LAC_VIET, Event16Constants.THEME.BLACK_FRIDAY: UIUtils.setCocosWidth(f, 585)
			Event16Constants.THEME.MID_AUTUMN: UIUtils.setCocosWidth(f, 570)

	func updateCurrentFruit(current: Dictionary) -> void:
		for f in _fruitWidgets:
			f.setCurrentAmount(int(current.get(f.getFruitId(), 0)))
		_updateMaxMultiple()
		if _multiple > _maxMultiple:
			_multiple = maxi(_maxMultiple, 1)
		_updateItemState()

	func _updateMaxMultiple() -> void:
		var m := 1 << 30
		for f in _fruitWidgets:
			m = mini(m, f.calcMaxMultiple())
		_maxMultiple = m

	func _updateItemState() -> void:
		var can := _multiple <= _maxMultiple
		for f in _fruitWidgets:
			f.setMultiple(_multiple)
		for r in _rewardWidgets:
			r.updateMultiple(_multiple)
		var btn: BaseButton = ui("_btnExchange")
		btn.modulate = Color.WHITE if can else Color(0.6, 0.6, 0.6)  # setBright
		btn.set_meta(&"bright", can)
		Utility.setOutline(ui("_txtExchange"), Color("#0a821a") if can else Color("#646464"), 1)
		var t: Label = ui("_txtExchange")
		t.text = Localization.text("txt_exchange") + " x" + str(_multiple)
		TextUtils.fitTextWidth(t, btn.size.x - 10)
		(ui("_btnMinus") as BaseButton).disabled = _multiple <= 1
		(ui("_btnAdd") as BaseButton).disabled = _multiple >= _maxMultiple

	func canExchange() -> bool:
		return bool((ui("_btnExchange") as BaseButton).get_meta(&"bright", false))

	func onClickExchange() -> void:
		if canExchange():
			Event16NetworkHandler.getInstance().sendExchangeRequest(_milestoneId, _multiple)
		else:
			Event16NetworkHandler.showPopupOutOfFreemodeEventToken(Event16Manager.getInstance().getConfig().getEventTokenKey())

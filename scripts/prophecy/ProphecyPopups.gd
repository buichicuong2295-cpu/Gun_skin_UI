## ProphecyPopups — the popups of src/game/prophecy/view/ (+ the aladdin / fortune-cookies theme behaviours):
## - ResultPopup: ProphecyResultPopup.js (the stick number, the roll type, the poem, the rewards; the stars of the
##   lamp / cookie themes, the ribbon of the cookie)
## - GuideLayer: ProphecyGuideLayer.js (the steps scaling in one after another, the buffs / gold / gem hints)
class_name ProphecyPopups
extends RefCounted

const THEME := ProtoEnum.prophecy.Theme_


## UIUtils.createImageView(frame): an image of the frame's size, anchor at its centre
static func createImageView(frame: String) -> TextureRect:
	var img := TextureRect.new()
	img.texture = ResMgr.getTexture(frame)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if img.texture:
		img.size = img.texture.get_size()
	img.pivot_offset = img.size * 0.5
	return img


# ──────────────────────── ProphecyResultPopup ────────────────────────

class ResultPopup extends PopupBehavior:
	const NUM_FRAMES := 20

	var _rewardWidgets: Array = []  # ProphecyWidgets.RewardWidget[]
	var _hintDelegate: ItemHintDelegate = null
	var _claimCallback: Callable
	var _number := 0
	var _numStar := 0
	var _theme := 0
	var _starts: Array = []
	var _imgRibbonWidth := 0.0
	var _stepWidth := 0.0
	var _root: Control
	var _gridRewards: Control
	var _txtStickNumber: Label
	var _txtStickType: Label
	var _txtPoem: Label
	var _txtYouReceived: Label
	var _layoutClaim: Control
	var _layoutShare: Control
	var _layoutTop: Control
	var _nodeBg: Control
	var _panelRibbon: Control
	var _spineLamp: EventSpine = null
	var _spineCookies: EventSpine = null

	## the instanced layout of the layer becomes the popup
	func bindLayout() -> void:
		_theme = ProphecyThemeUtils.getTheme()
		setKeepOnHide(true)
		_root = ui("_root")
		_gridRewards = ui("_gridRewards")
		_gridRewards.add_theme_stylebox_override("panel", StyleBoxEmpty.new())  # (UserData IgnoreFill)
		_txtStickNumber = ui("_txtStickNumber")
		_txtStickType = ui("_txtStickType")
		_txtPoem = ui("_txtPoem")
		_txtYouReceived = ui("_txtYouReceived")
		_layoutClaim = ui("_layoutClaim")
		_layoutShare = ui("_layoutShare")
		_layoutTop = ui("_layoutTop")
		_nodeBg = ui("_nodeBg")
		_initPopup(220 if _isThemed() else PopupBehavior.BGR_ALPHA)
		GameUtils.initPressableWidget(_layoutClaim, _onClaimPressed)
		GameUtils.initPressableWidget(_layoutShare, _onSharePressed)
		match _theme:
			THEME.Aladdin:
				_spineLamp = ProphecyWidgets.attachSpine(ui("_spineLamp"), Res.spine_prophecy_lamp, "idle", true)
				ProphecyWidgets.attachSpine(ui("_spineLantern"), Res.spine_prophecy_lantern, "idle", true)
			THEME.FortuneCookies:
				_spineCookies = ProphecyWidgets.attachSpine(ui("_nodeSpineCookies"), Res.spine_prophecy_fortune_cookie, "idle_open", true)
		(ui("_txtClaim") as Label).text = Localization.text("TXT_CLAIM")
		TextUtils.fitTextWidth(_txtYouReceived, _layoutTop.size.x)
		_rewardWidgets = []
		_initData()
		_layoutText()

	func _isThemed() -> bool:
		return _theme == THEME.Aladdin or _theme == THEME.FortuneCookies

	func ovr_rootNode() -> Control:
		return _root

	func _initData() -> void:
		if _isThemed():
			_starts = [ui("_start1"), ui("_start2"), ui("_start3")]
		if _theme == THEME.FortuneCookies:
			_panelRibbon = ui("_panelRibbon")
			_imgRibbonWidth = _panelRibbon.size.x

	func _layoutText() -> void:
		match _theme:
			THEME.Aladdin:
				_gridRewards.visible = false
			THEME.FortuneCookies:
				ProphecyWidgets.setWidth(_panelRibbon, 136)
				_stepWidth = (_imgRibbonWidth - _panelRibbon.size.x) / NUM_FRAMES
				_gridRewards.visible = false
				ui("_nodeSpineCookies").visible = false

	func setData(rollResult: ProphecyData.RollResultData) -> void:
		setNumber(rollResult.number)
		setRollType(rollResult.rollType)
		setRewards(rollResult.itemRewards)

	func setNumber(number: int) -> void:
		_number = number
		_txtStickNumber.text = str(number)
		_txtPoem.text = ProphecyThemeUtils.getPoem()
		ProphecyWidgets.fitMultipleLine(_txtPoem)

	## items: RewardItemData[]
	func setRewards(items: Array) -> void:
		_gridRewards.visible = false
		for w in _rewardWidgets:
			w.queue_free()
		_rewardWidgets = []
		for item in items:
			var widget := ProphecyWidgets.RewardWidget.create()
			widget.setData(item)
			widget.setPressedCallback(_onPressedRewardWidget)
			_rewardWidgets.append(widget)
			_gridRewards.add_child(widget)
		relayoutByRewards()

	## scaled by the count, 4 columns (5+: 3 then 2)
	func relayoutByRewards() -> void:
		var rewardCnt := _rewardWidgets.size()
		var scales := [1.4, 1.4, 1.3, 1.1, 1.0]
		var d := 90.0
		match _theme:
			THEME.Aladdin:
				scales = [1.5, 1.5, 1.1, 0.9, 0.9]
				d = 110
			THEME.FortuneCookies:
				scales = [1.5, 1.5, 1.4, 1.2, 1.2]
				d = 110
		var s: float = scales[rewardCnt - 1] if rewardCnt >= 1 and rewardCnt <= scales.size() else 1.0
		var maxCol := 3 if rewardCnt > 4 else 4
		_gridRewards.pivot_offset = _gridRewards.size * 0.5
		_gridRewards.scale = Vector2(s, s)
		EventUiUtils.layoutGrid(_rewardWidgets, _gridRewards.size * 0.5, d, d, maxCol)

	func _onPressedRewardWidget(widget: Control, itemId: int) -> void:
		if _hintDelegate:
			_hintDelegate.showItemHintAtNode(itemId, 0, widget, 20)

	## the title of the roll type (the cookie theme colours it)
	func setRollType(rollType: int) -> void:
		_layoutText()
		var RT := ProtoEnum.prophecy.RollType
		var key := ""
		var numStar := 0
		var colors: Array = []
		if _theme == THEME.FortuneCookies:
			match rollType:
				RT.NORMAL:
					key = "txt_fortune_cookies_type_1"
					numStar = 1
					colors = ["#D8FFBC", "#005819", "#065F50"]
				RT.LUCK:
					key = "txt_fortune_cookies_type_2"
					numStar = 2
					colors = ["#FFEBF4", "#C30345", "#A6043B"]
				RT.SUPER_LUCK:
					key = "txt_fortune_cookies_type_3"
					numStar = 3
					colors = ["#FFEBFE", "#B8009C", "#900088"]
		else:
			match rollType:
				RT.NORMAL:
					key = "txt_prophecy_roll_type_1"
					numStar = 1
				RT.LUCK:
					key = "txt_prophecy_roll_type_2"
					numStar = 2
				RT.SUPER_LUCK:
					key = "txt_prophecy_roll_type_3"
					numStar = 3
		if key != "":
			_txtStickType.text = Localization.text(key)
		setNumStar(numStar)
		if colors.size() == 3:
			LabelStyle.setTextColor(_txtStickType, Color(colors[0]))
			LabelStyle.enableOutline(_txtStickType, Color(colors[1]), 2)
			LabelStyle.enableShadow(_txtStickType, Color(colors[2]), Vector2(0, -4))

	func setNumStar(numStar: int) -> void:
		if not _isThemed():
			return
		_numStar = numStar
		for i in _starts.size():
			_starts[i].visible = i < numStar
			if _starts[i].visible:
				_starts[i].modulate.a = 0
		if _theme == THEME.Aladdin:
			_txtPoem.modulate.a = 0

	## the lamp gem / the cookie level of the pack, the cookie ribbons and poem outline
	func setPriceId(priceId: int) -> void:
		if not _isThemed():
			return
		if priceId == 0:
			priceId = 1
		if _theme == THEME.Aladdin:
			if priceId >= 1 and priceId <= 7:
				_spineLamp.setSkin("gem_" + str(priceId))
			return
		if priceId >= 1 and priceId <= 7:
			_spineCookies.setSkin("lvl_" + str(priceId))
		var outline := {1: "#43190f", 2: "#164c2f", 3: "#111d63", 4: "#631f11", 5: "#3e1163", 6: "#631f11", 7: "#3e1163"}
		LabelStyle.enableOutline(_txtPoem, Color(outline.get(priceId, "#43190f")), 2)
		if priceId >= 1 and priceId <= 7:
			for k in [1, 2, 3]:
				UIUtils.loadTexture(ui("_imgRibbon" + str(k)), "prophecy_ribbon_%d_lv%d.png" % [k, priceId])

	## ShareImageModule.shareBoard is not ported: the share button hides, claim moves to the centre
	func _onSharePressed() -> void:
		_layoutShare.visible = false
		EventUiUtils.setX(_layoutClaim, 0)
		ProphecyManager.clientLog("ProphecyShare")

	func _onClaimPressed() -> void:
		hide_popup()

	func getRewardWidgets() -> Array: return _rewardWidgets

	func _onHide() -> void:
		if _hintDelegate:
			_hintDelegate.hideItemHint()
		super()

	func setClaimCallback(cb: Callable) -> void: _claimCallback = cb
	func setItemHintDelegate(d: ItemHintDelegate) -> void: _hintDelegate = d

	func playShowAnimation(callback: Callable) -> void:
		match _theme:
			THEME.Aladdin:
				scale = Vector2.ONE
				modulate.a = 1
				ActionGame.doZoomIn(_root, 0.0, callback)
				_fadeBgr()
				_layoutShare.visible = true
				EventUiUtils.playTimeline(self, "init")
			THEME.FortuneCookies:
				scale = Vector2.ONE
				modulate.a = 1
				EventUiUtils.playTimeline(self, "show", 1, 1.0, callback)
				_fadeBgr()
				_layoutShare.visible = true
			_:
				super(callback)

	func _fadeBgr() -> void:
		if _bgr:
			_bgr.modulate.a = 0
			_bgr.create_tween().tween_property(_bgr, "modulate:a", _bgrOpacity, 0.2)

	func _onShowDone() -> void:
		super()
		showStars()

	## basic: the rewards appear; themes: the stars pop one after another, then the rewards
	func showStars() -> void:
		if not _isThemed():
			_gridRewards.visible = true
			return
		var delay := 0.5
		for i in _starts.size():
			var star: Control = _starts[i]
			if star and star.visible:
				var callback := Callable()
				if i >= _numStar - 1:
					if _theme == THEME.Aladdin:
						callback = func(): EventUiUtils.playTimeline(self, "show", 1, 1.0, showRewards)
					else:
						callback = showRewards
				var s := star.scale.x if _theme == THEME.Aladdin else 1.0
				ProphecyWidgets.scalePopup(star, s * 2, s, delay, callback)
				delay += 0.25

	func showRewards() -> void:
		if _theme == THEME.Aladdin:
			Sound.playSoundEffect(SoundEffects.aladdin_reward)
		_gridRewards.visible = true
		_nodeBg.visible = false
		var dtime := 0.0
		for i in _rewardWidgets.size():
			_rewardWidgets[i].modulate.a = 0
		for i in _rewardWidgets.size():
			var callback := playAnimText if i == _rewardWidgets.size() - 1 else Callable()
			ProphecyWidgets.zoomPopup(_rewardWidgets[i], 0.0, 1.0, dtime, callback)
			dtime += 0.25

	## the lamp: the poem / share / claim fade in; the cookie: the ribbon unrolls in 20 frames
	func playAnimText() -> void:
		match _theme:
			THEME.Aladdin:
				_txtPoem.modulate.a = 0
				_txtPoem.create_tween().tween_property(_txtPoem, "modulate:a", 1.0, 0.5)
				ProphecyWidgets.fadeIn(_layoutShare, 0.5, Callable(), 0.7)
				ProphecyWidgets.fadeIn(_layoutClaim, 0.5, Callable(), 0.7)
			THEME.FortuneCookies:
				var t := _panelRibbon.create_tween()
				for i in NUM_FRAMES:
					t.tween_interval(1.0 / 60)
					t.tween_callback(func(): ProphecyWidgets.setWidth(_panelRibbon, minf(_panelRibbon.size.x + _stepWidth, _imgRibbonWidth)))


# ──────────────────────── ProphecyGuideLayer ────────────────────────

class GuideLayer extends PopupBehavior:
	var _hintDelegate: ItemHintDelegate = null
	var _stepNodes: Array = []

	static func create() -> GuideLayer:
		var g := GuideLayer.new()
		g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		g.syncAllChild(ProphecyThemeUtils.getCCSFile("ProphecyGuideLayer"))
		g._initUI()
		return g

	func _initUI() -> void:
		_initPopup(220)
		setKeepOnHide(true)
		_hintDelegate = ItemHintDelegate.new(self)
		_stepNodes = [ui("_layoutNumberStep1"), ui("_txtGuide1"), ui("_layoutItems"), ui("_layoutOtherItems"),
			ui("_layoutNumberStep2"), ui("_txtGuide2"), ui("_txtGuide3"), ui("_layoutMilestone"), ui("_txtTapToClose")]
		_hideNodes()
		ActionUtils.fadeIdle(ui("_txtTapToClose"))

	func _ready() -> void:
		super()
		_initLayoutItems()
		ProphecyWidgets.fitMultipleLine(ui("_txtGuide1"))
		ProphecyWidgets.fitMultipleLine(ui("_txtGuide2"))

	## the buffs (2 rows, scaled down when taller than the layout), gold and gem; a tap shows the item hint
	func _initLayoutItems() -> void:
		var layoutItems: Control = ui("_layoutItems")
		var icons := []
		for buff in ProphecyManager.getInstance().getData().getBuffs():
			var icon := ProphecyPopups.createImageView(ItemUtils.getItemImage(buff.getId()))
			layoutItems.add_child(icon)
			EventUiUtils.fitMin(icon, 90, 90)
			var buffId: int = buff.getId()
			GameUtils.initPressableWidget(icon, func(): _hintDelegate.showItemHintAtNode(buffId, 0, icon, 30))
			icons.append(icon)
		var maxRowCount := 2
		var maxColumnCount := maxi(ceili(icons.size() / float(maxRowCount)), 1)
		EventUiUtils.layoutGrid(icons, layoutItems.size * 0.5, 100, 100, maxColumnCount)
		var s := layoutItems.size.y / (100.0 * maxRowCount)
		if s < 1:
			layoutItems.scale = Vector2(s, s)
		var layoutOther: Control = ui("_layoutOtherItems")
		for c in layoutOther.get_children():
			c.queue_free()
		icons = []
		for itemId in [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM]:
			var icon := ProphecyPopups.createImageView(ItemUtils.getItemImage(itemId))
			layoutOther.add_child(icon)
			EventUiUtils.fitMin(icon, 70, 70)
			var id: int = itemId
			GameUtils.initPressableWidget(icon, func(): _hintDelegate.showItemHintAtNode(id, 0, icon, 20))
			icons.append(icon)
		EventUiUtils.layoutHorizontal(icons, layoutOther.size * 0.5, 80)

	func _hideNodes() -> void:
		for n in _stepNodes:
			n.scale = Vector2.ZERO

	## each step scales in 0.15 s after the previous one (easeBackOut)
	func _showNodes() -> void:
		for i in _stepNodes.size():
			var n: Control = _stepNodes[i]
			if is_instance_valid(n):
				var t := n.create_tween()
				t.tween_interval(i * 0.15)
				t.tween_property(n, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _onHideDone() -> void:
		super()
		_hideNodes()

	func _onShowDone() -> void:
		super()
		_showNodes()

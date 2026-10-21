## OracleSphereScene — ported from src/game/mini-game/menu/slot-three/view/oracle-sphere/OracleSphereScene.js
## (layout Ccs.OracleSphereScene, PopupBehavior mixin). Slot 3 ("Quả cầu tiên tri"): bet with +/-, push to spin the
## three orbs (hold 0.5 s = auto spin), NPC speech shows the prize, jackpot board counts up, x2 exp item.
## Added on the lobby by SlotThreeManager.showFeature; leaving sends SLOT_THREE_LEAVE (onExit).
## TODO(GĐ2): CUSTOM_EVENT.UN_HIGH_LIGHT_USER_INFO, LobbyScene.checkExpMinigameGained
class_name OracleSphereScene
extends PopupBehavior

const ButtonState := {RELEASED = "Released", PRESSED = "Pressed", HOLD = "Hold"}
const RT := SlotThreeData.RESULT_TYPE

var _btnSpintState: String = ButtonState.RELEASED
var _isRunning := false
var _autoSpin := false
var _haveRanking := true
var _currGold := 0.0
var _interval := 4.0
var _lastTimeUpdate := 0.0
var _icon1Id := 12
var _icon2Id := 12
var _icon3Id := 12
var _unit := 0.0
var _prize := 0.0
var _rewardJackpot := 0.0
var _desGoldJackpot := 0.0
var _isSpinned := true
var _timeTouchBegan := 0
var _countingTouch := false
var _spineListen := false
var _goldTimer: Timer = null
var _itemSkill: MiniGameItemSkill = null
var _resultLayer: SlotThreeResultLayer = null
var _spineNPC: SpineSprite = null
var _spineOrbs: SpineSprite = null


func _init() -> void:
	super()
	syncAllChild(Ccs.OracleSphereScene)
	offTouchSound()
	_initSpines()
	_initData()
	_initEvents()
	_initState()
	_initGUIs()
	_localize()


## ck.Spine children of the _spineNPC / _spineOrbs placeholders (position / scale come from the layout)
func _initSpines() -> void:
	_spineNPC = _addSpine(ui("_spineNPC"), Res.spine_minigames_npc_oracle_sphere, "idle")
	_spineOrbs = _addSpine(ui("_spineOrbs"), Res.spine_minigames_npc_oracle_sphere, "orb_idle")


func _addSpine(holder: Control, atlas: String, anim: String) -> SpineSprite:
	var sp := SpineUtils.createFromAtlas(atlas)
	if sp == null:
		return null
	holder.add_child(sp)
	sp.get_animation_state().set_animation(anim, true, 0)
	sp.animation_completed.connect(_onSpineCompleted)
	return sp


func _localize() -> void:
	(ui("_txtSpin") as Label).text = Localization.text("txt_push")
	(ui("_txtHintSpint") as Label).text = Localization.text("txt_hold_to_auto")
	(ui("_txtBet") as Label).text = Localization.text("txt_bet_amount")


## run in _ready (the stretched layout only has its real sizes in the tree); the JS ctor reads the design sizes
func _adjust() -> void:
	# Utility.adjustExpansionBackground: cover a taller / wider window
	var bg: Control = ui("_imgBackground")
	bg.visible = true  # hidden in the .csd, visible in the shipped _ccs/oracle-sphere.js
	var win := GameUtils.getWinSize(self)
	var k := maxf(win.x / bg.size.x, win.y / bg.size.y)
	if k > 1:
		bg.scale = Vector2.ONE * k
	UIUtils.setCocosY(ui("_nodeOrbs"), (ui("_imgTable") as Control).size.y - 5)
	var spin: Control = ui("_btnSpin")
	var bar: Control = ui("_imgBarBet")
	UIUtils.setCocosY(bar, UIUtils.getCocosY(spin) + spin.size.y + bar.size.y * 0.5)
	UIUtils.setCocosY(ui("_nodeNPC"), (ui("_imgTable") as Control).size.y + 300)


func _initData() -> void:
	_btnSpintState = ButtonState.RELEASED
	_isRunning = false
	_autoSpin = false
	_haveRanking = true
	_currGold = 0
	_interval = 4
	_lastTimeUpdate = Time.get_unix_time_from_system()
	_icon1Id = 12
	_icon2Id = 12
	_icon3Id = 12
	_unit = 0
	_prize = 0
	_rewardJackpot = 0
	_isSpinned = true


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_layoutBack"), hide_popup)
	GameUtils.initPressableWidget(ui("_layoutHelp"), _onLayoutHelpPressed)
	GameUtils.initPressableWidget(ui("_layoutGold"), _onLayoutGoldPressed)
	var spin: BaseButton = ui("_btnSpin")
	spin.button_down.connect(_onTouchBtnSpinBegan)
	spin.button_up.connect(_onTouchBtnSpinEnded)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnIncreaseBet"):
		_onBtnIncreaseGoldBetClicked()
	elif sender == ui("_btnDecreaseBet"):
		_onBtnDecreaseGoldBetClicked()


## the spin button has no pressed zoom (setPressedActionEnabled(false))
func _pressFx(b: Control, down: bool) -> void:
	if b != ui("_btnSpin"):
		super(b, down)


func _initState() -> void:
	(ui("_imgIconRanking") as Control).visible = false
	(ui("_imgBackground") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(bg, true, true)


func _initGUIs() -> void:
	_addGUIItemSkill()
	_initJackpot()
	_initEffectRewardLayer()


func _addGUIItemSkill() -> void:
	var amount := ItemsManager.getInstance().getItemAmount(ItemConstants.ITEM_ID.X2EXP)
	_itemSkill = MiniGameItemSkill.create(ItemConstants.ITEM_ID.X2EXP, amount)
	_itemSkill.setDelegate(SlotThreeManager.getInstance())
	(ui("_nodeX2Exp") as Control).add_child(_itemSkill)


func _initJackpot() -> void:
	var data := SlotThreeData.getInstance()
	if data.hasJackpot():
		_desGoldJackpot = data.calJackpotGoldWithBetValue()
		setJackpotRewardString(_desGoldJackpot)
		var board: Sprite2D = ui("_imgBoardJackpot")
		var h := board.texture.get_size().y if board.texture else 0.0
		# (w * 0.5, h * 0.45) of the sprite -> centred sprite space
		var particle := UIUtils.addParticleEffect(board, Res.blink_plist, Vector2(0, h * 0.45 - h * 0.5), false)
		if particle:
			particle.scale = Vector2.ONE * 1.1
			particle.z_index = 3


func _initEffectRewardLayer() -> void:
	_resultLayer = SlotThreeResultLayer.new()
	_resultLayer.visible = false
	_resultLayer.z_index = 2
	var hud: Control = ui("_pnlHud")
	hud.add_child(_resultLayer)
	_resultLayer.position = hud.size * 0.5


func _onLayoutHelpPressed() -> void:
	var infoLayer := get_node_or_null("info_layer") as SlotThreeTutorialPopup
	if not infoLayer:
		infoLayer = SlotThreeTutorialPopup.new()
		infoLayer.name = "info_layer"
		infoLayer.z_index = 10
		add_child(infoLayer)
	infoLayer.show_popup()


func _onLayoutGoldPressed() -> void:
	PopupRuleManager.popupBankruptFromUserAction(true)


# ──────────────────────── Bet ────────────────────────

func _showToastNotEndTurn() -> void:
	GuiSystemToast.hideSystemAllToast()
	GuiSystemToast.showSystemToast(Localization.text("sm_not_end_turn"))


func _onBtnIncreaseGoldBetClicked() -> void:
	if SlotThreeManager.getInstance().checkCanChangeBet():
		SlotThreeData.getInstance().increaseGoldBet()
		_updateGoldBet()
		updatePrizeFirst()
		SlotThreeNetworkHandler.getInstance().sendSlotThreeJackpotInfo()
	else:
		_showToastNotEndTurn()


func _onBtnDecreaseGoldBetClicked() -> void:
	if SlotThreeManager.getInstance().checkCanChangeBet():
		SlotThreeData.getInstance().decreaseGoldBet()
		_updateGoldBet()
		updatePrizeFirst()
		SlotThreeNetworkHandler.getInstance().sendSlotThreeJackpotInfo()
	else:
		_showToastNotEndTurn()


func _updateGoldBet() -> void:
	var data := SlotThreeData.getInstance()
	var txt: Label = ui("_txtGoldBet")
	txt.text = MeowUtils.formatNumber(data.getCurrentGoldBet(), 13, true)
	TextUtils.fitTextWidth(txt, 280)
	var inc: BaseButton = ui("_btnIncreaseBet")
	var dec: BaseButton = ui("_btnDecreaseBet")
	inc.disabled = false
	dec.disabled = false
	GameUtils.setGrayScaleEnabled(inc, false)
	GameUtils.setGrayScaleEnabled(dec, false)
	var state := data.getStateBet()
	if state == -1:
		dec.disabled = true
		GameUtils.setGrayScaleEnabled(dec, true)
	elif state == 1:
		inc.disabled = true
		GameUtils.setGrayScaleEnabled(inc, true)


func animHighLightPrize() -> void:
	if _prize <= 0:
		if not SlotThreeManager.getInstance().checkIsAutoSpin():
			setStringSpinMiss()
		return
	setPrizeString(_prize)
	var text: Control = ui("_txtPrize")
	var speech: Control = ui("_imgSpeech")
	_changeParent(text, self, 3)
	var t := create_tween()
	t.tween_interval(1.25)
	t.tween_callback(func(): _changeParent(text, speech, 1))
	t.tween_interval(0.75)
	t.tween_callback(func(): speech.visible = false)
	text.pivot_offset = text.size * 0.5
	var s := text.create_tween()
	s.tween_property(text, "scale", Vector2.ONE * 1.15, 10.0 / 30)
	s.tween_interval(21.0 / 30)
	s.tween_property(text, "scale", Vector2.ONE, 10.0 / 30)


## Utility.changeParent(node, parent, zOrder): keep the node where it is on screen
func _changeParent(node: Control, parent: Node, z: int) -> void:
	if not is_instance_valid(node) or not is_instance_valid(parent):
		return
	var g := node.global_position
	node.get_parent().remove_child(node)
	parent.add_child(node)
	node.global_position = g
	node.z_index = z


# ──────────────────────── Jackpot & prize ────────────────────────

func updateIcons() -> void:
	Utility.reloadImageTexture(ui("_imgIcon1"), SlotThreeData.getImageFlat(_icon1Id))
	Utility.reloadImageTexture(ui("_imgIcon2"), SlotThreeData.getImageFlat(_icon2Id))
	Utility.reloadImageTexture(ui("_imgIcon3"), SlotThreeData.getImageFlat(_icon3Id))


func updatePrizeFirst() -> void:
	if _icon1Id != _icon2Id or _icon2Id != _icon3Id:
		return
	if _isSpinned:
		return
	var data := SlotThreeData.getInstance()
	setPrizeString(data.getCurrentGoldBet() * data.getPrizeCoefficient(_icon1Id))


func setPrizeString(prize: float) -> void:
	(ui("_imgSpeech") as Control).visible = true
	var s := "<font outline=#000000,2 size=40 color=#FFFF00>{1}</font><img src=#common_gold.png scale=0.5>"
	ui("_txtPrize").setString(s.replace("{1}", MeowUtils.formatNumber(prize, 17, true)))


func setStringSpinMiss() -> void:
	(ui("_imgSpeech") as Control).visible = true
	var s := "<font outline=#000000,2 size=40 color=#FFFFFF>{1}</font>"
	ui("_txtPrize").setString(s.replace("{1}", Localization.text("txt_spin_lose")))


func setJackpotRewardString(reward: float) -> void:
	_rewardJackpot = reward
	var s := "<font outline=#A52A2A,2 size=44 color=#ffffff>{1}</font><img src=#common_gold.png scale=0.5>"
	ui("_txtJackpotPrize").setString(s.replace("{1}", MeowUtils.formatNumber(reward, 17, true)))


## _setRewardJackpot(reward): count up in 15 steps of 0.13 s, each step pops a "+gold"
func _setRewardJackpot(reward: float) -> void:
	var dtGold := reward - _desGoldJackpot
	if dtGold <= 0:
		_rewardJackpot = reward
		_desGoldJackpot = reward
		setJackpotRewardString(reward)
		return
	_stopGoldTimer()
	_desGoldJackpot = reward
	_unit = roundf((_desGoldJackpot - _rewardJackpot) / 15)
	_goldTimer = Timer.new()
	_goldTimer.wait_time = 0.13
	_goldTimer.timeout.connect(updateGold)
	add_child(_goldTimer)
	_goldTimer.start()


func _stopGoldTimer() -> void:
	if _goldTimer:
		_goldTimer.queue_free()
		_goldTimer = null


func updateGold() -> void:
	_rewardJackpot += _unit
	if _rewardJackpot >= _desGoldJackpot:
		_rewardJackpot = _desGoldJackpot
		setJackpotRewardString(_rewardJackpot)
		_highlightGold()
		_stopGoldTimer()
		return
	_animEarnGold(_unit)
	setJackpotRewardString(_rewardJackpot)


func _highlightGold() -> void:
	var txt: Control = ui("_txtJackpotPrize")
	txt.pivot_offset = txt.size * 0.5
	var t := txt.create_tween()
	t.tween_property(txt, "scale", Vector2.ONE * 1.15, 0.15)
	t.tween_property(txt, "scale", Vector2.ONE * 1.2, 0.15)
	t.tween_interval(0.5)
	t.tween_property(txt, "scale", Vector2.ONE, 0.3)


func _animEarnGold(amount: float) -> void:
	if amount <= 0:
		return
	var gold := InteractAni.createEffectReceivedGold(ui("_imgBoardJackpot"), amount, _getPosAnimGoldJackpot(), 0,
		Callable(), 0.75)
	if gold:
		gold.setColor(Color("#FCCE00"))
		gold.enableOutline(Color.BLACK, 1)
		gold.scale = Vector2.ONE * 0.5


## Cocos point in the (centred) jackpot sprite: right part of the text, random spread
func _getPosAnimGoldJackpot() -> Vector2:
	var txt: Control = ui("_txtJackpotPrize")
	var c := txt.position + txt.size * 0.5
	var rangeX := -randf() * 100
	var rangeY := randf() * 10 + 5
	return Vector2(c.x + txt.size.x * 0.4 + rangeX, -c.y + rangeY)


# ──────────────────────── Spin ────────────────────────

## _onTouchBtnSpin TOUCH_BEGAN
func _onTouchBtnSpinBegan() -> void:
	if _btnSpintState == ButtonState.RELEASED and _isRunning:
		_showToastNotEndTurn()
	elif _btnSpintState == ButtonState.RELEASED:
		Sound.playSoundEffect(SoundEffects.pop_1)
		_requestSpin()
	elif _btnSpintState == ButtonState.HOLD:
		_setButtonState(ButtonState.RELEASED)


## _onTouchBtnSpin TOUCH_ENDED / TOUCH_CANCELED
func _onTouchBtnSpinEnded() -> void:
	if _btnSpintState == ButtonState.HOLD:
		return
	_setButtonState(ButtonState.RELEASED)
	_countingTouch = false


func _requestSpin() -> void:
	var bet := SlotThreeData.getInstance().getCurrentGoldBet()
	if SlotThreeManager.getInstance().checkCanBetAndSpin():
		SlotThreeNetworkHandler.getInstance().sendSlotThreeSpinRequest(bet)
		_setIsRunning(true)
		if _autoSpin:
			_setButtonState(ButtonState.HOLD)
		else:
			_setButtonState(ButtonState.PRESSED)
			_timeTouchBegan = Time.get_ticks_msec()
			_countingTouch = true
	elif SlotThreeData.getInstance().changeMaxBetAvailable():
		_updateGoldBet()
		_requestSpin()
	else:
		_setButtonState(ButtonState.RELEASED)
		PopupManager.showPopupOutOfGold()


func onSpin(iconId: int, listIconId: Array, prize: float, isJackpot: bool, _jackpotPrize: float, level: int,
		expPercent: int, expGained: float, resultType: int) -> void:
	var callbackExp := func():
		onAnimUpLevel(SlotThreeData.getInstance().getLevel(), level, expPercent)
		SlotThreeData.getInstance().setLevel(level)
	var callback := func():
		if prize > 0:
			if SlotThreeManager.getInstance().checkIsNormalIconReward(listIconId[0]):
				_resultLayer.spawnExp(listIconId[0], expGained, callbackExp)
				_resultLayer.spawnGold(prize)
				Sound.playSoundEffect(SoundEffects.oracle_sphere_match)
			else:
				match resultType:
					RT.X3:
						_resultLayer.playX3(iconId, prize, isJackpot, expGained, callbackExp)
					RT.X2:
						_resultLayer.playX2(iconId, prize, isJackpot, expGained, callbackExp)
		else:
			_resultLayer.spawnExp(-1, expGained, callbackExp)
			_onAnimShowRewardDone()
			Sound.playSoundEffect(SoundEffects.oracle_sphere_fail)
		SlotThreeData.getInstance().updateAllIn()
		_updateGoldBet()
	spin(listIconId, prize, resultType, callback)
	Sound.playSoundEffect(SoundEffects.oracle_sphere_random)


func spin(listIconId: Array, prize: float, _resultType: int, callback: Callable) -> void:
	_prize = prize
	var onFinish := func():
		if not SlotThreeManager.getInstance().checkIsNormalIconReward(listIconId[0]):
			animHighLightPrize()
		elif prize <= 0:
			setStringSpinMiss()
		if callback.is_valid():
			callback.call()
	animSpin(listIconId, onFinish)
	_isSpinned = true
	(ui("_imgSpeech") as Control).visible = false
	if SlotThreeManager.getInstance().checkIsNormalIconReward(listIconId[0]) and prize > 0:
		var t := create_tween()
		t.tween_interval(3)
		t.tween_callback(func(): setPrizeString(prize))


func animSpin(iconIds: Array, onFinish: Callable) -> void:
	clearSpineCompleteListener()
	var t := create_tween()
	t.tween_interval(3)
	t.tween_callback(func():
		onFinish.call()
		addSpineCompleteActiveListener())
	_icon1Id = iconIds[0]
	_icon2Id = iconIds[1]
	_icon3Id = iconIds[2]
	slotSpin(ui("_imgIcon1"), iconIds[0], 1)
	slotSpin(ui("_imgIcon2"), iconIds[1], 1.5)
	slotSpin(ui("_imgIcon3"), iconIds[2], 2.25)
	if not _autoSpin:
		_setSpineAnim(_spineNPC, "active")
		_setSpineAnim(_spineOrbs, "orb_active")


## slotSpin(icon, id, time): random icon every 0.025 s for `time`, then the result pops (1.5 -> 1.1)
func slotSpin(icon: Control, id: int, time: float) -> void:
	var unit := 0.025
	var times := floori(time / unit)
	icon.pivot_offset = icon.size * 0.5
	var t := icon.create_tween()
	for i in times:
		t.tween_callback(func(): Utility.reloadImageTexture(icon, SlotThreeData.getImageFlat(randi_range(1, 12))))
		t.tween_interval(unit)
	t.tween_callback(func(): Utility.reloadImageTexture(icon, SlotThreeData.getImageFlat(id)))
	t.tween_property(icon, "scale", Vector2.ONE * 1.5, 0.2)
	t.tween_property(icon, "scale", Vector2.ONE * 1.1, 0.2)


## setAnimationsMix(..., 0.3): 0.3 s crossfade between idle and active
func _setSpineAnim(sp: SpineSprite, anim: String) -> void:
	if sp:
		var e := sp.get_animation_state().set_animation(anim, true, 0)
		if e:
			e.set_mix_duration(0.3)


## active -> idle once the active loop completes (setCompleteListener)
func addSpineCompleteActiveListener() -> void:
	if _autoSpin:
		return
	_spineListen = true


func clearSpineCompleteListener() -> void:
	if _autoSpin:
		return
	_spineListen = false


func _onSpineCompleted(sp: SpineSprite, _state, entry) -> void:
	if not _spineListen:
		return
	var anim := ""
	if entry and entry.get_animation():
		anim = entry.get_animation().get_name()
	if sp == _spineNPC and (anim == "" or anim == "active"):
		_setSpineAnim(_spineNPC, "idle")
	elif sp == _spineOrbs and (anim == "" or anim == "orb_active"):
		_setSpineAnim(_spineOrbs, "orb_idle")


func animIdle() -> void:
	_setSpineAnim(_spineNPC, "idle")
	_setSpineAnim(_spineOrbs, "orb_idle")


func _setIsRunning(v: bool) -> void:
	_isRunning = v


func _setButtonState(state: String) -> void:
	_autoSpin = state == ButtonState.HOLD
	_btnSpintState = state
	var key := "txt_push"
	var imgBtn: String
	var yPercent: float
	var hintVisible: bool
	if state == ButtonState.RELEASED:
		imgBtn = "oracle_sphere_spin_1.png"
		yPercent = 0.77
		hintVisible = true
	else:
		imgBtn = "oracle_sphere_spin_2.png"
		yPercent = 0.7634
		if state == ButtonState.HOLD:
			key = "txt_stop"
		hintVisible = false
	var btn: TextureButton = ui("_btnSpin")
	var tex := ResMgr.getTexture(imgBtn)
	if tex:  # loadButtonTextures(btn, img, img, img)
		btn.texture_normal = tex
		btn.texture_pressed = tex
		btn.texture_disabled = tex
		btn.texture_hover = tex
	(ui("_txtSpin") as Label).text = Localization.text(key)
	UIUtils.setCocosY(ui("_txtSpin"), btn.size.y * yPercent)
	(ui("_txtHintSpint") as Control).visible = hintVisible


## _countTimeTouchBegan: pressed longer than TIME_PRESS_TO_HOLD -> auto spin
func _process(_dt: float) -> void:
	if _countingTouch and Time.get_ticks_msec() - _timeTouchBegan > SlotThreeData.TIME_PRESS_TO_HOLD * 1000:
		_countingTouch = false
		_setButtonState(ButtonState.HOLD)


func _onAnimShowRewardDone() -> void:
	_setIsRunning(false)
	if SlotThreeManager.getInstance().checkBeingCallToFreemodeRoom(true):
		return
	_sendUpdateJackpot()
	if _autoSpin:
		_requestSpin()


func onUpdateJackpotPrize(reward: float) -> void:
	_lastTimeUpdate = Time.get_unix_time_from_system()
	_setRewardJackpot(reward)


## spentGold(n): "-n" red at the gold icon, gold label decreases
func spentGold(nGoldSpent: float) -> void:
	var gold := maxf(LobbyModule.getInstance().getMyUserInfo().get("gold", 0) - nGoldSpent, 0)
	var hud: Control = ui("_pnlHud")
	var w := GameUtils.getWorldPosition(ui("_imgGold"))
	var text := InteractAni.createEffectReceivedGold(hud, -nGoldSpent, GameUtils.toNodeSpace(hud, w + Vector2(50, -50)),
		0, Callable(), 0.5)
	if text:
		text.setColor(Color.RED)
		text.enableOutline(Color.BLACK, 1)
	if not _isRunning:
		_checkAndBackToFreemode()
	_currGold = gold
	setGold(gold)


func onFinishCollectGold(gold: float) -> void:
	if gold <= 0:
		return
	setGold(LobbyModule.getInstance().getMyUserInfo().get("gold", 0) + gold)
	effectUpdate(gold)
	SlotThreeData.getInstance().updateAllIn()
	_updateGoldBet()


func effectUpdate(_goldDelta: float) -> void:
	pass


func _sendUpdateJackpot() -> void:
	if not _isRunning and Time.get_unix_time_from_system() - _lastTimeUpdate >= _interval:
		SlotThreeNetworkHandler.getInstance().sendSlotThreeJackpotInfo()


## setGold(amount): HUD label (font 30, fit 175) + game.userData gold
func setGold(amount: float) -> void:
	_currGold = amount
	var txt: Label = ui("_txtGold")
	Utility._settings(txt).font_size = 30
	txt.text = MeowUtils.formatNumber(amount, 13, true)
	TextUtils.fitTextWidth(txt, 175)
	LobbyModule.getInstance().getMyUserInfo()["gold"] = amount


func getPosCoin() -> Vector2:
	return GameUtils.getWorldPosition(ui("_imgGold"))


func getPosCollectExp() -> Vector2:
	if _haveRanking:
		return GameUtils.getWorldPosition(ui("_imgIconRanking"))
	return Vector2(0, GameUtils.getWinSize(self).y)


func useX2ExpItem(result: int, userId: int, expireTime: float) -> void:
	if userId == UserData.currentUserId:
		_itemSkill.use(result, expireTime)


func deactivateX2ExpItem(_userId: int) -> void:
	pass


func setBtnRankingVisible(v: bool, delay: float = 0.0) -> void:
	if not _haveRanking:
		return
	var icon: Control = ui("_imgIconRanking")
	if delay > 0:
		var t := icon.create_tween()
		t.tween_interval(delay)
		t.tween_callback(func(): icon.visible = v)
	else:
		icon.visible = v


func onAnimUpLevel(_oldLevel = null, _level = null, _expPercent = null) -> void:
	pass


# ──────────────────────── PopupBehavior overrides ────────────────────────

func ovr_rootNode() -> Control:
	return self


func playShowAnimation(callback: Callable) -> void:
	modulate.a = 0.0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.2)
	t.tween_callback(callback)


func playHideAnimation(callback: Callable) -> void:
	modulate.a = 1.0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.5)
	t.tween_callback(callback)


## onEnter + onEnterTransitionDidFinish
func _ready() -> void:
	super()
	_adjust()
	_resultLayer.position = (ui("_pnlHud") as Control).size * 0.5
	SlotThreeManager.getInstance().setScene(self)
	PegasusBroadcast.broadcast()
	_updateGoldBet()
	updateIcons()
	setGold(LobbyModule.getInstance().getMyUserInfo().get("gold", 0))
	Sound.playMusic(SoundEffects.soundMusic_bgm_oracle_sphere, true)


## onExit
func _exit_tree() -> void:
	_checkAndBackToFreemode()
	if SlotThreeManager.getInstance().getScene() == self:
		SlotThreeManager.getInstance().setScene(null)
	Sound.stopMusic()
	if ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY:
		Sound.playLastMusic()


func _checkAndBackToFreemode() -> void:
	if not SlotThreeManager.getInstance().checkBeingCallToFreemodeRoom(true):
		SlotThreeNetworkHandler.getInstance().sendSlotThreeLeaveRequest()

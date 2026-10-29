## GuiLatCaUser — ported from src/game/mini-game/menu/LatCa/ui/GuiLatCaUser.js (layout Res.GLatCaUser)
## My panel in Lật Cá: avatar, name, gold, 3 bet buttons (the last remembers the last bet), auto bet, gold bet bar,
## level bar, x2 exp item, my ball (peek to open), "Thắng +N" + diadem. Node = Cocos widget (zero size).
## The avatar takes my HUD's getMinigameAvatarFrame. TODO(GĐ3): ShopModule on "+"
class_name GuiLatCaUser
extends BaseNode

const NORMAL_BET_FONT_SIZE_SMALL := 20
const ACTIVE_BET_FONT_SIZE_SMALL := 26
const NORMAL_BET_FONT_SIZE_BIG := 25
const ACTIVE_BET_FONT_SIZE_BIG := 31

var userId := -1
var activeIndex := 0
var curGold := 0.0
var goldBetting := 0.0
var lastGoldBet := 0.0
var curSellectID := 0
var userAvatar: Avatar = null
var itemSkill: MiniGameItemSkill = null
var _levelBar: LevelBarMG = null
var _ball: LatCaBall = null
var _ballIsActived := false
var _isAutoBet := false
var _isWinner := false
var normalFontSize := NORMAL_BET_FONT_SIZE_SMALL
var activeFontSize := ACTIVE_BET_FONT_SIZE_SMALL
var normalScale := 1.0
var _particleStarShow: Node = null
var _ballTween: Tween = null


func _init() -> void:
	super()
	syncAllChild(Res.GLatCaUser)
	Utility._settings(ui("labelNumGold")).font_size = 32
	for i in 3:
		Utility.setTextBtnOrange(_label(i))
	_initAvatar()
	setMode(DataLatCa.MODE.GOLD)
	activeBetButton(0)
	updateListBetAmounts([1, 3, 5])
	refresh()
	for n in ["labelNumGold", "labelGoldBetting", "labelBet00", "labelBet01", "labelBet02"]:
		Utility._settings(ui(n)).font = Utility.getNumberFont()
	(ui("imgAutoBet") as Control).visible = _isAutoBet
	(ui("labelAutoBet") as Label).text = Localization.text("txt_auto_bet")
	_levelBar = LevelBarMG.new()
	(ui("nodeLevelBar") as Control).add_child(_levelBar)
	itemSkill = MiniGameItemSkill.create(ItemConstants.ITEM_ID.X2EXP, ItemsManager.getInstance().getItemAmount(ItemConstants.ITEM_ID.X2EXP))
	itemSkill.setDelegate(LatCaModule.getInstance())
	(ui("nodeItemExp") as Control).add_child(itemSkill)
	_ball = LatCaBall.create()
	(ui("nodeBall") as Control).add_child(_ball)
	_ball.visible = false


func _btn(i: int) -> Control:
	return ui("btnBet0%d" % i)


func _label(i: int) -> Label:
	return ui("labelBet0%d" % i)


func _image(i: int) -> Control:
	return ui("imageBet0%d" % i)


func refresh() -> void:
	if userAvatar:
		userAvatar.updateAvatar(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")))


func onTouchEndEvent(sender: Control) -> void:
	LatCaModule.getInstance().getData().resetIdelTime()
	for i in 3:
		if sender == _btn(i):
			LatCaModule.getInstance().activeBetButton(i, 0)
			curSellectID = i
			return
	if sender == ui("btnAdd"):
		LatCaModule.getInstance().showShop()
	elif sender == ui("btnAutoBet"):
		_onBtnAutoBetClick()


func _onBtnAutoBetClick() -> void:
	var m := LatCaModule.getInstance()
	var data := m.getData()
	if not data or not data.user:
		return
	_isAutoBet = not _isAutoBet
	(ui("imgAutoBet") as Control).visible = _isAutoBet
	if _isAutoBet:
		if m.getStatus() == LatCaModule.STATUS_RESULT or data.user.isBet():
			return
		if not data.flagCanBet:
			return
		m.onLatCaUserBet()


func isAutoBet() -> bool:
	return _isAutoBet


func _initAvatar() -> void:
	var img: Control = ui("imageUserAvatar")
	var hud := ItemSet.getMine().getHUD()
	userAvatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, Avatar.getMinigameAvatarFrame(hud.getId()) if hud else "")
	img.add_child(userAvatar)
	var half := img.size * img.scale * 0.5
	userAvatar.position = half
	userAvatar.adaptWithSize(half.x * 2, half.y * 2)


func getPositionUserDiamondIcon() -> Vector2:
	return GameUtils.getWorldPosition(ui("imageGold"))


func updateUserName(n: String) -> void:
	var l: Label = ui("labelUserName")
	l.text = n
	MeowUtils.formatName(l, 170)


func updateUserGold(n: float) -> void:
	curGold = n
	(ui("labelNumGold") as Label).text = MeowUtils.formatNumber(n, 5, true)


func updateExp() -> void:
	_levelBar.updateLevelExp(true)


func updateUserData(info: Dictionary) -> void:
	userId = int(info.get("userId", -1))
	var n: String = info.get("userName", "")
	updateUserName(n if n != "" else str(userId))
	var mode := DataLatCa.getInstance().getMode()
	updateUserGold(info.get("ticket", 0) if mode == DataLatCa.MODE.GEM else info.get("gold", 0))


func _loadBtn(btn: Control, frame: String) -> void:
	UIUtils.loadButtonTextures(btn, frame, frame, frame)
	var tex := ResMgr.getTexture(frame)
	if tex:
		UIUtils.setCocosWidth(btn, tex.get_size().x)
		UIUtils.setCocosHeight(btn, tex.get_size().y)


func resetBetButtons() -> void:
	for i in 3:
		_loadBtn(_btn(i), "btn_bet_small.png")  # labels are percent-anchored on the buttons
		Utility._settings(_label(i)).font_size = normalFontSize


func activeBetButton(index: int) -> void:
	if index < 0 or index > 2:
		return
	activeIndex = index
	resetBetButtons()
	_loadBtn(_btn(index), "btn_bet_big.png")
	var img := _image(index)
	img.pivot_offset = img.size * 0.5
	img.scale = Vector2.ONE * (normalScale + 0.05)
	Utility._settings(_label(index)).font_size = activeFontSize
	img.modulate.a = 1.0


func updateListBetAmounts(l: Array) -> void:
	if l.size() < 3:
		return
	for i in 3:
		_label(i).text = MeowUtils.formatNumber(l[i], 4, true)
	var isSmall := MeowUtils._numStr(l[2]).length() > 2
	normalFontSize = NORMAL_BET_FONT_SIZE_SMALL if isSmall else NORMAL_BET_FONT_SIZE_BIG
	activeFontSize = ACTIVE_BET_FONT_SIZE_SMALL if isSmall else ACTIVE_BET_FONT_SIZE_BIG
	activeBetButton(activeIndex)


func getAvatarPosition() -> Vector2:
	return GameUtils.getWorldPosition(ui("imageUserAvatar"))


func getChatPosition() -> Vector2:
	var p := getAvatarPosition()
	return Vector2(p.x, p.y + (ui("imageUserAvatar") as Control).size.y * 0.4)


func getTutorialBetButtonPosition() -> Vector2:
	return GameUtils.getWorldPosition(_btn(0))


func getGoldPosition() -> Vector2:
	return GameUtils.getWorldPosition(ui("imageGold"))


func setMode(mode: int) -> void:
	DataLatCa.reloadTextureByMode(ui("imageGold"), mode)
	for i in 3:
		DataLatCa.reloadTextureByMode(_image(i), mode)
	normalScale = _image(0).scale.x


## newGame: hide my ball; button 2 remembers what I bet last round
func newGame() -> void:
	hideCard()
	if goldBetting > 0:
		var s := MeowUtils.formatNumber(goldBetting, 5, true)
		lastGoldBet = _toNumber(s)
		_label(2).text = s
		if curSellectID == 2:
			LatCaModule.getInstance().activeBetButton(2, lastGoldBet)
	goldBetting = 0


## meow.utils.toNumber("1.2K") -> 1200; like JS Number(), a "5,000" (comma) gives NaN (no remembered bet then)
static func _toNumber(s: String) -> float:
	var units := {"K": 1e3, "k": 1e3, "M": 1e6, "m": 1e6, "B": 1e9, "b": 1e9}
	for u in units:
		if s.contains(u):
			var v := s.replace(u, "")
			return float(v) * units[u] if v.is_valid_float() else NAN
	var t := s.replace(".", "")
	return float(t) if t.is_valid_float() else NAN


func hideCard() -> void:
	_ball.visible = false
	_ball.reset()
	_ballIsActived = false
	(ui("imageBarGoldBetting") as Control).visible = false


func betGold(amount: float) -> void:
	(ui("imageBarGoldBetting") as Control).visible = true
	goldBetting += amount
	(ui("labelGoldBetting") as Label).text = MeowUtils.formatNumber(goldBetting, 5, true)


## waitingOpenCard(delay, value): my ball can be peeked; -1 = I did not bet
func waitingOpenCard(_delayTime: float, value: int) -> void:
	if value < 0:
		_ball.visible = false
		return
	_ball.setNumber(value)
	_ball.startShowNumber(func(): LatCaModule.getInstance().eventCallback(LatCaModule.EVENT_ID.OPEN_CARD_FINISH))


func addEffectOpened() -> void:
	if is_instance_valid(_particleStarShow):
		_particleStarShow.queue_free()
	var p := CCParticleSystem.create(Res.star_show_plist)
	if p == null:
		return
	p.setAutoRemoveOnFinish(true)
	p.z_index = 3
	add_child(p)
	p.position = _ball.get_global_transform().origin - get_global_transform().origin  # this._ball.getPosition() in me
	_particleStarShow = p
	var t := p.create_tween()
	t.tween_interval(1.0)
	t.tween_callback(p.queue_free)


func playEffectWin() -> void:
	_ball.playAnimWin(func(): LatCaModule.getInstance().eventCallback(LatCaModule.EVENT_ID.EFFECT_WIN_FINISH))


## "Thắng +N" over pnlRoot, then my gold is shown, diadem if I won others' gold
func showWin(dtime: float, numGold: float, callbackOnDone: Callable) -> void:
	if numGold <= 0:
		if callbackOnDone.is_valid():
			callbackOnDone.call()
		return
	Sound.playSoundEffect(SoundEffects.latca_win)
	var root: Control = ui("pnlRoot")
	var text := Utility.createText(Localization.text("txt_win") + " +" + MeowUtils.formatNumber(numGold, 13, true), 40)
	Utility.setTextColor(text, Color8(252, 245, 55))
	root.add_child(text)
	Utility.setCenter(text, Vector2(root.size.x * 0.5, root.size.y + 30), root.size.y)
	text.modulate.a = 0
	var y := text.position.y
	var t := text.create_tween()
	t.tween_interval(dtime)
	t.tween_callback(func():
		hideCard()
		updateUserGold(curGold)
		if numGold != goldBetting:
			showDiadem())
	t.tween_property(text, "position:y", y - 20, 0.2)
	t.parallel().tween_property(text, "modulate:a", 1.0, 0.15)
	t.tween_interval(1)
	t.tween_callback(func():
		var f := text.create_tween()
		f.tween_interval(0.1)
		f.tween_property(text, "modulate:a", 0.0, 0.3))
	t.tween_property(text, "position:y", y - 17, 0.1)
	t.tween_property(text, "position:y", y - 12, 0.1)
	t.tween_property(text, "position:y", y - 5, 0.2)
	t.tween_callback(updateExp)
	t.tween_interval(0.1)
	t.tween_callback(func():
		if callbackOnDone.is_valid():
			callbackOnDone.call())
	t.tween_callback(text.queue_free)


func showDiadem() -> void:
	BCDiadem.show(ui("imageUserAvatar"))


func hideDiadem() -> void:
	BCDiadem.hide(ui("imageUserAvatar"))


## my ball spot (0, 175) in Cocos world space
func getWorldPosCard() -> Vector2:
	return GameUtils.toWorld(self, Vector2(0, 175))


func useX2ExpItem(result: int, expireTime: float) -> void:
	if result == 1:
		_levelBar.enableEffectUseItemX2Exp(true)
	itemSkill.use(result, expireTime)


func getLevelBar() -> LevelBarMG:
	return _levelBar


func setColorId(colorId: int) -> LatCaBall:
	_ball.reset()
	_ball.visible = true
	_ball.setColorIndex(colorId)
	return _ball


## my ball flies from the dealer to nodeBall, dim with the overlay until I bet
func animDealCard(delay: float, worldPos: Vector2, callback: Callable = Callable()) -> void:
	if _ballTween:
		_ballTween.kill()
	_ball.visible = true
	_ball.position = GameUtils.toLocal(_ball.get_parent(), worldPos)
	_ball.modulate.a = LatCaScene.OPACITY_BLOCK_CARD / 255.0
	_ball.setImgOverlayVisible(true)
	_ballIsActived = false
	_ballTween = _ball.create_tween()
	_ballTween.tween_interval(delay)
	_ballTween.tween_property(_ball, "position", Vector2.ZERO, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if callback.is_valid():
		_ballTween.tween_callback(callback)


func setIsWinner(v: bool) -> void:
	_isWinner = v
	_ball.setIsWinner(v)


func hasBall() -> bool:
	return is_instance_valid(_ball) and _ball.visible


func checkToActiveCard() -> void:
	if goldBetting > 0:
		activeCard()


func activeCard() -> void:
	if _ballIsActived:
		return
	_ballIsActived = true
	_ball.modulate.a = 1.0
	_ball.setImgOverlayVisible(false)
	_ball.visible = true
	_ball.playCCSAnimJump()

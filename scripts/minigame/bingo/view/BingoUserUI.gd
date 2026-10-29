## BingoUserUI — ported from src/game/mini-game/menu/bingo/view/BingoUserUI.js (layout Res.BINGO_USER_CSS)
## My panel in Bingo: avatar, name, gold ("+" opens the gold shop), 3 bet buttons, auto bet, gold bet bar, level bar,
## x2 exp item, my ticket on 5 dish slots, "wait" when one number is missing, "Thắng +N", crown, win / lose badge.
## Node = Cocos node (zero size). No HUD frame: _initAvatar reads getMinigameAvatarFrame but builds a plain circle
## Avatar (JS).
class_name BingoUserUI
extends BaseNode

const Z_ORDER := {ABOVE = 2, UNDER = 1, ICON = 2, TEXT = 3, BLACK_LAYER = 1}
const FONTSIZE_BTN_BET := {ACTIVE = {SMALL = 26, BIG = 31}, NORMAL = {SMALL = 20, BIG = 25}}

var userId := -1
var _resColor = null
var _avatar: Avatar = null
var _activeIndexBtnBet := 0
var _isShowedNumber := false
var _currSellectBtn := 0
var _currGold := 0.0
var _winGoldShown := 0.0  # gold after the win that showWin was called with (BingoManager._showPendingWinGold)
var _goldBetting := 0.0
var _lastGoldBet := 0.0
var _isBet := false
var _isAutoBet := false
var listNumberBingo: Dictionary = {}
var listBingoBox: Array = []
var listImageBingoBox: Array = []
var listImgDish: Array = []
var listIndex: Array = []
var listNumber: Array = []
var normalFontSize: int = FONTSIZE_BTN_BET.NORMAL.SMALL
var activeFontSize: int = FONTSIZE_BTN_BET.ACTIVE.SMALL
var effectWin: BingoEffectUI = null
var effectLose: BingoEffectUI = null
var _itemSkill: MiniGameItemSkill = null
var _levelBar: LevelBarMG = null
var _btnAutoBet: BaseButton = null
var _dishBase: Array = []  # dish anchor points (Godot, parent-local), read in _ready: playEffectStarJump hops from them


func _init() -> void:
	super()
	syncAllChild(Res.BINGO_USER_CSS)
	offTouchSound()
	_btnAutoBet = ui("_btnAutoBet")
	_initAvatar()
	_initLevelBar()
	_initState()
	_initGUI()
	_localize()
	_newGame()


func _ready() -> void:
	# percent positions need the real sizes
	UIUtils.setPositionByPercent(_levelBar, 0.15, 0.1)
	_dishBase.clear()
	for d in listImgDish:
		_dishBase.append((d as Control).position + (d as Control).pivot_offset)
	_fitWaitBox()


func _initState() -> void:
	for i in range(1, 6):
		listBingoBox.append(ui("_imgBingoBox0%d" % i))
		listImageBingoBox.append(ui("_imgBingoBoxStar0%d" % i))
		listImgDish.append(ui("_imgDish0%d" % i))
		listNumber.append(ui("_txtNumber0%d" % i))
	(ui("_imgAutoBet") as Control).visible = _isAutoBet
	var gold := Utility._settings(ui("_labelGold"))
	gold.font_size = 25 if GC.DEFAULT_LANGUAGE == LangsConfig.RU else 32
	for n in ["_labelGold", "_labelGoldBetting", "_labelBet01", "_labelBet02", "_labelBet03"]:
		Utility._settings(ui(n)).font = Utility.getNumberFont()
	_onActiveButtonBet(0)
	updateListBetAmounts([1, 3, 5])


func _initAvatar() -> void:
	var img: Control = ui("_imgUserAvatar")
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
	img.add_child(_avatar)
	var half := img.size * img.scale * 0.5
	_avatar.position = half
	_avatar.adaptWithSize(half.x * 2, half.y * 2)
	_avatar.updateAvatar(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")))
	_avatar.z_index = Z_ORDER.ICON


## level bar in _imgBox at 15 % / 10 %, its "Lv." 20 px higher
func _initLevelBar() -> void:
	_levelBar = LevelBarMG.new()
	var txt: Control = _levelBar.ui("_txtLevel")
	if txt:
		txt.position.y -= 20
	(ui("_imgBox") as Control).add_child(_levelBar)


func _localize() -> void:
	(ui("_labelAutoBet") as Label).text = Localization.text("txt_auto_bet_bingo")
	(ui("_labelWait") as Label).text = Localization.text("txt_wait").to_upper()


## rest of JS _localize, in the tree (the text size and the anchors are not resolved before): fixTextHeight, the box
## takes the text width + 20, the label (ignoreContentAdaptWithSize) its text size around its anchor point (x = box / 2)
func _fitWaitBox() -> void:
	var wait: Label = ui("_labelWait")
	var box: Control = ui("_imgWaitBox")
	var ms := wait.get_combined_minimum_size()
	if ms.y > box.size.y - 5 and ms.y > 0:  # meow.cc.fixTextHeight
		var s := Utility._settings(wait)
		s.font_size = maxi(8, floori(s.font_size * (box.size.y - 5) / ms.y))
		ms = wait.get_combined_minimum_size()
	UIUtils.setCocosWidth(box, ms.x + 20)
	wait.offset_left = -ms.x * 0.5
	wait.offset_right = ms.x * 0.5
	wait.offset_top = -ms.y * 0.5
	wait.offset_bottom = ms.y * 0.5
	wait.pivot_offset = ms * 0.5


func _initGUI() -> void:
	var box: Control = ui("_imgBox")
	var p := Vector2(box.size.x * 0.85, box.size.y - box.size.y * 1.85)
	effectWin = BingoEffectUI.createWin()
	effectWin.z_index = Z_ORDER.ABOVE
	box.add_child(effectWin)
	effectWin.position = p
	effectWin.visible = false
	effectWin.setEffectScale(BingoEffectUI.SCALE_VALUE.WIN.USER)
	effectLose = BingoEffectUI.createLose()
	effectLose.z_index = Z_ORDER.UNDER
	box.add_child(effectLose)
	effectLose.position = p
	effectLose.visible = false
	effectLose.setEffectScale(BingoEffectUI.SCALE_VALUE.LOSE.USER)
	var frame: Control = ui("_imgFrame")
	_itemSkill = MiniGameItemSkill.create(ItemConstants.ITEM_ID.X2EXP, ItemsManager.getInstance().getItemAmount(ItemConstants.ITEM_ID.X2EXP))
	_itemSkill.setDelegate(BingoManager.getInstance())
	frame.add_child(_itemSkill)
	_itemSkill.position = Vector2(100, frame.size.y - 250)


func _reset() -> void:
	_goldBetting = 0
	_winGoldShown = 0
	_isShowedNumber = false
	listNumberBingo = BingoUtils.createEmptyBingoBox()
	(ui("_imgAutoBet") as Control).visible = _isAutoBet
	(ui("_imgBarGoldBetting") as Control).visible = false
	for i in 5:
		(listImgDish[i] as Control).z_index = Z_ORDER.UNDER
		(listImageBingoBox[i] as Control).z_index = Z_ORDER.ABOVE
		(listImageBingoBox[i] as Control).modulate.a = 1.0
		(listNumber[i] as Control).visible = false
		(listNumber[i] as Control).z_index = Z_ORDER.ABOVE
	_resColor = BingoUtils.getColor()


func _btn(i: int) -> Control:
	return ui("_btnBet0%d" % (i + 1))


func resetBtnBet() -> void:
	for i in 3:
		_btn(i).modulate.a = 200.0 / 255


func _setReadyStatus() -> void:
	(ui("_imgBox") as Control).visible = true
	(ui("_imgWaitBox") as Control).visible = false


func _setWaitingBingoStatus() -> void:
	(ui("_imgBox") as Control).visible = true
	(ui("_imgWaitBox") as Control).visible = true
	Sound.playSoundEffect(SoundEffects.bingo_wait)


# ──────────────────────── Buttons ────────────────────────

func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnAdd"):
		_onBtnAddClick()
	elif sender == _btnAutoBet:
		_onBtnAutoBetClick()
	else:
		for i in 3:
			if sender == _btn(i):
				_onActiveButtonBet(i)


## cmdSendShopInfo(SHOP_GOLD) + PoolFunction.SHOP_SHOW_SHOP
func _onBtnAddClick() -> void:
	ShopModule.getInstance().openShop(ShopConstant.SHOP_TYPE.SHOP_GOLD)


func _onBtnAutoBetClick() -> void:
	_isAutoBet = not _isAutoBet
	(ui("_imgAutoBet") as Control).visible = _isAutoBet
	if _isAutoBet:
		if not BingoScene.instance:
			return
		var manager := BingoManager.getInstance()
		if manager.getStatus() == BingoNetworkHandler.STATUS.RESULT or BingoData.getInstance().user.haveBet():
			return
		if not manager.getCanBet():
			return
		manager._onUserBet()


func _onActiveButtonBet(index: int) -> void:
	if index < 0 or index > 2:
		return
	_activeIndexBtnBet = index
	resetBtnBet()
	_btn(index).modulate.a = 1.0
	BingoData.getInstance().activeBetButton(index)


func setAutoBetEnabled(enabled: bool) -> void:
	_btnAutoBet.disabled = not enabled


# ──────────────────────── Effects ────────────────────────

func playEffectHasTicket() -> void:
	(ui("_imgBingoBox") as Control).modulate.a = 1.0


func playEffectHasNotTicket() -> void:
	listNumberBingo = BingoUtils.createEmptyBingoBox()
	for i in 5:
		(listImgDish[i] as Control).visible = false
		(listBingoBox[i] as Control).visible = false
		(listImageBingoBox[i] as Control).visible = false
		(listNumber[i] as Control).visible = false


func _newGame() -> void:
	_reset()
	_setReadyStatus()
	updateListBetAmounts(BingoData.getInstance().getListBetAmounts())
	var box: Control = ui("_imgBox")
	for n in ["glow_1", "glow_2", "particle_1", "particle_2"]:
		var c := box.get_node_or_null(n)
		if c:
			c.queue_free()
	playEffectHasNotTicket()
	effectWin._reset()
	effectLose._reset()


func onResultEffect() -> void:
	setAutoBetEnabled(true)


func onFinishResultEffect() -> void:
	setAutoBetEnabled(false)


func playEffectWin() -> void:
	var delayTime := 0.1
	for i in listImgDish.size():
		if (listImgDish[i] as Control).visible:
			playEffectStarJump(i, delayTime)
			delayTime += 0.25


## the dish squashes and hops 40 px (+ "jump" sound)
func playEffectStarJump(index: int, delayTime: float) -> void:
	var dish: Control = listImgDish[index]
	if not is_instance_valid(dish):
		return
	dish.scale = Vector2.ONE
	var base: Vector2 = _dishBase[index] - dish.pivot_offset
	dish.position = base
	if dish.has_meta(&"tw"):
		for t in dish.get_meta(&"tw"):
			(t as Tween).kill()
	get_tree().create_timer(delayTime).timeout.connect(func(): Sound.playSoundEffect(SoundEffects.bc_bet_btn_jump))
	var s := dish.create_tween()
	s.tween_interval(delayTime)
	for st in [[1.5, 1, 6], [1, 1.25, 4], [1.25, 0.95, 4], [1, 1, 3]]:
		s.tween_property(dish, "scale", Vector2(st[0], st[1]), st[2] / 30.0)
	var m := dish.create_tween()
	m.tween_interval(delayTime + 6 / 30.0)
	m.tween_property(dish, "position", base + Vector2(0, -40), 4 / 30.0)
	m.tween_property(dish, "position", base, 4 / 30.0)
	dish.set_meta(&"tw", [s, m])


func showEffectWin() -> void:
	effectWin.showEffect()
	Sound.playSoundEffect(SoundEffects.latca_win)
	Sound.playSoundEffect(SoundEffects.bingo_win_sound)


func showEffectLost() -> void:
	effectLose.showEffect()


## "Thắng +N" rises from the top of the box, my gold updates, then the exp bar
func showWin(dtime: float, numGold: float, nGold: float) -> void:
	if numGold <= 0:
		return
	_winGoldShown = nGold
	var box: Control = ui("_imgBox")
	var text := Utility.createText(Localization.text("txt_win") + " +" + MeowUtils.formatNumber(numGold, 13, true), 40)
	Utility.setTextColor(text, Color8(252, 245, 55))
	Utility.setOutline(text, Color.BLACK, 2)
	var ls := Utility._settings(text)
	ls.shadow_color = Color.BLACK
	ls.shadow_offset = Vector2(2, 1)
	text.z_index = Z_ORDER.TEXT
	box.add_child(text)
	Utility.setCenter(text, Vector2(box.size.x * 0.5, box.size.y), box.size.y)
	var y := text.position.y
	var t := text.create_tween()
	t.tween_interval(dtime)
	t.tween_callback(func():
		_currGold = nGold
		BingoManager.getInstance()._updateGold(nGold)
		if numGold != _goldBetting:
			showCrown())
	t.tween_property(text, "position:y", y - box.size.y, 0.2)
	t.tween_interval(1)
	t.tween_callback(func():
		var f := text.create_tween()
		f.tween_interval(0.1)
		f.tween_property(text, "modulate:a", 0.0, 0.3))
	t.tween_property(text, "position:y", 3.0, 0.1).as_relative()
	t.tween_property(text, "position:y", 5.0, 0.1).as_relative()
	t.tween_property(text, "position:y", 7.0, 0.2).as_relative()
	t.tween_callback(updateExp)
	t.tween_interval(0.1)
	t.tween_callback(text.queue_free)


## crown "win.png" in _imgBox at the avatar's world position used as a box position (as in the JS)
func showCrown() -> void:
	var box: Control = ui("_imgBox")
	var img: Control = ui("_imgUserAvatar")
	var avatarPos := Vector2(UIUtils.getCocosX(img), UIUtils.getCocosY(img))  # in the zero-size root
	var pos := GameUtils.toWorld(box, avatarPos)
	var win := Sprite2D.new()
	win.name = "crown"
	win.texture = ResMgr.getTexture("win.png")
	win.z_index = 100  # 9999 in the JS (Godot caps z at 4096)
	box.add_child(win)
	win.position = UIUtils.cocosToLocal(box, Vector2(pos.x, pos.y + img.size.y / 2 + 10))
	win.modulate.a = 0
	win.scale = Vector2.ONE * 0.8
	var s := win.create_tween()
	for st in [[0.15, 1 / 6.0], [0.8, 1 / 15.0], [0.8, 1 / 15.0], [0.3, 1 / 15.0]]:
		s.tween_property(win, "scale", Vector2.ONE * st[0], st[1])
	win.create_tween().tween_property(win, "modulate:a", 1.0, 0.1)
	var particle := CCParticleSystem.create(Res.blink_plist)
	particle.setAutoRemoveOnFinish(true)
	box.add_child(particle)
	particle.position = win.position
	var pt := particle.create_tween()
	pt.tween_interval(3.5)
	pt.tween_property(particle, "modulate:a", 0.0, 0.5)
	pt.tween_callback(particle.queue_free)


## (the JS looks for the crown under _imgFrame, where it never is)
func hideCrown() -> void:
	var win := (ui("_imgFrame") as Control).get_node_or_null("crown")
	if not win:
		return
	var t := win.create_tween()
	t.tween_property(win, "modulate:a", 0.0, 0.5)
	t.tween_callback(win.queue_free)


# ──────────────────────── Ticket ────────────────────────

func _initListIndex(amount: int) -> void:
	listIndex = BingoUtils.getIndexBox(amount)


func fastShowAllNumber(numbers: Array) -> void:
	if _isShowedNumber:
		# same ticket (the order may differ: setValue shuffles): keep the dishes and their lit state
		var shown := []
		for s in listImgDish.size():
			if (listImgDish[s] as Control).visible:
				shown.append(int((listNumber[s] as Label).text))
		if BingoUtils.isSameTicketNumbers(shown, numbers):
			return
		# really another ticket: rebuild on the shown dishes (listIndex was just re-randomized), none lit
		var j := 0
		listNumberBingo = BingoUtils.createEmptyBingoBox()
		for k in listImgDish.size():
			if not (listImgDish[k] as Control).visible or j >= numbers.size():
				continue
			var number: int = numbers[j]
			j += 1
			listNumberBingo[number] = k
			(listNumber[k] as Label).text = str(number)
			(listImgDish[k] as Control).modulate.a = 127.0 / 255
			Utility.reloadImageTexture(listImgDish[k], BingoUtils.getImgDish(number))
		return
	_isShowedNumber = true
	for i in numbers.size():
		showNumberBingo(numbers[i], i)


func showNumberBingo(number: int, stt: int) -> void:
	if stt >= listIndex.size():
		return
	var index: int = listIndex[stt]
	var dish: Control = listImgDish[index]
	dish.modulate.a = 127.0 / 255
	dish.visible = true
	(listBingoBox[index] as Control).visible = true
	(listNumber[index] as Control).visible = true
	(listNumber[index] as Label).text = str(number)
	Utility.reloadImageTexture(dish, BingoUtils.getImgDish(number))
	listNumberBingo[number] = index
	get_tree().create_timer(0.5).timeout.connect(func():
		if not is_instance_valid(self):
			return
		var star: Control = listImageBingoBox[index]
		var p := CCParticleSystem.create(Res.blink_plist)
		p.setAutoRemoveOnFinish(true)
		p.z_index = 3
		(listBingoBox[index] as Control).add_child(p)
		p.position = star.position + star.pivot_offset
		get_tree().create_timer(1.0).timeout.connect(func():
			if is_instance_valid(p):
				p.queue_free()))


## the called dish flies to my slot, then lights (ting; "wait" with 2 of 3, "kinh" with 3)
func showActionDetectNumber(number: int) -> bool:
	var index: int = listNumberBingo.get(number, -1)
	if index >= 0 and index < 5:
		var layer := BingoScene.instance
		if layer:
			layer.doEffectNumberMoveToUser(self, number, 1)
		get_tree().create_timer(0.5).timeout.connect(func():
			if is_instance_valid(self):
				doEffectShowStar(index))
		return true
	return false


func doEffectShowStar(index: int) -> void:
	(listImgDish[index] as Control).create_tween().tween_property(listImgDish[index], "modulate:a", 1.0, 0.2)
	Sound.playSoundEffect(SoundEffects.bingo_ting)
	var user := BingoData.getInstance().user
	if user.isWaitingBingo():
		doEffectWaitingBingo()
	elif user.isBingo():
		Sound.playSoundEffect(BingoUtils.getSoundKinh())


func doEffectWaitingBingo() -> void:
	_setWaitingBingoStatus()


func betGold(amount: float) -> void:
	if _goldBetting == 0:
		playEffectHasTicket()
	_goldBetting += amount
	(ui("_imgBarGoldBetting") as Control).visible = true
	(ui("_labelGoldBetting") as Label).text = MeowUtils.formatNumber(_goldBetting, 5, true)


# ──────────────────────── Getters (Cocos world points) ────────────────────────

func getPositionUserGoldIcon() -> Vector2:
	return GameUtils.getWorldPosition(ui("_imgGold"))


func getPositionUserBingoBox() -> Vector2:
	return GameUtils.getWorldPosition(ui("_imgBingoBox"))


func getPositionUserBingoBoxIndex(number: int) -> Vector2:
	var index: int = listNumberBingo.get(number, -1)
	if index < 0 or index >= listBingoBox.size():
		return Vector2.ZERO
	return GameUtils.getWorldPosition(listBingoBox[index])


## _imgFrame.convertToWorldSpace(_imgUserAvatar.getPosition()) (the avatar is not under _imgFrame)
func getAvatarPosition() -> Vector2:
	var img: Control = ui("_imgUserAvatar")
	return GameUtils.toWorld(ui("_imgFrame"), Vector2(UIUtils.getCocosX(img), UIUtils.getCocosY(img)))


## (this.x, avatar y + 2.1 x avatar height) in the layer
func getChatPosition() -> Vector2:
	var p := getAvatarPosition()
	var parent := get_parent() as Control
	var x := position.x if parent else 0.0
	return Vector2(x, p.y + _avatar.getHeight() * 2.1 * _avatar.scale.y)


func getTutorialBetButtonPosition() -> Vector2:
	return GameUtils.getWorldPosition(_btn(1))


## _imgFrame.convertToWorldSpace(_imgGold.getPosition()) (_imgGold is under _imgFrameResource)
func getGoldPosition() -> Vector2:
	var g: Control = ui("_imgGold")
	return GameUtils.toWorld(ui("_imgFrame"), Vector2(UIUtils.getCocosX(g), UIUtils.getCocosY(g)))


# ──────────────────────── Update ────────────────────────

func updateUserName(n: String) -> void:
	var l: Label = ui("_labelUsername")
	l.text = n
	MeowUtils.formatName(l, 130)


func updateUserGold(nGold: float) -> void:
	_currGold = nGold
	(ui("_labelGold") as Label).text = MeowUtils.formatNumber(nGold, 5, true)


func updateExp() -> void:
	_levelBar.updateLevelExp(true)


func updateListBetAmounts(l: Array) -> void:
	if l.size() < 3:
		return
	for i in 3:
		(ui("_labelBet0%d" % (i + 1)) as Label).text = MeowUtils.formatNumber(l[i], 4, true)
	var isSmall := String.num(l[2]).length() > 2
	normalFontSize = FONTSIZE_BTN_BET.NORMAL.SMALL if isSmall else FONTSIZE_BTN_BET.NORMAL.BIG
	activeFontSize = FONTSIZE_BTN_BET.ACTIVE.SMALL if isSmall else FONTSIZE_BTN_BET.ACTIVE.BIG
	_onActiveButtonBet(_activeIndexBtnBet)


func updateUserData(info: Dictionary) -> void:
	userId = int(info.get("userId", -1))
	var n: String = str(info.get("userName", ""))
	updateUserName(n if n != "" else str(userId))
	updateUserGold(float(info.get("gold", 0)))


func useX2ExpItem(result: int, expireTime: float) -> void:
	if result == 1:
		_levelBar.enableEffectUseItemX2Exp(true)
	_itemSkill.use(result, expireTime)

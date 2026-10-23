## GuiBCUser — ported from src/game/mini-game/menu/baucua/ui/GuiBCUser.js (layout Res.GBCUser)
## My panel in Bầu Cua: avatar, name, gems / gold, 3 bet buttons (the active one is big), reset, +, level bar,
## x2 exp item, win text + diadem. Node = Cocos widget (zero size).
## The avatar takes my HUD's getMinigameAvatarFrame (game.userData.itemSet.getHUD()). TODO(GĐ3): ShopModule on "+"
class_name GuiBCUser
extends BaseNode

const BC_MODE := BCUtils.BC_MODE
const NORMAL_BET_FONT_SIZE_SMALL := 20
const ACTIVE_BET_FONT_SIZE_SMALL := 26
const NORMAL_BET_FONT_SIZE_BIG := 25
const ACTIVE_BET_FONT_SIZE_BIG := 31

var userId := -1
var activeIndex := 0
var currDiamonds := 0.0
var nextDiamonds := 0.0
var userAvatar: Avatar = null
var itemSkill: MiniGameItemSkill = null
var _levelBar: LevelBarMG = null
var defaultFontSize := 0
var normalFontSize := NORMAL_BET_FONT_SIZE_SMALL
var activeFontSize := ACTIVE_BET_FONT_SIZE_SMALL
var normalScale := 1.0


func _init() -> void:
	super()
	syncAllChild(Res.GBCUser)
	var num: Label = ui("labelNumDiamond")
	Utility._settings(num).font_size = 30
	defaultFontSize = Utility._settings(ui("labelUserName")).font_size
	for i in 3:
		Utility.setTextBtnOrange(_label(i))
	_initAvatar()
	setMode(DataBCModule.getInstance().getMode())
	activeBetButton(0)
	updateListBetAmounts([1, 3, 5])
	refresh()
	Utility._settings(num).font = Utility.getNumberFont()
	for i in 3:
		Utility._settings(_label(i)).font = Utility.getNumberFont()
	_initLevelBar()
	_addItemSkill()


func _btn(i: int) -> Control:
	return ui("btnBet0%d" % i)


func _label(i: int) -> Label:
	return ui("labelBet0%d" % i)


func _image(i: int) -> Control:
	return ui("imageBet0%d" % i)


func refresh() -> void:
	if userAvatar:
		userAvatar.updateAvatar(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")))


func _addItemSkill() -> void:
	itemSkill = MiniGameItemSkill.create(ItemConstants.ITEM_ID.X2EXP, ItemsManager.getInstance().getItemAmount(ItemConstants.ITEM_ID.X2EXP))
	itemSkill.setDelegate(BCModule.getInstance())
	var frame: Control = ui("imageFrame")
	frame.add_child(itemSkill)
	itemSkill.position = Vector2(-50, frame.size.y - 100)


func _initLevelBar() -> void:
	_levelBar = LevelBarMG.new()
	var frame: Control = ui("imageFrame")
	frame.add_child(_levelBar)
	_levelBar.position = Vector2(frame.size.x * 0.15, frame.size.y * (1 - 0.225))


func onTouchEndEvent(sender: Control) -> void:
	BCModule.getInstance().getData().resetIdelTime()
	for i in 3:
		if sender == _btn(i):
			BCModule.getInstance().activeBetButton(i)
			return
	if sender == ui("btnReset"):
		BCModule.getInstance().sendMG2ResetRequest()
	elif sender == ui("btnAdd"):
		onBtnAddClicked()


func onBtnAddClicked() -> void:
	BCModule.getInstance().showShop()


func _initAvatar() -> void:
	var img: Control = ui("imageUserAvatar")
	var hud := ItemSet.getMine().getHUD()
	userAvatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, Avatar.getMinigameAvatarFrame(hud.getId()) if hud else "")
	img.add_child(userAvatar)
	var half := img.size * img.scale * 0.5
	userAvatar.position = half
	userAvatar.adaptWithSize(half.x * 2, half.y * 2)


func getPositionUserDiamondIcon() -> Vector2:
	return GameUtils.getWorldPosition(ui("imageDiamond"))


func updateUserName(n: String) -> void:
	var l: Label = ui("labelUserName")
	l.text = n
	Utility._settings(l).font_size = defaultFontSize
	MeowUtils.formatName(l, 170)


func updateUserNumDiamonds(n: float) -> void:
	(ui("labelNumDiamond") as Label).text = MeowUtils.formatNumber(n, 5, true)


## updateUserData(userInfo): userInfo.getDisplayName() = name or id
func updateUserData(info: Dictionary) -> void:
	userId = int(info.get("userId", -1))
	var n: String = info.get("userName", "")
	updateUserName(n if n != "" else str(userId))
	var mode := DataBCModule.getInstance().getMode()
	updateUserNumDiamonds(info.get("ticket", 0) if mode == BC_MODE.GEM else info.get("gold", 0))


func updateExp() -> void:
	_levelBar.updateLevelExp(true)


## loadButtonTextures on a ccui.Button (not scale-9) also resizes it to the frame
func _loadBtn(btn: Control, frame: String) -> void:
	UIUtils.loadButtonTextures(btn, frame, frame, frame)
	var tex := ResMgr.getTexture(frame)
	if tex:
		UIUtils.setCocosWidth(btn, tex.get_size().x)
		UIUtils.setCocosHeight(btn, tex.get_size().y)


func resetBetButtons() -> void:
	for i in 3:
		_loadBtn(_btn(i), "btn_bet_small.png")  # the labels are percent-anchored: they follow the new size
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


## "Thắng +N" over my panel (after the coins fly), diadem when I won the most
func showNumWinGems(winGems: float, isMost: bool, callbackOnDone: Callable) -> void:
	if winGems <= 0:
		updateExp()
		if callbackOnDone.is_valid():
			callbackOnDone.call()
		Sound.playSoundEffect(SoundEffects.gachanimal_lose)
		return
	var frame: Control = ui("imageFrame")
	var text := Utility.createText(Localization.text("txt_win") + " +" + MeowUtils.formatNumber(winGems, 13, true), 40)
	Utility.setTextColor(text, Color8(252, 245, 55))
	frame.add_child(text)
	Utility.setCenter(text, Vector2(frame.size.x * 0.5, frame.size.y + 10), frame.size.y)
	text.modulate.a = 0
	var y := text.position.y
	var t := text.create_tween()
	t.tween_interval(BCModule.FLY_ACTION_TIME)
	t.tween_property(text, "position:y", y - 20, 0.2)
	t.parallel().tween_property(text, "modulate:a", 1.0, 0.15)
	t.tween_interval(1)
	t.tween_callback(func():  # spawn(moveDown 0.4, sequence(delay 0.1, fadeOut 0.3))
		var f := text.create_tween()
		f.tween_interval(0.1)
		f.tween_property(text, "modulate:a", 0.0, 0.3))
	t.tween_property(text, "position:y", y - 20 + 3, 0.1)
	t.tween_property(text, "position:y", y - 20 + 8, 0.1)
	t.tween_property(text, "position:y", y - 20 + 15, 0.2)
	t.tween_callback(updateExp)
	t.tween_interval(0.1)
	t.tween_callback(func():
		if isMost:
			showDiadem()
		if callbackOnDone.is_valid():
			callbackOnDone.call())
	t.tween_callback(text.queue_free)
	Sound.playSoundEffect(SoundEffects.gachanimal_win)


func showDiadem() -> void:
	BCDiadem.show(ui("imageUserAvatar"))


func hideDiadem() -> void:
	BCDiadem.hide(ui("imageUserAvatar"))


func doActionUserTakeWinDiamonds(prev: float, next: float, time: float) -> void:
	if time <= 0:
		return
	currDiamonds = prev
	nextDiamonds = next
	updateUserNumDiamonds(next)
	var lbl: Control = ui("labelNumDiamond")
	lbl.pivot_offset = lbl.size * 0.5
	var t := lbl.create_tween()
	t.tween_property(lbl, "scale", Vector2.ONE * 1.5, 0.4)
	t.parallel().tween_property(lbl, "modulate:a", 1.0, 0.3)
	t.tween_property(lbl, "scale", Vector2.ONE, 0.2)
	t.tween_callback(func(): BCModule.getInstance().onUserTakeWinDiamondsDone())


func userResetBet(n: float) -> void:
	updateUserNumDiamonds(n)


func getAvatarPosition() -> Vector2:
	return GameUtils.getWorldPosition(ui("imageUserAvatar"))


func getChatPosition() -> Vector2:
	var p := getAvatarPosition()
	var img: Control = ui("imageUserAvatar")
	return Vector2(p.x, p.y + img.size.y * 0.4)


func getTutorialBetButtonPosition() -> Vector2:
	return GameUtils.getWorldPosition(_btn(0))


func getTutorialResetButtonPosition() -> Vector2:
	return GameUtils.getWorldPosition(ui("btnReset"))


func getDiamondPosition() -> Vector2:
	return GameUtils.getWorldPosition(ui("imageDiamond"))


func setMode(mode: int) -> void:
	BCUtils.reloadTextureByMode(ui("imageDiamond"), mode)
	for i in 3:
		BCUtils.reloadTextureByMode(_image(i), mode)
	normalScale = _image(0).scale.x


func useX2ExpItem(result: int, expireTime: float) -> void:
	if result == 1:
		_levelBar.enableEffectUseItemX2Exp(true)
	itemSkill.use(result, expireTime)


func getLevelBar() -> LevelBarMG:
	return _levelBar

## BingoPlayerUI — ported from src/game/mini-game/menu/bingo/view/BingoPlayerUI.js (layout Res.BINGO_PLAYER_CSS)
## A seat around the hotpot table: avatar, level, flag, the ticket shown on 5 dish slots (3 used), "wait" badge when
## one number is missing, crown + win / lose badge. Left seats are mirrored (Cocos widget flip = scaleX -1).
## Node = Cocos node (zero size). No HUD frame: _initAvatar(reInit, border) builds a plain circle Avatar (JS).
class_name BingoPlayerUI
extends BaseNode

const DIRECT := {LEFT = 1, RIGHT = 2}

var _playerId := -1
var _country = null
var _side = null
var _avatar: Avatar = null
var avatar = null
var _hud = null
var _isBet := false
var _isShowedNumber := false
var _readyFlag := false  # JS _ready
var _listBingoBox: Array = []
var _listImageBingoBox: Array = []
var _listImgDish: Array = []
var _listNumber: Array = []
var _resColor = null
var _listNumberBingo: Dictionary = {}
var _listIndex: Array = []
var _effectWin: BingoEffectUI = null
var _effectLose: BingoEffectUI = null
var _dishBase: Array = []  # dish anchor points (Godot, parent-local), read in _ready: playEffectStarJump hops from them


func _init() -> void:
	super()
	syncAllChild(Res.BINGO_PLAYER_CSS)
	offTouchSound()
	for i in range(1, 6):
		_listBingoBox.append(ui("_imgBingoBox0%d" % i))
		_listImageBingoBox.append(ui("_imgBingoStar0%d" % i))
		_listImgDish.append(ui("_imgDish0%d" % i))
		_listNumber.append(ui("_txtNumber0%d" % i))
	_initGUI()
	_initAvatar(false)
	_newGame()
	(ui("_imgFlag") as Control).visible = false
	_setNoneStatus()


func _initAvatar(reInit: bool, _border = null) -> void:
	var img: Control = ui("_imgAvatar")
	if reInit and _avatar:
		_avatar.queue_free()
		_avatar = null
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
	var half := img.size * img.scale * 0.5
	_avatar.position = half
	_avatar.adaptWithSize(half.x * 2, half.y * 2)
	img.add_child(_avatar)
	img.show_behind_parent = true  # setLocalZOrder(-1): under the player box
	if reInit and avatar != null:
		_avatar.updateAvatar(avatar)


## the dish anchor points, in the tree (anchored to their box: the box size is zero before add_child)
func _ready() -> void:
	_dishBase.clear()
	for d in _listImgDish:
		_dishBase.append((d as Control).position + (d as Control).pivot_offset)


func _initGUI() -> void:
	var box: Control = ui("_imgPlayerBox")
	_effectWin = BingoEffectUI.createWin()
	_effectWin.z_index = 2
	box.add_child(_effectWin)
	_effectWin.position = box.size * 0.5
	_effectWin.visible = false
	_effectWin.setEffectScale(BingoEffectUI.SCALE_VALUE.WIN.PLAYER)
	_effectLose = BingoEffectUI.createLose()
	_effectLose.z_index = 2
	box.add_child(_effectLose)
	_effectLose.position = box.size * 0.5
	_effectLose.visible = false
	_effectLose.setEffectScale(BingoEffectUI.SCALE_VALUE.LOSE.PLAYER)


func _reset() -> void:
	_isBet = false
	_isShowedNumber = false
	_readyFlag = false
	_resColor = BingoUtils.getColor()
	_listNumberBingo = BingoUtils.createEmptyBingoBox()


# ──────────────────────── Status ────────────────────────

func isNone() -> bool:
	return not (ui("_imgBingoBox") as Control).visible


func _setStatus(box: bool, wait: bool) -> void:
	(ui("_imgBingoBox") as Control).visible = box
	(ui("_imgWait") as Control).visible = wait
	(ui("_labelLevel") as Control).visible = box
	_avatar.visible = box
	(ui("_btnAvatar") as Control).visible = box
	var btn: Control = ui("_btnPlayer")
	btn.mouse_filter = Control.MOUSE_FILTER_STOP if box else Control.MOUSE_FILTER_IGNORE
	btn.visible = box
	(ui("_imgFlag") as Control).visible = box and _country != null


func _setNoneStatus() -> void:
	_setStatus(false, false)


func _setReadyStatus() -> void:
	_setStatus(true, false)


## (the JS tests `_imgFlag & country`: the flag is never re-shown here)
func _setWaitingStatus() -> void:
	var flag := (ui("_imgFlag") as Control).visible
	_setStatus(true, true)
	(ui("_imgFlag") as Control).visible = flag


# ──────────────────────── Ticket ────────────────────────

func _initListIndex(amount: int) -> void:
	_listIndex = BingoUtils.getIndexBox(amount)


func fastShowAllNumber(listNumber: Array) -> void:
	if _isShowedNumber:
		# same ticket (setValue shuffles the order): keep the dishes and their lit state; rewriting the labels in the
		# new order would show number B on the lit dish of number A
		if BingoUtils.isSameTicketNumbers(_getShownNumbers(), listNumber):
			return
		# really another ticket: rebuild it on the shown dishes, none lit
		var j := 0
		_listNumberBingo = BingoUtils.createEmptyBingoBox()
		for k in _listImgDish.size():
			if (_listImgDish[k] as Control).visible and j < listNumber.size():
				var number: int = listNumber[j]
				j += 1
				_listNumberBingo[number] = k
				(_listNumber[k] as Label).text = str(number)
				(_listImgDish[k] as Control).modulate.a = 127.0 / 255
				Utility.reloadImageTexture(_listImgDish[k], BingoUtils.getImgDish(number))
		return
	_isShowedNumber = true
	for i in listNumber.size():
		showNumberBingo(listNumber[i], i)


func _getShownNumbers() -> Array:
	var numbers := []
	for k in _listImgDish.size():
		if (_listImgDish[k] as Control).visible:
			numbers.append(int((_listNumber[k] as Label).text))
	return numbers


func showNumberBingo(number: int, stt: int) -> void:
	if stt >= _listIndex.size():
		return
	var index: int = _listIndex[stt]
	var dish: Control = _listImgDish[index]
	if not is_instance_valid(dish):
		return
	(_listNumber[index] as Control).visible = true
	(_listNumber[index] as Label).text = str(number)
	dish.visible = true
	dish.modulate.a = 127.0 / 255
	(_listBingoBox[index] as Control).visible = true
	Utility.reloadImageTexture(dish, BingoUtils.getImgDish(number))
	_listNumberBingo[number] = index
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(self):
			_blink(_listBingoBox[index], _listImageBingoBox[index]))


## blink particles on a dish slot for 1 s
func _blink(box: Control, star: Control) -> void:
	var p := CCParticleSystem.create(Res.blink_plist)
	p.setAutoRemoveOnFinish(true)
	p.z_index = 3
	box.add_child(p)
	p.position = star.position + star.pivot_offset
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free())


func fastShowNumberBingo(number: int, stt: int) -> void:
	if _isShowedNumber or stt >= _listIndex.size():
		return
	var index: int = _listIndex[stt]
	var dish: Control = _listImgDish[index]
	dish.visible = true
	dish.modulate.a = 127.0 / 255
	(_listImageBingoBox[index] as Control).visible = false
	_listNumberBingo[number] = index
	(_listNumber[index] as Control).visible = true
	(_listNumber[index] as Label).text = str(number)
	Utility.reloadImageTexture(dish, BingoUtils.getImgDish(number))


# ──────────────────────── Setters ────────────────────────

## mirrored seat (left column): the frame flips, its contents flip back
func _setSide(side: int) -> void:
	_side = side
	if side == DIRECT.LEFT:
		for n in ["_btnPlayer", "_btnAvatar", "_imgBingoBox", "_imgAvatar", "_imgWait", "_imgFlag", "_imgLevelBox"]:
			var c: Control = ui(n)
			c.scale.x = -absf(c.scale.x)
		_effectWin.scale.x = -1
		_effectLose.scale.x = -1


func _setAvatar(url: String) -> void:
	if avatar != url:
		avatar = url
		if _avatar:
			_avatar.updateAvatar(url)


func setLabelLevel(level: int) -> void:
	(ui("_labelLevel") as Label).text = "Lv. " + str(level)


func setCountry(country: int) -> void:
	var flag := GameUtils.getFlag(country)
	if country == 0 or flag == "":
		_country = null
		(ui("_imgFlag") as Control).visible = false
		return
	_country = country
	(ui("_imgFlag") as Control).visible = true
	Utility.reloadImageTexture(ui("_imgFlag"), flag)


func setPlayerId(playerId: int) -> void:
	if _playerId != playerId:
		hideCrown()
	_playerId = playerId


func setReady(r: bool) -> void:
	_readyFlag = r


func setIsBet() -> void:
	_isBet = true
	(ui("_imgBingoBox") as Control).modulate.a = 1.0


func isReady() -> bool:
	return _readyFlag


func getPlayerId() -> int:
	return _playerId


## Cocos world position of the avatar button
func getGoldPosition() -> Vector2:
	var b: Control = ui("_btnAvatar")
	if not is_instance_valid(b) or not b.is_inside_tree():
		return Vector2(-1000, -1000)
	return GameUtils.getWorldPosition(b)


func getPositionUserBingoBox() -> Vector2:
	return GameUtils.getWorldPosition(ui("_imgBingoBox"))


func getPositionUserBingoBoxIndex(number: int) -> Vector2:
	var index: int = _listNumberBingo.get(number, -1)
	if index < 0 or index >= _listBingoBox.size():
		return Vector2.ZERO
	return GameUtils.getWorldPosition(_listBingoBox[index])


# ──────────────────────── Effects ────────────────────────

func playEffectHasTicket() -> void:
	pass


func playEffectHasNotTicket() -> void:
	_listNumberBingo = BingoUtils.createEmptyBingoBox()
	for i in 5:
		(_listImgDish[i] as Control).visible = false
		(_listImageBingoBox[i] as Control).visible = false
		(_listBingoBox[i] as Control).visible = false
		(_listNumber[i] as Control).visible = false


func _onBetAction() -> void:
	if not _isBet:
		playEffectHasTicket()
	_isBet = true


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnPlayer") or sender == ui("_btnAvatar"):
		_onInteract()


func _onInteract() -> void:
	BingoManager.getInstance()._onShowInteract(_playerId, _hud)


func _newGame() -> void:
	_reset()
	if _playerId > 0:
		_setReadyStatus()
	else:
		_setNoneStatus()
	var box: Control = ui("_imgPlayerBox")
	for n in ["glow_1", "glow_2", "particle_1", "particle_2"]:
		var c := box.get_node_or_null(n)
		if c:
			c.queue_free()
	playEffectHasNotTicket()
	_effectWin._reset()
	_effectLose._reset()


func showEffectWin() -> void:
	_effectWin.showEffect()


func showEffectLost() -> void:
	_effectLose.showEffect()


## crown "win.png" at (88.5 %, 110 %) of the box (pops in), a light + glow flash and blinks on the avatar
func showCrown() -> void:
	var box: Control = ui("_imgPlayerBox")
	var win := Sprite2D.new()
	win.name = "crown"
	win.texture = ResMgr.getTexture("win.png")
	box.add_child(win)
	win.position = Vector2(box.size.x * 0.885, box.size.y - box.size.y * 1.1)
	win.modulate.a = 0
	win.scale = Vector2.ONE
	if _side == DIRECT.LEFT:
		win.flip_h = true
	var s := win.create_tween()
	for st in [[0.25, 1 / 6.0], [0.7, 1 / 15.0], [0.5, 1 / 15.0], [0.25, 1 / 15.0]]:
		s.tween_property(win, "scale", Vector2.ONE * st[0], st[1])
	win.create_tween().tween_property(win, "modulate:a", 1.0, 0.1)
	var img: Control = ui("_imgAvatar")
	# light / glow / blink: added to the avatar at the crown's box coordinates (as in the JS)
	var p := Vector2(win.position.x, img.size.y - (box.size.y * 1.1))
	var light := Sprite2D.new()
	light.texture = ResMgr.getTexture("wheel_eff_congrate.png")
	img.add_child(light)
	light.position = p
	light.modulate.a = 0
	light.scale = Vector2.ONE * 0.3
	var lf := light.create_tween()
	lf.tween_interval(1 / 6.0)
	lf.tween_property(light, "modulate:a", 1.0, 1 / 6.0)
	lf.tween_property(light, "modulate:a", 0.0, 1 / 6.0)
	var ls := light.create_tween()
	ls.tween_interval(7 / 30.0)
	ls.tween_property(light, "scale", Vector2.ONE * 0.9, 9 / 30.0)
	ls.tween_callback(light.queue_free)
	var glow := Sprite2D.new()
	glow.texture = light.texture
	img.add_child(glow)
	glow.position = p
	glow.modulate.a = 0
	glow.scale = Vector2.ONE * 2
	var gf := glow.create_tween()
	gf.tween_property(glow, "modulate:a", 1.0, 0.1)
	gf.tween_property(glow, "modulate:a", 0.0, 2 / 15.0)
	var gs := glow.create_tween()
	gs.tween_property(glow, "scale", Vector2.ONE * 1.6, 0.1)
	gs.tween_property(glow, "scale", Vector2.ONE * 0.6, 1 / 6.0)
	gs.tween_callback(glow.queue_free)
	var particle := CCParticleSystem.create(Res.blink_plist)
	particle.setAutoRemoveOnFinish(true)
	img.add_child(particle)
	particle.position = p
	var pt := particle.create_tween()
	pt.tween_interval(3.5)
	pt.tween_property(particle, "modulate:a", 0.0, 0.5)
	pt.tween_callback(particle.queue_free)


func hideCrown(action: bool = true) -> void:
	var box: Control = ui("_imgPlayerBox")
	var win := box.get_node_or_null("crown")
	if not win:
		return
	win.name = "crown_closing"
	if action:
		var t := win.create_tween()
		t.tween_property(win, "modulate:a", 0.0, 0.5)
		t.tween_callback(win.queue_free)
	else:
		win.queue_free()


func playEffectWin() -> void:
	var delayTime := 0.0
	for i in _listImgDish.size():
		if (_listImgDish[i] as Control).visible:
			playEffectStarJump(i, delayTime)
			delayTime += 0.25


## the dish squashes and hops 40 px
func playEffectStarJump(index: int, delayTime: float) -> void:
	var dish: Control = _listImgDish[index]
	if not is_instance_valid(dish):
		return
	dish.scale = Vector2.ONE
	var base: Vector2 = _dishBase[index] - dish.pivot_offset
	dish.position = base
	if dish.has_meta(&"tw"):
		for t in dish.get_meta(&"tw"):
			(t as Tween).kill()
	var s := dish.create_tween()
	s.tween_interval(delayTime)
	for st in [[1.5, 1, 6], [1, 1.25, 4], [1.25, 0.95, 4], [1, 1, 3]]:
		s.tween_property(dish, "scale", Vector2(st[0], st[1]), st[2] / 30.0)
	var m := dish.create_tween()
	m.tween_interval(delayTime + 6 / 30.0)
	m.tween_property(dish, "position", base + Vector2(0, -40), 4 / 30.0)
	m.tween_property(dish, "position", base, 4 / 30.0)
	dish.set_meta(&"tw", [s, m])


# ──────────────────────── Detect number ────────────────────────

func showActionDetectNumber(number: int) -> bool:
	var index: int = _listNumberBingo.get(number, -1)
	if index >= 0 and index < 5:
		var layer := BingoScene.instance
		if layer:
			layer.doEffectNumberMoveToUser(self, number, 0.5)
		get_tree().create_timer(0.6).timeout.connect(func():
			if is_instance_valid(self):
				doEffectShowStar(index))
		return true
	return false


func doEffectShowStar(index: int) -> void:
	(_listImgDish[index] as Control).modulate.a = 1.0
	var player := BingoData.getInstance().getPlayer(_playerId)
	if player and player.isWaitingBingo():
		pass  # (the JS builds a callback for a commented-out jump: the "wait" badge never shows here)


func doEffectWaitingBingo() -> void:
	_setWaitingStatus()


func fastDetectNumberBingo(number: int) -> void:
	var index: int = _listNumberBingo.get(number, -1)
	if index >= 0 and index < 5:
		(_listImgDish[index] as Control).visible = true
		(_listImgDish[index] as Control).modulate.a = 1.0  # called before I entered: lit like a normal call
		(_listNumber[index] as Control).visible = true
		(_listNumber[index] as Label).text = str(number)
		var player := BingoData.getInstance().getPlayer(_playerId)
		if player and player.isWaitingBingo():
			doEffectWaitingBingo()

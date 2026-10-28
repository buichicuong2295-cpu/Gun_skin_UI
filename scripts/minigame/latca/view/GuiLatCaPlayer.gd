## GuiLatCaPlayer — ported from src/game/mini-game/menu/LatCa/ui/GuiLatCaPlayer.js (layout Res.GLatCaPlayer)
## Another player around the Lật Cá table: avatar (+ flag), tap = interact menu, a small ball (x0.6) dealt next to
## the avatar (dim until the player bets), opened after the result, diadem for the winner.
## Node = Cocos widget (zero size).
class_name GuiLatCaPlayer
extends BaseNode

var playerId := -1
var avatar = null
var country := 0
var haveVIP_HUD := false
var userAvatar: Avatar = null
var _hud = null
var _hasBet := false
var _ball: LatCaBall = null
var _ballScale := 0.6
var _ballIsActived := false
var _isWinner := false
var _ballTween: Tween = null
var _openTween: Tween = null


func _init() -> void:
	super()
	syncAllChild(Res.GLatCaPlayer)
	initAvatar(false, "")
	_ball = LatCaBall.create()
	add_child(_ball)
	_ball.visible = false


func onTouchEndEvent(sender: Control) -> void:
	LatCaModule.getInstance().getData().resetIdelTime()
	if sender == ui("btnPlayer"):
		LatCaModule.getInstance().showInteractMenu(playerId, _hud)


func initAvatar(reInit: bool, border: String) -> void:
	var img: Control = ui("imageAvatar")
	if reInit and userAvatar:
		userAvatar.queue_free()
		userAvatar = null
	userAvatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, border)
	img.add_child(userAvatar)
	var half := img.size * img.scale * 0.5
	userAvatar.position = half
	userAvatar.adaptWithSize(half.x * 2, half.y * 2)
	if reInit and avatar != null:
		userAvatar.updateAvatar(avatar)


## updateHud(itemId): the HUD's getMinigameOtherAvatarFrame rebuilds the avatar (url kept)
func updateHud(itemId: int) -> void:
	_hud = ItemsManager.getInstance().getItemConfig(itemId)
	var border := Avatar.getMinigameOtherAvatarFrame(itemId)
	if border != "":
		initAvatar(true, border)


func reset() -> void:
	hideBall()


func hideBall() -> void:
	_ball.visible = false
	_ballIsActived = false


func updatePlayerId(id: int) -> void:
	if playerId != id:
		hideDiadem(false)
		_ball.visible = false
	playerId = id


func getPlayerId() -> int:
	return playerId


## btnPlayer centre in Cocos world space
func getGoldPosition() -> Vector2:
	return GameUtils.getWorldPosition(ui("btnPlayer"))


func setAvatar(url: String) -> void:
	if avatar != url:
		avatar = url
		if userAvatar:
			userAvatar.updateAvatar(url)


func setCountry(c: int) -> void:
	if c == 0 or country == c:
		return
	country = c
	var img: Control = ui("imageAvatar")
	var flag := img.get_node_or_null("Flag") as TextureRect
	var f := GameUtils.getFlag(c)
	if flag:
		Utility.reloadImageTexture(flag, f)
		return
	flag = TextureRect.new()
	flag.name = "Flag"
	flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag.texture = ResMgr.getTexture(f) if f != "" else null
	if flag.texture:
		flag.size = flag.texture.get_size()
	flag.z_index = 1
	img.add_child(flag)
	flag.position = Vector2(img.size.x * 0.5 - flag.size.x * 0.5, -flag.size.y - 3)


func newGame() -> void:
	_hasBet = false
	if _openTween:
		_openTween.kill()
	_ball.visible = false


## toOpenCard(delay, value): the result number (-1 = did not bet: no ball)
func toOpenCard(delay: float = 0.0, value: int = 0) -> void:
	if value < 0:
		hideBall()
		return
	_openTween = create_tween()
	_openTween.tween_interval(delay)
	_openTween.tween_callback(func(): openCard(value))


func openCard(value: int) -> void:
	_ball.setNumber(value)
	_ball.justShowNumber(func(): LatCaModule.getInstance().eventCallback(LatCaModule.EVENT_ID.OPEN_CARD_FINISH))


func playEffectWin() -> void:
	_ball.playAnimWin(func(): LatCaModule.getInstance().eventCallback(LatCaModule.EVENT_ID.EFFECT_WIN_FINISH))


func showDiadem() -> void:
	BCDiadem.show(ui("imageAvatar"))


func hideDiadem(hasAnim: bool = true) -> void:
	var img: Control = ui("imageAvatar")
	var win := img.get_node_or_null("diadem")
	if not win:
		return
	if hasAnim:
		BCDiadem.hide(img)
	else:
		win.queue_free()
		img.remove_child(win)


## ball spot next to the avatar: (-85, 10) on the right half of the screen, (85, 10) on the left (Cocos)
func getPosCard() -> Vector2:
	var world := GameUtils.getWorldPosition(self)
	if world.x >= GameUtils.getWinSize(self).x * 0.5:
		return Vector2(-85, 10)
	return Vector2(85, 10)


func isReady() -> bool:
	return visible


func setColorId(colorId: int) -> LatCaBall:
	_ball.reset()
	_ball.visible = true
	_ball.setColorIndex(colorId)
	return _ball


## the ball flies from the dealer (worldPos) to its spot, dim and shrinking to 0.6
func animDealCard(delay: float, worldPos: Vector2, callback: Callable = Callable()) -> void:
	var des := getPosCard()
	if _ballTween:
		_ballTween.kill()
	_ball.modulate.a = 0
	_ball.setImgOverlayVisible(true)
	_ballIsActived = false
	_ball.position = GameUtils.toLocal(self, worldPos)
	_ball.scale = Vector2.ONE
	_ballTween = _ball.create_tween()
	_ballTween.tween_interval(delay)
	_ballTween.tween_property(_ball, "modulate:a", LatCaScene.OPACITY_BLOCK_CARD / 255.0, 0.05)
	_ballTween.parallel().tween_property(_ball, "position", Vector2(des.x, -des.y), 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_ballTween.parallel().tween_property(_ball, "scale", Vector2.ONE * _ballScale, 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if callback.is_valid():
		_ballTween.tween_callback(callback)


func setIsWinner(v: bool) -> void:
	_isWinner = v
	_ball.setIsWinner(v)


func hasBall() -> bool:
	return is_instance_valid(_ball) and _ball.visible


func checkToActiveCard() -> void:
	if _hasBet:
		activeCard()


func hasBet() -> bool:
	return _hasBet


func setHasBet(v: bool) -> void:
	_hasBet = v


func isCardActive() -> bool:
	return hasBall() and _ballIsActived


## the ball shown and lit (when the result opens): not dealt yet = put it on its spot, no deal animation
func forceActiveCard(colorId: int) -> void:
	if not hasBall():
		setColorId(colorId)
		if _ballTween:
			_ballTween.kill()
		var des := getPosCard()
		_ball.position = Vector2(des.x, -des.y)
		_ball.scale = Vector2.ONE * _ballScale
		_ballIsActived = false
	_hasBet = true
	activeCard()


func activeCard() -> void:
	if _ballIsActived:
		return
	_ballIsActived = true
	_ball.modulate.a = 1.0
	_ball.setImgOverlayVisible(false)
	_ball.visible = true
	_ball.playCCSAnimJump()

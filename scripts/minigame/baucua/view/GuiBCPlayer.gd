## GuiBCPlayer — ported from src/game/mini-game/menu/baucua/ui/GuiBCPlayer.js (layout Res.GBCPlayer)
## One of the 8 other players around the table: avatar (+ country flag), gems / gold, tap = interact menu,
## "+N" win text and diadem. Node = Cocos widget (zero size).
class_name GuiBCPlayer
extends BaseNode

var playerId := -1
var avatar = null  # url
var country := 0
var haveVIP_HUD := false
var userAvatar: Avatar = null
var _hud = null


func _init() -> void:
	super()
	syncAllChild(Res.GBCPlayer)
	initAvatar(false, "")
	(ui("labelPlayerId") as Control).visible = false
	setMode(DataBCModule.getInstance().getMode())
	Utility._settings(ui("labelNDiamonds")).font = Utility.getNumberFont()


func onTouchEndEvent(sender: Control) -> void:
	BCModule.getInstance().getData().resetIdelTime()
	if sender == ui("btnPlayer"):
		BCModule.getInstance().showInteractMenu(playerId, _hud)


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


## updateHud(hudId): the HUD's getMinigameOtherAvatarFrame rebuilds the avatar (url kept)
func updateHud(hudId: int) -> void:
	_hud = ItemsManager.getInstance().getItemConfig(hudId)
	var border := Avatar.getMinigameOtherAvatarFrame(hudId)
	if border != "":
		initAvatar(true, border)


func reset() -> void:
	(ui("labelNDiamonds") as Label).text = "0"
	(ui("labelPlayerId") as Label).text = "-1"


func updateNumDiamonds(amount: float) -> void:
	(ui("labelNDiamonds") as Label).text = MeowUtils.formatNumber(amount, 5, true)


func updatePlayerId(id: int) -> void:
	playerId = id
	(ui("labelPlayerId") as Label).text = str(id)


func getPlayerId() -> int:
	return playerId


## gem icon in Cocos world space (spawn point of this player's bets / gifts)
func getSpawnDiamondPosition() -> Vector2:
	return GameUtils.getWorldPosition(ui("imageDiamond"))


func getDiamondPosition() -> Vector2:
	return getSpawnDiamondPosition()


## "+N" over the avatar, rising in 5 decreasing steps
func showNumWinGems(winGems: float, isMost: bool) -> void:
	if winGems <= 0:
		return
	var img: Control = ui("imageAvatar")
	var text := Utility.createText("+" + MeowUtils.formatNumber(winGems, 9, true), 30)
	Utility.setTextColor(text, Color8(252, 245, 55))
	img.add_child(text)
	Utility.setCenter(text, Vector2(img.size.x * 0.5, img.size.y + 20), img.size.y)
	text.modulate.a = 0
	var y := text.position.y
	var t := text.create_tween()
	t.tween_interval(BCModule.FLY_ACTION_TIME)
	t.tween_callback(func(): text.create_tween().tween_property(text, "modulate:a", 1.0, 0.2))
	var acc := 0.0
	for k in [0.5, 0.4, 0.3, 0.2, 0.1]:
		acc += 10 * k
		t.tween_property(text, "position:y", y - acc, 0.1)
	t.tween_interval(1)
	t.tween_callback(func():
		var f := text.create_tween()
		f.tween_interval(0.1)
		f.tween_property(text, "modulate:a", 0.0, 0.3))
	t.tween_property(text, "position:y", y - acc + 3, 0.1)
	t.tween_property(text, "position:y", y - acc + 8, 0.1)
	t.tween_property(text, "position:y", y - acc + 15, 0.2)
	t.tween_interval(0.1)
	t.tween_callback(func():
		if isMost:
			showDiadem())
	t.tween_callback(text.queue_free)


func showDiadem() -> void:
	BCDiadem.show(ui("imageAvatar"))


func hideDiadem() -> void:
	BCDiadem.hide(ui("imageAvatar"))


func setAvatar(url: String) -> void:
	if avatar != url:
		avatar = url
		if userAvatar:
			userAvatar.updateAvatar(url)


## country flag over the avatar (scale 0.8)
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
	flag.pivot_offset = flag.size * 0.5
	flag.scale = Vector2.ONE * 0.8
	flag.z_index = 1
	img.add_child(flag)
	# (w / 2, h + flag.h / 2 + 3) Cocos
	flag.position = Vector2(img.size.x * 0.5, -flag.size.y * 0.5 - 3) - flag.pivot_offset


func setMode(mode: int) -> void:
	BCUtils.reloadTextureByMode(ui("imageDiamond"), mode)

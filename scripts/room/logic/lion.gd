## Lion — src/game/room/logic/fish/lion/Lion.js (+ LionBossData): the lion boss. When caught (onCatch) it shows its
## gold board, flies to the winner's extra-gun slot (GuiUserInRoom.addExtraGunLion), plays the activation effect
## (EffectActiveLion) and then roars there: every 1.5 s an AOE spine hits the whole table, and the owner sends the
## AOE hit (INGAME_LION_AOE) every LionBossData.timeSendServer seconds. Fish it kills fly into it and its board
## counts the gold up (earnGold); the LION_AOE buff end makes it leave (disappear), the gold comes with BOARD_INFO.
## It lives outside FishManager while active (RoomScene._activeLions).
## TODO(GĐ2): emo troll, chat bubble, avatar on the board (commented out in the JS too)
class_name Lion
extends Fish

const TIME_DELAY_AOE := 1.5
const ANIM_EARN_GOLD_DURATION := 45
const ROAR_FRAMES := 20  # Lan_Effect_Roar_00000..19

static var timeSendServer := 1.0  # LionBossData.getTimeSendServer (LION_BOSS_INFO)
static var caughtGifts: Array = []  # LionBossData.getCaughtGifts (LION_BOSS_INFO): [{id, amount}]

var spineEffect: SpineSprite = null
var _owner := {}
var _unit := 1.0
var _gold := 0.0
var _desGold := 0.0
var _isActivedSkill := false
var _imgBoard: Sprite2D = null
var _txtCoin: TextWithIcon = null
var _countingGold := false
var _aoeTimer := -1.0
var _hitTimer := -1.0


func _initSprite() -> void:
	super()
	if spineEffect == null:
		spineEffect = SpineUtils.createFromAtlas(Res.spine_lion_aoe_atlas)
		if spineEffect:
			spineEffect.name = "spineEffect"
			spineEffect.visible = false
			spineEffect.scale = Vector2.ONE * 1.7
			spineEffect.animation_completed.connect(func(_s, _st, _e): spineEffect.visible = false)
			spriteFish.add_child(spineEffect)


func isActiveSkill() -> bool:
	return _isActivedSkill


func getGold() -> float:
	return _desGold


func getUserOwner() -> int:
	return int(_owner.get("userId", -1))


## onCatch(reward, userId, userName, avatar): board, smaller, out of the path; then the extra gun slot of the winner
func onCatch(reward: float, userId: int, userName: String, userAvatar: String) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	_owner = {"userId": userId, "userName": userName, "userAvatar": userAvatar}
	isDead = false
	_showBoard(reward)
	_visualNode().self_modulate = Color.WHITE
	_scale = 0.7
	scale = Vector2.ONE * 0.7
	_isActivedSkill = true
	canTargeting = false
	z_index = RoomScene.Z_GAME_CAUGHT  # over the seats: its gold board is not hidden under the owner's gold panel
	var user := room.getUserById(userId)
	if user:
		user.addExtraGunLion(self, func():
			_aoeTimer = 0
			_playEffectAOE()
			_hitTimer = 0
			sendHitToServer()
			loadRoarAnimation()
			Sound.playMusic(SoundEffects.soundMusic_lion_boss, true))


## the roar frames replace the swim animation, 1 s per loop
func loadRoarAnimation() -> void:
	var frames := []
	for i in ROAR_FRAMES:
		var t := ResMgr.getFrame("Lan_Effect_Roar_%05d.png" % i)
		if t:
			frames.append(t)
	if frames.is_empty():
		return
	_animFrames = frames
	_animDelay = 1.0 / frames.size()
	_animTime = 0


func sendHitToServer() -> void:
	if getUserOwner() == RoomModule.getInstance().myUserId and RoomScene.instance:
		RoomModule.getInstance().cmdSendLionAOE(hordeId, RoomScene.instance.getFishAffectByLion())


func _playEffectAOE() -> void:
	if spineEffect:
		spineEffect.visible = true
		spineEffect.get_animation_state().set_animation("animation", false, 0)
	get_tree().create_timer(0.5).timeout.connect(func():
		if RoomScene.instance:
			RoomScene.instance.playEffectHitAllFishes(RoomUtil.ID_LION_BULLET))


func _process(dt: float) -> void:
	super(dt)
	if _countingGold:
		_updateGold()
	if _aoeTimer >= 0:
		_aoeTimer += dt
		if _aoeTimer >= TIME_DELAY_AOE:
			_aoeTimer -= TIME_DELAY_AOE
			_playEffectAOE()
	if _hitTimer >= 0:
		_hitTimer += dt
		if _hitTimer >= timeSendServer:
			_hitTimer -= timeSendServer
			sendHitToServer()


## the lion leaves: board and loops stop, the room music comes back, the owner's slot is free
func disappear(_action: bool = true, onDone: Callable = Callable()) -> void:
	var wasActive := _isActivedSkill
	doBasicDisappear()
	var room := RoomScene.instance
	if room:
		var user := room.getUserById(getUserOwner())
		if user:
			user.removeExtraGunLion(self)
		room.onLionGone(self)
	if wasActive:
		Sound.playMusic(SoundEffects.soundMusic_vipmode, true)
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_callback(func():
		if onDone.is_valid():
			onDone.call()
		queue_free())


func doBasicDisappear() -> void:
	hordeId = -1
	isDead = true
	isMovingDone = true
	mover.isDead = true
	_aoeTimer = -1
	_hitTimer = -1
	_countingGold = false
	if spineEffect:
		spineEffect.visible = false
	_hideBoard()
	_isActivedSkill = false


## lion_board_reward next to the lion (mirrored for the right-bottom / left-top seats), upright for my view
func _showBoard(reward: float) -> void:
	_hideBoard()
	_desGold = reward
	_imgBoard = Sprite2D.new()
	_imgBoard.name = "_imgBoard"
	_imgBoard.texture = ResMgr.getFrame("lion_board_reward.png")
	_imgBoard.scale = Vector2.ZERO
	add_child(_imgBoard)
	var fs := spriteFish.texture.get_size() * spriteScale if spriteFish.texture else Vector2(200, 200)
	var p := Vector2(fs.x * 1.0, fs.y * 0.55)  # Cocos in the sprite (bottom-left origin)
	var room := RoomScene.instance
	var user := room.getUserById(getUserOwner()) if room else null
	if user and (user._chair == RoomUtil.CHAIR.BOTTOM_RIGHT or user._chair == RoomUtil.CHAIR.TOP_LEFT):
		p = fs - p
	_imgBoard.position = Vector2(p.x - fs.x * 0.5, fs.y * 0.5 - p.y)
	updateRewardBoard()
	var t := _imgBoard.create_tween()
	t.tween_property(_imgBoard, "scale", Vector2.ONE * 0.8, 0.15)
	t.tween_property(_imgBoard, "scale", Vector2.ONE * 0.6, 0.1)
	t.tween_callback(_addTxtCoin)


## the board stays upright: -fish rotation + my view turn
func updateRewardBoard() -> void:
	if _imgBoard:
		_imgBoard.rotation_degrees = -rotation_degrees + (RoomScene.instance.myRotation if RoomScene.instance else 0)


func _hideBoard() -> void:
	if is_instance_valid(_imgBoard):
		_imgBoard.queue_free()
	_imgBoard = null
	_txtCoin = null


func _addTxtCoin() -> void:
	if _imgBoard == null:
		return
	_txtCoin = TextWithIcon.create("", Utility.getNumberFont(), 45, "common_gold.png")
	_txtCoin.name = "_txtCoin"
	_txtCoin.setIconScale(0.6)
	_txtCoin.setColor(Color("#F7E65A"))
	_txtCoin.enableOutline(Color("#520707"), 3)
	_txtCoin.enableShadow(Color("#520707"), Vector2(1, 2))
	_imgBoard.add_child(_txtCoin)
	var bs := _imgBoard.texture.get_size() if _imgBoard.texture else Vector2.ZERO
	_txtCoin.position = Vector2(bs.x * 0.03, -bs.y * 0.03)  # (53 %, 53 %) of the board, from its centre
	_setRewardString(_desGold)


func setReward(gold: float) -> void:
	_countingGold = false
	_desGold = gold
	_setRewardString(gold)


## earnGold(gold): the board counts up (the JS unit is desGold - gold / 45: it reaches the total in one step)
func earnGold(gold: float) -> void:
	if gold <= 0:
		return
	_desGold += gold
	_unit = roundf(_desGold - _gold / ANIM_EARN_GOLD_DURATION)
	_animEarnGold(gold)
	_countingGold = true


func _updateGold() -> void:
	_gold += _unit
	if _gold >= _desGold:
		_gold = _desGold
		_setRewardString(_gold)
		_highlightGold()
		_countingGold = false
		return
	_setRewardString(_gold)


func getBoardText() -> String:
	return _txtCoin.getString() if _txtCoin and _txtCoin.has_method("getString") else ""


func _setRewardString(reward: float) -> void:
	if _txtCoin:
		_txtCoin.setString(MeowUtils.formatNumber(reward, 15, true))


func _highlightGold() -> void:
	if _txtCoin == null:
		return
	var t := _txtCoin.create_tween()
	t.tween_property(_txtCoin, "scale", Vector2.ONE * 1.15, 0.15)
	t.tween_property(_txtCoin, "scale", Vector2.ONE * 1.2, 0.15)
	t.tween_interval(0.5)
	t.tween_property(_txtCoin, "scale", Vector2.ONE, 0.3)


func _animEarnGold(amount: float) -> void:
	if isDead or _imgBoard == null or _imgBoard.texture == null:
		return
	var bs := _imgBoard.texture.get_size()
	var g := InteractAni.createEffectReceivedGold(_imgBoard, amount, Vector2(0, bs.y * 0.45))  # (50 %, 95 %) from the centre
	if g:
		g.scale = Vector2.ONE * 0.5
		g.setColor(Color("#F7E65A"))


## the active lion is not stunned
func affectShock() -> void:
	if _isActivedSkill:
		return
	super()


func deActiveShock() -> void:
	if _isActivedSkill:
		return
	super()


## Lion.performEffectCatch: bubble pop, then it flies to the destination keeping its size and staying alive
## (the flight to the extra gun slot)
func performEffectCatch(destination: Vector2, reward: float, to_view: Callable, callback: Callable = Callable(), timeSpeed: float = 1.0,
		canon: GuiUserInRoom = null, fromBomb: bool = false) -> void:
	loadCatchBubble(reward, canon, fromBomb)
	if spriteBubble and spriteBubble.texture and spriteFish and spriteFish.texture:
		var fsize := spriteFish.texture.get_size() * spriteFish.scale.abs()
		var bubbleScale := maxf(floorf(fsize.x), floorf(fsize.y)) / spriteBubble.texture.get_size().x
		spriteBubble.scale = Vector2.ONE * bubbleScale
		var b := spriteBubble.create_tween()
		b.tween_property(spriteBubble, "scale", Vector2.ONE * (bubbleScale + 0.3), 0.2 / timeSpeed)
		b.tween_property(spriteBubble, "scale", Vector2.ONE * (bubbleScale - 0.2), 0.2 / timeSpeed)
		b.tween_property(spriteBubble, "scale", Vector2.ONE * bubbleScale, 0.1 / timeSpeed)
	var t := create_tween()
	t.tween_interval(0.5 / timeSpeed)
	t.tween_property(self, "position", to_view.call(destination), 1.5 / timeSpeed)
	t.tween_callback(func():
		removeCatchBubble()
		if callback.is_valid():
			callback.call())

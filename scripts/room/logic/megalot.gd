## Megalot — src/game/room/logic/fish/megalot-boss/MegalotBoss.js (+ BoardGoldBehavior, MegalotPlayerAvatarBehavior,
## MegalotRemainTimeBehavior, layout _ccs.MegalotBoss): the jelly boss of the gacha. A spine (intro, then idle) with a
## gold board above it (the accumulated gold counts up, the mm:ss countdown blinks red at <= 5 s, a "+N" user bubble,
## a row of player avatars that keeps changing, mine with its own border). It always stays upright (gc.myRotation)
## and does not move during the intro. When the server draws the winner (MEGALOTT_GACHA_INFO) it flies to the centre,
## plays the gacha spine and the avatar slot machine (MegalotGachaBoard) stops on the winner.
## TODO(GĐ2): emo troll / reward board hooks of setRotation
class_name Megalot
extends Fish

const CCS := "res://scenes/ccs/game/fish/megalot-boss/MegalotBoss.tscn"
const TXT_GOLD := "<font outline=#0D2E57,3 size=50 color=#FFC92C> {value} </font><img id=gold_icon src=#common_small_gold.png scale=0.9>"
const ANIM_EARN_GOLD_DURATION := 30  # frames
const REMAIN_TIME_WARNING_THRESHOLD := 5
const REMAIN_TIME_WARNING_COLOR := Color8(255, 60, 60)
const PLAYER_AVATAR_SIZE := 40.0
const PLAYER_AVATAR_SPACING := 27.0
const PLAYER_AVATAR_MAX := 6
const PLAYER_AVATAR_ADD_TICK := 0.75
const PLAYER_AVATAR_SWAP_TICK := 0.5
const AVATAR_BORDER_MINE := "#MegalotAvatarMine.png"

var _ccs: BaseNode
var _imgBoard: Control
var _txtCoin: HtmlText
var _txtRemainTime: Label
var _imgUserBubble: Control
var _txtNumUser: Label
var _nodePlayerAvatar: Control
var _spineGacha: SpineSprite = null
var _gachaBoard: MegalotGachaBoard
var spine: SpineSprite = null
var _info: Dictionary = {}
var _totalGold := 0.0
# BoardGoldBehavior
var _gold := 0.0
var _desGold := 0.0
var _unit := 0.0
var _countingGold := false
# MegalotPlayerAvatarBehavior
var _mePlayerAvatar: Avatar = null
var _mePlayerAvatarBaseScale := 1.0
var _myGold := 0.0
var _addTick := -1.0  # < 0 = not scheduled
var _swapTick := -1.0
# MegalotRemainTimeBehavior
var _remainTime := 0
var _remainTimeWarning := false
var _remainTimeStarted := false
var _remainTick := -1.0
var _blinkTween: Tween = null
var _pulseTween: Tween = null
var _viewPos := Vector2.ZERO  # the last shown position (kept while blockMove)


## SpineFish ctor + _initCCSChildren + _addFishSpine + _adjust, then appear (onFishAppear)
func _initSprite() -> void:
	super()
	spriteFish.visible = false
	if _ccs == null:
		_ccs = BaseNode.new()
		_ccs.name = "_ccs"
		_ccs.syncAllChild(CCS)
		add_child(_ccs)
		# by path: the nested _gachaBoard layout has its own _imgBoard / _txtCoin / _nodePlayerAvatar
		var r := _ccs.getRootNode()
		_imgBoard = r.get_node("_imgBoard")
		_txtCoin = r.get_node("_imgBoard/_txtCoin")
		_txtRemainTime = r.get_node("_imgBoard/_imgTimer/_txtRemainTime")
		_imgUserBubble = r.get_node("_imgBoard/_imgUserBubble")
		_txtNumUser = r.get_node("_imgBoard/_imgUserBubble/_txtNumUser")
		_nodePlayerAvatar = r.get_node("_imgBoard/_nodePlayerAvatar")
		CCZOrder.setLocalZOrder(_imgBoard, 1)  # setLocalZOrder(1): above the gacha spine / board
		_initSpineGacha()
		_gachaBoard = MegalotGachaBoard.new(r.get_node("_gachaBoard"))
		_gachaBoard.setVisible(false)
	if spine == null:
		var s := SpineUtils.createFromAtlas(Res.spine_Megalot)
		if s:
			spine = s
			spineSkin = s  # takeHit / disappear act on it
			add_child(s)
			move_child(s, _ccs.get_index())  # under the board
			s.animation_completed.connect(_onSpineCompleted)


## _spineGacha: a TextureRect placeholder in the layout -> the gacha spine at its centre (0, 100) Cocos
func _initSpineGacha() -> void:
	var holder: Control = _ccs.getRootNode().get_node("_spineGacha")
	holder.self_modulate.a = 0
	var s := SpineUtils.createFromAtlas(Res.spine_MegalotGacha)
	if s:
		_spineGacha = s
		_spineGacha.name = "spine"
		holder.add_child(s)
		s.position = holder.size * 0.5
		s.get_animation_state().set_animation("animation", true, 0)
		s.get_animation_state().set_time_scale(0)
	holder.visible = false


func _visualNode() -> Node2D:
	return spine if spine else spriteFish


## setPath (Fish.js:478-480) puts it on the orbit point of its moved time; appear blocks the move right after, so the
## whole intro plays there (not where the node was before: (0, 0), the corner of the board)
func setup(fish_data: Dictionary, room_scale: float, current_time: float) -> void:
	super(fish_data, room_scale, current_time)
	_viewPos = RoomScene.instance.toView(mover.pos) if RoomScene.instance else mover.pos
	position = _viewPos


## SpineFish defaults: the jelly boss scale (initScaleFactor) — the meta has them
func appear() -> void:
	super()  # Fish.appear: visible, the buff outline
	blockMove = true
	RoomModule.getInstance().requestMegalotBossInfo()
	z_index = getBaseZIndex()
	setReward(0)
	_imgBoard.modulate.a = 0
	_imgUserBubble.visible = true
	_imgUserBubble.modulate.a = 0
	_startPlayerAvatarTick()
	if spine:
		spine.get_animation_state().set_animation("intro", false, 0)
	else:
		_onIntroDone()


## getLocalZOrderByFishType(MEGALOT) = 48: over every plain fish, under the one on target (49)
func getBaseZIndex() -> int:
	return 1


func _onSpineCompleted(_s, _state, entry) -> void:
	var anim = entry.get_animation() if entry else null
	if anim == null or anim.get_name() == "intro":
		_onIntroDone()


func _onIntroDone() -> void:
	if spine:
		spine.get_animation_state().set_animation("idle", true, 0)
	_imgUserBubble.create_tween().tween_property(_imgUserBubble, "modulate:a", 1.0, 0.2)
	_imgBoard.create_tween().tween_property(_imgBoard, "modulate:a", 1.0, 0.5)
	blockMove = false


func disappear(action: bool, onDone: Callable = Callable()) -> void:
	_stopPlayerAvatarTick()
	_stopRemainTimeCountdown()
	_imgBoard.create_tween().tween_property(_imgBoard, "modulate:a", 0.0, 0.5)
	_imgUserBubble.create_tween().tween_property(_imgUserBubble, "modulate:a", 0.0, 0.5)
	_leaveFishManager()
	if spine == null:
		super(action, onDone)
		return
	isDead = true
	mover.isDead = true
	hordeId = -1
	if not action:
		return
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 1.0)  # the whole boss (spines + boards) fades
	t.tween_callback(func():
		isMovingDone = true
		if onDone.is_valid():
			onDone.call())


func _leaveFishManager() -> void:
	if RoomScene.instance:
		RoomScene.instance.fishManager.removeFish(self)


## the jelly boss always faces right: the turn of the board only; it holds still during the intro
func updateView(current_time: float, to_view: Callable) -> void:
	if not blockMove:
		_viewPos = to_view.call(mover.getSmoothPose(current_time)[0])
	position = _viewPos
	scale = Vector2.ONE * _scale
	rotation_degrees = RoomScene.instance.myRotation if RoomScene.instance else 0


func _syncBody() -> void:
	body.setRotation(RoomScene.instance.myRotation if RoomScene.instance else 0)
	if not blockMove:
		body.setPosition(mover.pos)


## takeHit: only my bullets tint it
func takeHit(userId: int = -1) -> void:
	if userId != RoomModule.getInstance().myUserId:
		return
	super(userId)


func getTotalGold() -> float:
	return _totalGold


# ──────────────────────── Server info ────────────────────────

## onUpdateGold(MegalottBossInfo): board, "+N" users (at least the random avatars shown), my avatar, countdown
func onUpdateGold(info: Dictionary) -> void:
	if info.is_empty():
		return
	_info = info
	var totalGold: float = info.get("totalGold", 0)
	_totalGold = totalGold
	_imgBoard.visible = totalGold > 0
	var totalUser := maxi(int(info.get("totalUser", 0)), _getRandomAvatars().size())
	_txtNumUser.text = "+" + MeowUtils.formatNumber(totalUser, 7, true)
	var myGoldNew := 0.0
	var me := RoomModule.getInstance().myUserId
	for u in info.get("users", []):
		if int(u.get("userID", 0)) == me:
			myGoldNew = u.get("gold", 0)
			break
	if myGoldNew > 0:
		var hadMeAvatar := _mePlayerAvatar != null
		_ensureMePlayerAvatar()
		if hadMeAvatar and myGoldNew > _myGold:
			_playMeGoldGainAnim()
	_myGold = myGoldNew
	startRemainTimeCountdown(float(info.get("remainTime", 0)) * 0.001)


## onGacha(info, winnerId, callback): hide the boss, fly to the screen centre, gacha spine, then the slot machine
func onGacha(info: Dictionary, winnerId: int, callback: Callable) -> void:
	isDead = true
	blockMove = true
	z_index = RoomScene.Z_GAME_MEGALOT  # setLocalZOrder(1000) in imageInGame: over the game, under the boards
	_imgBoard.visible = false
	_imgUserBubble.visible = false
	spriteFish.visible = false
	if spine:
		spine.visible = false
	var users: Array = info.get("users", [])
	var center := position
	if RoomScene.instance:
		center = RoomScene.instance.imageInGame.size * 0.5  # cc.winSize * 0.5 in imageInGame (the fish layer)
	_leaveFishManager()  # no path / collision any more: the gacha moves it
	var t := create_tween()
	t.tween_property(self, "position", center, 0.25)
	t.tween_callback(func():
		if _spineGacha:
			_spineGacha.get_parent().visible = true
			_spineGacha.get_animation_state().set_time_scale(1)
			_spineGacha.get_animation_state().set_animation("animation", false, 0))
	t.tween_interval(0.5)
	t.tween_callback(func():
		_gachaBoard.setVisible(true)
		_gachaBoard.setGold(info.get("totalGold", 0))
		_gachaBoard.buildAvatars(users, winnerId)
		_gachaBoard.runGachaAnim(winnerId, func():
			if callback.is_valid():
				callback.call()
			disappear(true, queue_free)))


func getGachaBoard() -> MegalotGachaBoard:
	return _gachaBoard


# ──────────────────────── BoardGoldBehavior ────────────────────────

## setReward(reward, ignoreAnim): the board counts up to a bigger reward in 30 frames, else it is set
func setReward(reward: float, ignoreAnim: bool = false) -> void:
	var dt := reward - _desGold
	if ignoreAnim or isDead or dt <= 0:
		_gold = reward
		_desGold = reward
		_countingGold = false
		setRewardString(reward)
		return
	animEarnGold(dt)
	_desGold = reward
	_unit = roundf((_desGold - _gold) / ANIM_EARN_GOLD_DURATION)
	_countingGold = true


## animEarnGold: "+gold" over the board (getPosAnimGold: the board top; the boss is already upright)
func animEarnGold(amount: float) -> void:
	var top := Vector2(0, -_imgBoard.position.y)  # board top, Cocos y up in the boss
	InteractAni.createEffectReceivedGold(self, amount, top)


func setRewardString(reward: float) -> void:
	_txtCoin.setString(TXT_GOLD.replace("{value}", MeowUtils.formatNumber(reward, 13, true)))


func highlightGold() -> void:
	_txtCoin.pivot_offset = _txtCoin.size * 0.5
	var t := _txtCoin.create_tween()
	t.tween_property(_txtCoin, "scale", Vector2.ONE * 1.15, 0.15)
	t.tween_property(_txtCoin, "scale", Vector2.ONE * 1.2, 0.15)
	t.tween_interval(0.5)
	t.tween_property(_txtCoin, "scale", Vector2.ONE, 0.3)


func _updateGold() -> void:
	_gold += _unit
	if _gold >= _desGold:
		_gold = _desGold
		setRewardString(_gold)
		highlightGold()
		_countingGold = false
		return
	setRewardString(_gold)


func _process(dt: float) -> void:
	super(dt)
	if _countingGold:
		_updateGold()  # schedule(updateGold): every frame
	if _addTick >= 0:
		_addTick += dt
		if _addTick >= PLAYER_AVATAR_ADD_TICK:
			_addTick -= PLAYER_AVATAR_ADD_TICK
			_tickAddAvatar()
	if _swapTick >= 0:
		_swapTick += dt
		if _swapTick >= PLAYER_AVATAR_SWAP_TICK:
			_swapTick -= PLAYER_AVATAR_SWAP_TICK
			_tickSwapAvatar()
	if _remainTick >= 0:
		_remainTick += dt
		if _remainTick >= 1.0:
			_remainTick -= 1.0
			_tickRemainTime()


# ──────────────────────── MegalotPlayerAvatarBehavior ────────────────────────

func _startPlayerAvatarTick() -> void:
	_stopPlayerAvatarTick()
	_resetPlayerAvatarState()
	_addTick = 0
	_swapTick = 0


func _stopPlayerAvatarTick() -> void:
	_addTick = -1
	_swapTick = -1


func _resetPlayerAvatarState() -> void:
	for c in _nodePlayerAvatar.get_children():
		c.queue_free()
		_nodePlayerAvatar.remove_child(c)
	_mePlayerAvatar = null
	_mePlayerAvatarBaseScale = 1
	_myGold = 0


func _getRandomAvatars() -> Array:
	return _nodePlayerAvatar.get_children().filter(func(c): return c != _mePlayerAvatar)


func _maxRandoms() -> int:
	return PLAYER_AVATAR_MAX - 1 if _mePlayerAvatar else PLAYER_AVATAR_MAX


func _tickAddAvatar() -> void:
	var randoms := _getRandomAvatars()
	if randoms.size() < _maxRandoms():
		_addPlayerAvatar(randoms.size())
		_repositionMePlayerAvatar()
		return
	_addTick = -1  # full: the swap tick does the rest


func _tickSwapAvatar() -> void:
	var randoms := _getRandomAvatars()
	if randoms.size() < _maxRandoms() or randoms.is_empty():
		return
	for i in _pickRandomIndices(randoms.size(), 1 + randi() % 2):
		_swapPlayerAvatar(randoms[i])


## the slots go right to left (x = -i * spacing), a later slot over the earlier ones (zOrder i + 1)
func _placeAvatar(a: Avatar, index: int) -> void:
	a.position = Vector2(-index * PLAYER_AVATAR_SPACING, 0)
	CCZOrder.setLocalZOrder(a, index + 1)


func _ensureMePlayerAvatar() -> void:
	if _mePlayerAvatar and _mePlayerAvatar.get_parent() == _nodePlayerAvatar:
		return
	var randoms := _getRandomAvatars()
	var meIndex := mini(randoms.size(), PLAYER_AVATAR_MAX - 1)
	var meX := -meIndex * PLAYER_AVATAR_SPACING
	if randoms.size() >= PLAYER_AVATAR_MAX:
		for c in _nodePlayerAvatar.get_children():
			if absf(c.position.x - meX) < 0.5:
				_nodePlayerAvatar.remove_child(c)
				c.queue_free()
				break
	var my := LobbyModule.getInstance().getMyUserInfo()
	var a := Avatar.create(str(my.get("avatar", "")), Avatar.AVATAR_TYPE_CIRCLE, AVATAR_BORDER_MINE)
	a.adaptWithSize(PLAYER_AVATAR_SIZE, PLAYER_AVATAR_SIZE)
	a.setUserID(RoomModule.getInstance().myUserId, true)
	_placeAvatar(a, meIndex)
	CCZOrder.addChild(_nodePlayerAvatar, a, CCZOrder.getLocalZOrder(a))
	_mePlayerAvatar = a
	_mePlayerAvatarBaseScale = a.scale.x


func _repositionMePlayerAvatar() -> void:
	if _mePlayerAvatar:
		_placeAvatar(_mePlayerAvatar, mini(_getRandomAvatars().size(), PLAYER_AVATAR_MAX - 1))


## my gold grows: a scale pulse + a gold tint of the border
func _playMeGoldGainAnim() -> void:
	var a := _mePlayerAvatar
	if a == null:
		return
	var base := _mePlayerAvatarBaseScale
	a.scale = Vector2.ONE * base
	var t := a.create_tween()
	t.tween_property(a, "scale", Vector2.ONE * base * 1.2, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(a, "scale", Vector2.ONE * base, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if a.border:
		a.border.modulate = Color.WHITE
		var tb := a.border.create_tween()
		tb.tween_property(a.border, "modulate", Color8(255, 230, 100), 0.10)
		tb.tween_property(a.border, "modulate", Color.WHITE, 0.25)


## a random avatar url not shown yet: storage urls, then custom_2_1..30
func _pickUniqueRandomAvatarUrl(shown: Array) -> String:
	var used := {}
	var myUrl := str(LobbyModule.getInstance().getMyUserInfo().get("avatar", ""))
	if myUrl != "":
		used[myUrl] = true
	for c in shown:
		if c is Avatar and c.getUrl() != "":
			used[c.getUrl()] = true
	return _pickUnused(used)


## storage urls not used yet, then custom_2_1..30 not used yet, then any storage url
static func _pickUnused(used: Dictionary) -> String:
	var pool := AvatarModule.getInstance().getListStorageAvatar().filter(func(u): return not used.has(u))
	if not pool.is_empty():
		return pool[randi() % pool.size()]
	var candidates := []
	for k in range(1, 31):
		if not used.has("custom_2_%d" % k):
			candidates.append("custom_2_%d" % k)
	if not candidates.is_empty():
		return candidates[randi() % candidates.size()]
	return AvatarModule.getInstance().getRandomAvatarFromStorage()


func _addPlayerAvatar(index: int) -> void:
	var a := Avatar.create("", Avatar.AVATAR_TYPE_CIRCLE)
	a.adaptWithSize(PLAYER_AVATAR_SIZE, PLAYER_AVATAR_SIZE)
	_placeAvatar(a, index)
	a.setUserID(-1, false)
	a.updateAvatar(_pickUniqueRandomAvatarUrl(_nodePlayerAvatar.get_children()))
	a.modulate.a = 0
	a.create_tween().tween_property(a, "modulate:a", 1.0, 0.2)
	CCZOrder.addChild(_nodePlayerAvatar, a, CCZOrder.getLocalZOrder(a))


func _swapPlayerAvatar(a: Avatar) -> void:
	a.updateAvatar(_pickUniqueRandomAvatarUrl(_nodePlayerAvatar.get_children()))


static func _pickRandomIndices(total: int, n: int) -> Array:
	var pool := range(total)
	var out := []
	for k in mini(n, total):
		out.append(pool.pop_at(randi() % pool.size()))
	return out


# ──────────────────────── MegalotRemainTimeBehavior ────────────────────────

## startRemainTimeCountdown(seconds): starts or syncs the countdown from the server info (57ca58ec1f): later calls
## only update the remain time, no second schedule; red blink from <= 5 s, a pulse every second
func startRemainTimeCountdown(remainTime: float) -> void:
	_remainTime = maxi(0, floori(remainTime))
	_refreshRemainTimeText()
	if _remainTime <= 0:
		_stopRemainTimeCountdown()
		return
	if _remainTime <= REMAIN_TIME_WARNING_THRESHOLD:
		if not _remainTimeWarning:
			_enableRemainTimeWarning()
	if _remainTimeStarted:
		return
	_remainTimeStarted = true
	_remainTick = 0


func _stopRemainTimeCountdown() -> void:
	_remainTick = -1
	_remainTimeStarted = false
	for t in [_blinkTween, _pulseTween]:
		if t and t.is_valid():
			t.kill()
	_txtRemainTime.modulate = Color.WHITE
	_txtRemainTime.scale = Vector2.ONE
	_remainTimeWarning = false


func _tickRemainTime() -> void:
	_remainTime = maxi(0, _remainTime - 1)
	_refreshRemainTimeText()
	if _remainTime <= REMAIN_TIME_WARNING_THRESHOLD and _remainTime > 0:
		if not _remainTimeWarning:
			_enableRemainTimeWarning()
		_pulseRemainTime()
	if _remainTime <= 0:
		_stopRemainTimeCountdown()


func getRemainTimeText() -> String:
	return _txtRemainTime.text


func _refreshRemainTimeText() -> void:
	_txtRemainTime.text = "%02d:%02d" % [_remainTime / 60, _remainTime % 60]


func _enableRemainTimeWarning() -> void:
	_remainTimeWarning = true
	_txtRemainTime.modulate = REMAIN_TIME_WARNING_COLOR
	_blinkTween = _txtRemainTime.create_tween().set_loops()
	_blinkTween.tween_property(_txtRemainTime, "modulate:a", 80 / 255.0, 0.25)
	_blinkTween.tween_property(_txtRemainTime, "modulate:a", 1.0, 0.25)


func _pulseRemainTime() -> void:
	if _pulseTween and _pulseTween.is_valid():
		_pulseTween.kill()
	_txtRemainTime.pivot_offset = _txtRemainTime.size * 0.5
	_pulseTween = _txtRemainTime.create_tween()
	_pulseTween.tween_property(_txtRemainTime, "scale", Vector2.ONE * 1.2, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pulseTween.tween_property(_txtRemainTime, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## MegalotGachaBoard — src/game/room/logic/fish/megalot-boss/MegalotGachaBoard.js (layout _ccs.MegalotGachaBoard):
## the slot machine of the jelly boss. 20..40 square avatars (the users of the boss, mine in the middle, the winner
## always in, random pictures to fill) scroll right to left for 4 s (easeOutQuart, 3 extra cycles) and stop with
## the winner in the centre, which pops (scaleUpDown), then the callback runs 0.7 s later.
## Drives the layout node of MegalotBoss (_gachaBoard) from a child Node (the JS update / actions).
## (no _lockAvatarUrl: the Godot Avatar does not follow AVATAR_UPDATE events, so the winner url cannot be reset mid-anim)
class_name MegalotGachaBoard
extends Node

const TXT_GOLD := "<font outline=#0D2E57,3 size=52 color=#FFC92C> {value} </font><img id=gold_icon src=#common_small_gold.png scale=0.9>"
const AVATAR_SIZE := 80.0
const AVATAR_SPACING := 95.0
const MIN_AVATARS := 20
const MAX_AVATARS := 40
const CYCLE_TIME := 4.0
const START_DELAY := 0.5
const EXTRA_SPIN_CYCLES := 3

var root: Control
var _pnlAvatar: Control
var _nodePlayerAvatar: Control
var _txtCoin: HtmlText
var _avatars: Array = []  # Avatar, in scroll order
var _buildOrder: Array = []
var _meAvatar: Avatar = null
var _winnerId := 0
var _gachaCallback := Callable()
var _itemWidth := 0.0
var _accumX := 0.0
var _elapsedTime := 0.0
var _startX := 0.0
var _totalDistance := 0.0
var _running := false
var _seq: Tween = null


func _init(layout: Control) -> void:
	name = "MegalotGachaBoard"
	root = layout
	_pnlAvatar = _find(layout, "_pnlAvatar")
	# TouchEnable (the Cocos Studio panel default) only clips the avatar strip: it ate the room taps in the middle of
	# the screen for the whole gacha
	if _pnlAvatar:
		(_pnlAvatar as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nodePlayerAvatar = _find(layout, "_nodePlayerAvatar")
	_txtCoin = _find(layout, "_txtCoin")
	layout.add_child(self)


static func _find(n: Node, nodeName: String) -> Node:
	return n.find_child(nodeName, true, false)


func setVisible(v: bool) -> void:
	root.visible = v


func setGold(reward: float) -> void:
	if _txtCoin:
		_txtCoin.setString(TXT_GOLD.replace("{value}", MeowUtils.formatNumber(reward, 13, true)))


func _myId() -> int:
	return RoomModule.getInstance().myUserId


func _createAvatar(border: String = "") -> Avatar:
	var a := Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, border)
	a.adaptWithSize(AVATAR_SIZE, AVATAR_SIZE)
	return a


## buildAvatars(users, winnerId): fresh row centred in the panel, me moved to the centre slot
func buildAvatars(users: Array, winnerId: int) -> void:
	_resetGacha()
	_nodePlayerAvatar.position.x = _pnlAvatar.size.x * 0.5
	var capped := _capUsersForGacha(users, winnerId)
	var n := capped.size()
	var centerIdx := n / 2
	var me := _myId()
	var meIdx := -1
	for i in n:
		if int(capped[i].get("userID", -1)) == me:
			meIdx = i
			break
	if meIdx >= 0 and meIdx != centerIdx:
		var meUser = capped.pop_at(meIdx)
		capped.insert(centerIdx, meUser)
	for i in n:
		var user: Dictionary = capped[i]
		var userId := int(user.get("userID", -1))
		if userId <= 0:
			userId = -1
		var isMe := userId > 0 and userId == me and _meAvatar == null
		var a := _createAvatar("#MegalotAvatarMineSquare.png" if isMe else "")
		a.setUserID(userId, not isMe)
		if isMe:
			a.updateAvatar(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")))
			_meAvatar = a
		elif userId < 0:
			a.updateAvatar(_pickUniqueRandomAvatarUrl())
		else:
			# the cached url (AvatarModule asks the server when missing) — winner and the others
			var url := AvatarModule.getInstance().checkAndSendAvatarReq(userId)
			if url.length() >= 4:
				a.updateAvatar(url)
		a.position = Vector2((i - centerIdx) * AVATAR_SPACING, 0)
		_avatars.append(a)
		_nodePlayerAvatar.add_child(a)
	_buildOrder = _avatars.duplicate()


func _resetGacha() -> void:
	_running = false
	if _seq and _seq.is_valid():
		_seq.kill()
	for a in _avatars:
		a.queue_free()
	_avatars = []
	_buildOrder = []
	_meAvatar = null
	_winnerId = 0
	_gachaCallback = Callable()
	_itemWidth = 0
	_accumX = 0
	_elapsedTime = 0
	_startX = 0
	_totalDistance = 0


func _pickUniqueRandomAvatarUrl() -> String:
	var used := {}
	for a in _avatars:
		if a.getUrl() != "":
			used[a.getUrl()] = true
	var my := str(LobbyModule.getInstance().getMyUserInfo().get("avatar", ""))
	if my != "":
		used[my] = true
	return Megalot._pickUnused(used)


## _capUsersForGacha: dedupe by id, the winner always in, trim to 40 keeping me + the winner, pad to 20
func _capUsersForGacha(users: Array, winnerId: int) -> Array:
	var seen := {}
	var result := []
	for u in users:
		if u == null:
			continue
		var id := int(u.get("userID", -1))
		if id > 0:
			if seen.has(id):
				continue
			seen[id] = true
		result.append(u)
	if winnerId > 0 and not seen.has(winnerId):
		result.push_front({"userID": winnerId})
		seen[winnerId] = true
	if result.size() > MAX_AVATARS:
		var keep := []
		var rest := []
		var me := _myId()
		for u in result:
			var id := int(u.get("userID", -1))
			if (winnerId > 0 and id == winnerId) or id == me:
				keep.append(u)
			else:
				rest.append(u)
		result = (keep + rest).slice(0, MAX_AVATARS)
	while result.size() < MIN_AVATARS:
		result.append({"userID": -1})
	return result


## runGachaAnim(winnerId, callback): the scroll distance lands the winner on the centre slot
func runGachaAnim(winnerId: int, callback: Callable) -> void:
	var winner := _findAvatarByUserId(winnerId)
	if winner == null or _avatars.size() < 2:
		if callback.is_valid():
			callback.call()
		return
	_running = false
	if _seq and _seq.is_valid():
		_seq.kill()
	_winnerId = winnerId
	_gachaCallback = callback
	_itemWidth = AVATAR_SPACING
	_accumX = 0
	_elapsedTime = 0
	_startX = _nodePlayerAvatar.position.x
	var nodeStart: Avatar = _avatars[_avatars.size() / 2]
	var cycleWidth := _itemWidth * _avatars.size()
	_totalDistance = cycleWidth * EXTRA_SPIN_CYCLES
	if winner.position.x < nodeStart.position.x:
		_totalDistance += cycleWidth + winner.position.x - nodeStart.position.x
	elif winner.position.x > nodeStart.position.x:
		_totalDistance += winner.position.x - nodeStart.position.x
	_seq = create_tween()
	_seq.tween_interval(START_DELAY)
	_seq.tween_callback(func(): _running = true)


func isRunning() -> bool:
	return _running


func _process(dt: float) -> void:
	if not _running:
		return
	_elapsedTime += dt
	var t := minf(_elapsedTime / CYCLE_TIME, 1.0)
	var ease := 1.0 - pow(1.0 - t, 4)
	var newX := _startX - _totalDistance * ease
	_accumX += absf(newX - _nodePlayerAvatar.position.x)
	_nodePlayerAvatar.position.x = newX
	# the avatar that left at the left goes after the last one
	while _accumX >= _itemWidth:
		_accumX -= _itemWidth
		var first: Avatar = _avatars[0]
		first.position.x = _avatars[-1].position.x + _itemWidth
		_avatars.append(_avatars.pop_front())
	if _elapsedTime >= CYCLE_TIME:
		_running = false
		_accumX = 0
		_elapsedTime = 0
		_showGachaResult()


## the build order turned so the winner sits on the centre slot, container back to the panel centre
func _restoreBuildLayout() -> void:
	var n := _buildOrder.size()
	if n < 1:
		return
	var centerIdx := n / 2
	var winner := _findAvatarByUserId(_winnerId)
	var winnerBuildIdx := _buildOrder.find(winner) if winner else -1
	if winnerBuildIdx < 0:
		winnerBuildIdx = centerIdx
	var shift := winnerBuildIdx - centerIdx
	var rebuilt := []
	for i in n:
		rebuilt.append(_buildOrder[posmod(i + shift, n)])
	_avatars = rebuilt
	_nodePlayerAvatar.position.x = _pnlAvatar.size.x * 0.5
	for i in n:
		_avatars[i].position.x = (i - centerIdx) * AVATAR_SPACING


func _findAvatarByUserId(userId: int) -> Avatar:
	if _meAvatar and userId > 0 and userId == _myId():
		return _meAvatar
	for a in _avatars:
		if a.getUserID() == userId:
			return a
	return null


func getCenterAvatar() -> Avatar:
	return _avatars[_avatars.size() / 2] if not _avatars.is_empty() else null


func _showGachaResult() -> void:
	_restoreBuildLayout()
	var winner := _findAvatarByUserId(_winnerId)
	if winner:
		# AnimationUtils.scaleUpDown(winner, 0.5, null, 0, 1.5)
		var s := winner.scale
		var tw := winner.create_tween()
		tw.tween_property(winner, "scale", s * 1.5, 0.25)
		tw.tween_property(winner, "scale", s, 0.25)
	var cb := _gachaCallback
	_seq = create_tween()
	_seq.tween_interval(0.7)
	_seq.tween_callback(func():
		if cb.is_valid():
			cb.call())

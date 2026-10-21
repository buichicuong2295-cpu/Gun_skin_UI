## BotModule — src/game/bot-freemode/BotModule.js: one client bot sitting in a free seat of my freemode room. It
## plays through the same room handlers as real players, with packets made up on the client: join (INGAME_JOIN_ZONE),
## change gun, open fire at a random fish (a tracker one with TRACKER), catch (FIRE response: the fish's hit rate
## chance, gold = power x prize), x2 exp / tracker / speed up, chat emo, send a rose / ring / heart, leave. The server
## is only told how many bots there are (BOT_NUM) and when a bot sends me an item (INGAME_BOT_SEND_ITEM).
class_name BotModule
extends Node

const MAX_SEND_ITEM_COUNT := 1

var _userInRoom: Dictionary = {}
var _isLive := false
var _timeToNextAction := 0.0
var _currentGunPower := 0
var _actionHandlers: Dictionary = {}
var currentAction: BotAction = null
var _skillItem: Dictionary = {}  # itemId -> remaining seconds
var _stunTime := 0.0
var _isInWave := false
var _equipments: Array = []  # ItemSetOther (the VIP HUD)
var _enabledItems: Array = BotConstants.ITEMS_SKILL
var _timeToConsiderUseItem = null
var _targetFish: Fish = null
var _actionWeights: Dictionary = {}
var _totalWeight := 100.0
var sendItemCount := 0


## userId: negative; userName / avatar: shown on the interact popup and the boards
func _init(userId: int, userName: String, avatar: String) -> void:
	name = "bot%d" % -userId
	var u := {"zoneId": 0, "userId": userId, "userName": userName, "gunId": 0, "gunPower": 1,
		"gold": float(RoomModule.getInstance().getRandomGoldForBot()), "level": _getRandomLevel(), "avatar": avatar,
		"snsName": "", "country": 0, "regeneratesCount": randi_range(0, 10), "guildId": -1, "guildBadge": -1,
		"guildName": "", "vipBitmap": 0, "skillType": 0, "gunMode": 0, "botId": userId}
	if randf() < BotConstants.P_HAS_VIP:
		u["vipBitmap"] = randi_range(1, 7)
	_userInRoom = u
	_resetActionWeight()


func _getRandomLevel() -> int:
	var myLevel := int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))
	return int(maxf(myLevel + BotConstants.random(50, 100), BotConstants.random(150, 300)))


func getUserId() -> int:
	return _userInRoom["userId"]


func getUserInfo() -> Dictionary:
	return _userInRoom


func getGold() -> float:
	return _userInRoom["gold"]


func isLive() -> bool:
	return _isLive


func goLive() -> void:
	joinRoom()


func turnOff() -> void:
	if not _isLive:
		return
	_isLive = false
	leaveRoom()


func removeMyself() -> void:
	turnOff()
	BotFreemodeManager.getInstance().removeBot(getUserId())


func sendReaction() -> void:
	var room := RoomScene.instance
	if room:
		room.receiveChatEmo(getUserId(), int(BotConstants.random(1, 15)))


func _getGoldBonus(reward: float) -> float:
	var I := ItemConstants.ITEM_ID
	var k := 0.0
	if _skillItem.has(I.BUFF_25):
		k = 0.25
	elif _skillItem.has(I.BUFF_50):
		k = 0.5
	elif _skillItem.has(I.BUFF_100):
		k = 1.0
	return roundf(reward * k)


func _getGoldSpentOpenFire(gunPower: int) -> float:
	return gunPower * 2.0 if _skillItem.has(ItemConstants.ITEM_ID.SPEED_UP) else float(gunPower)


func _getExpCoefficient() -> float:
	return 2.0 if _skillItem.has(ItemConstants.ITEM_ID.X2EXP) else 1.0


## onCatchFish(fish, bulletPower, isToad): the made-up FIRE response (the gold toad only drops coins)
func onCatchFish(fish: Fish, bulletPower: float, isToad: bool) -> void:
	var prize := fish.getPrize()
	var reward: float
	var amountDead: int
	if isToad:
		reward = roundf(bulletPower * BotConstants.random(0.9, 1.1, true))
		amountDead = 0
	else:
		reward = bulletPower * prize
		amountDead = 1
	var goldBonus := _getGoldBonus(reward)
	reward += goldBonus
	_userInRoom["gold"] += reward
	var res := {"userId": getUserId(), "hordeId": fish.hordeId, "amountDead": amountDead, "reward": reward,
		"exp": reward * _getExpCoefficient(), "gold": _userInRoom["gold"], "goldBonus": goldBonus, "prize": prize,
		"hitRate": fish.getHitRate(), "jackpotReward": 0, "lionHordeId": 0, "bonusPercent": 0}
	get_tree().create_timer(0.01).timeout.connect(func():
		RoomModule.getInstance().callDelegates(&"onResponseFire", res))


func _checkEnoughGoldToShot() -> bool:
	return getGold() >= _getGoldSpentOpenFire(_currentGunPower)


## joinRoom: a random free seat (INGAME_JOIN_ZONE), the VIP HUD, a gun; it plays 1.5 s later
func joinRoom() -> void:
	var room := RoomScene.instance
	if room == null:
		return
	var seat = room.getFreeSeat()
	if seat != null:
		_userInRoom["seat"] = seat
		var cmd := RoomPackets.CmdReceiveIngameJoinZone.new()
		cmd.result = RoomModule.RETURN_CODE_SUCCESS
		cmd.newUser = _userInRoom
		RoomModule.getInstance().callDelegates(&"onJoinZone", cmd)
		var hudId := _getHudIdForVip()
		if hudId:
			_equipments.append(hudId)
			room.equipments(getUserId(), [hudId])
	changeGun()
	get_tree().create_timer(1.5).timeout.connect(func(): _isLive = true)


func _getHudIdForVip() -> int:
	var b: int = _userInRoom["vipBitmap"]
	if b <= 0:
		return 0
	var pools := []
	var I := ItemConstants.ITEM_ID
	if b & VipConstants.BITMAP_GOLD:
		pools.append(I.VIP_GOLD_HUD)
	if b & VipConstants.BITMAP_DIAMOND:
		pools.append(I.VIP_DIAMOND_HUD)
	if b & VipConstants.BITMAP_PLATINUM:
		pools.append(I.VIP_PLATINUM_HUD)
	return pools.pick_random() if not pools.is_empty() else 0


## getItemSet (ItemSetOther): the item ids the bot wears
func getEquipments() -> Array:
	return _equipments


func shotFish() -> void:
	if not _checkEnoughGoldToShot():
		changeGun()
		return
	if _hasFishInRoom():
		if not _isInWave:
			_isInWave = true
			_onNewWave()
		var shot := _getShotTarget()
		if not shot.is_empty() and shot["target"] != null:
			_openFire(shot["target"], shot["hordeId"])
	elif _isInWave:
		_isInWave = false
		if randf() < BotConstants.P_CHAT_EMO_ON_END_WAVE:
			setActionWeight(BotConstants.ACTION_CHAT_EMO, 0.9)


func onReceiveNewHordes() -> void:
	pass


func _onNewWave() -> void:
	setActionWeight(BotConstants.ACTION_CHAT_EMO, 0)
	_timeToConsiderUseItem = BotConstants.random(5, 15)


func _considerUseItem() -> void:
	if BotConstants.SUPER_BOT_ENABLED or randf() < BotConstants.P_USE_ITEM_SKILL:
		if BotConstants.SUPER_BOT_ENABLED:
			for id in _enabledItems:
				_activateItem(id)
			return
		_activateItem(_enabledItems[int(BotConstants.random(0, _enabledItems.size() - 1))])


func _hasFishInRoom() -> bool:
	return RoomScene.instance != null and not RoomScene.instance.fishManager.liveFish.is_empty()


## {target (board point), hordeId}, or {} without a fish
func _getShotTarget() -> Dictionary:
	var room := RoomScene.instance
	if room == null:
		return {}
	if _needToSelectNewTarget():
		_targetFish = room.getRandomFish(_skillItem.has(ItemConstants.ITEM_ID.TRACKER))
	if _targetFish == null:
		return {}
	return {"target": room.getTargetPositionByFish(_targetFish), "hordeId": _targetFish.hordeId}


func _needToSelectNewTarget() -> bool:
	if not is_instance_valid(_targetFish):
		_targetFish = null
		return true
	var room := RoomScene.instance
	if room == null:
		return false
	if _targetFish.isDead or room.getTargetPositionByFish(_targetFish) == null:
		return true
	return not room.checkFishInRect(_targetFish)


## the made-up OPEN_FIRE (the hordeId only with the tracker)
func _openFire(target: Vector2, hordeId: int) -> void:
	_userInRoom["gold"] -= _getGoldSpentOpenFire(_currentGunPower)
	var cmd := RoomPackets.CmdReceiveIngameOpenFire.new()
	cmd.userId = getUserId()
	cmd.gunPower = _currentGunPower
	cmd.bulletId = -1
	cmd.gold = getGold()
	cmd.target = target
	cmd.hordeId = hordeId if _skillItem.has(ItemConstants.ITEM_ID.TRACKER) else -1
	cmd.exp = int(_currentGunPower * _getExpCoefficient())
	RoomModule.getInstance().callDelegates(&"onOpenFire", cmd)


## changeGun: one of the 3 biggest guns the bot can pay; none -> out of gold
func changeGun() -> void:
	var gunPower := RoomModule.getInstance().getRandomGunPowerForBot(getGold())
	if gunPower <= 0:
		onOutOfGold()
		return
	if _currentGunPower == gunPower:
		return
	_currentGunPower = gunPower
	var cmd := RoomPackets.CmdReceiveIngameChangeGun.new()
	cmd.gunPower = gunPower
	cmd.userId = getUserId()
	RoomModule.getInstance().callDelegates(&"onUserChangeGun", cmd)


func leaveRoom() -> void:
	var cmd := RoomPackets.CmdReceiveIngameLeaveZone.new()
	cmd.type = 2  # LEAVE_MSG_TO_USERS
	cmd.userId = getUserId()
	cmd.userName = _userInRoom["userName"]
	cmd.avatar = _userInRoom["avatar"]
	RoomModule.getInstance().callDelegates(&"onLeaveZone", cmd)


func _getNextAction() -> BotAction:
	var id := _getRandomActionId()
	if not _actionHandlers.has(id):
		_actionHandlers[id] = BotAction.new(self, id)
	var a: BotAction = _actionHandlers[id]
	a.reset()
	return a


func _updateAction(dt: float) -> void:
	_timeToNextAction -= dt
	if _timeToNextAction < 0:
		if currentAction:
			currentAction.finishAction()
		currentAction = _getNextAction()
		_timeToNextAction = currentAction.getActionDuration()
	if currentAction:
		currentAction.runThisAction(dt)


func updateBehavior(dt: float) -> void:
	if not _isLive:
		return
	if _stunTime > 0:
		_stunTime -= dt
	if _stunTime > 0:
		return
	_updateSkill(dt)
	_updateAction(dt)


func _updateSkill(dt: float) -> void:
	if _timeToConsiderUseItem != null:
		if _timeToConsiderUseItem > 0:
			_timeToConsiderUseItem -= dt
		else:
			_considerUseItem()
			_timeToConsiderUseItem = null
	for id in _skillItem.keys():
		_skillItem[id] -= dt
		if _skillItem[id] < 0:
			_deactivateItem(id)
			_skillItem.erase(id)


func _activateItem(itemId: int) -> void:
	var I := ItemConstants.ITEM_ID
	var usingBuff := _skillItem.has(I.BUFF_25) or _skillItem.has(I.BUFF_50) or _skillItem.has(I.BUFF_100)
	if itemId == I.SPEED_UP and usingBuff:
		return
	if itemId in [I.BUFF_25, I.BUFF_50, I.BUFF_100] and _skillItem.has(I.SPEED_UP):
		return
	if _skillItem.has(itemId):
		return
	if RoomScene.instance:
		RoomScene.instance.activeItem(getUserId(), itemId)
	var item := LobbyModule.getInstance().getInventoryItem(itemId)
	if not item.is_empty():
		_skillItem[itemId] = float(item.get("time", 0))


func _deactivateItem(itemId: int) -> void:
	if RoomScene.instance:
		RoomScene.instance.deactiveItem(getUserId(), itemId)


## a weighted pick, in the JS key order (the action ids ascending)
func _getRandomActionId() -> int:
	var r := BotConstants.random(0, _totalWeight, true)
	if TutorialData.getInstance().inTutorial():
		_actionWeights[BotConstants.ACTION_LEAVE_ROOM] = 0.0
	var sum := 0.0
	var ids := _actionWeights.keys()
	ids.sort()
	for id in ids:
		sum += _actionWeights[id]
		if r <= sum:
			return id
	return -1


## setActionWeight(actionId, percent 0..1): 1 = only this one, 0 = back to the defaults
func setActionWeight(actionId: int, percent: float) -> void:
	if percent > 1 or percent < 0:
		return
	if percent == 1:
		_actionWeights = {actionId: 100.0}
		_totalWeight = 100
	elif percent == 0:
		_resetActionWeight()
	else:
		var old: float = _actionWeights.get(actionId, 0.0)
		var others := _totalWeight - old
		var w := others * percent / (1 - percent)
		_actionWeights[actionId] = w
		_totalWeight = others + w


func _resetActionWeight() -> void:
	_actionWeights = BotConstants.DEFAULT_WEIGHTS.duplicate()
	_totalWeight = 100


func _forceAction(actionId: int, delay = null) -> void:
	setActionWeight(actionId, 1)
	_timeToNextAction = delay if delay != null else BotConstants.random(0, 2, true)


func onNewUserJoinRoom() -> void:
	_forceAction(BotConstants.ACTION_LEAVE_ROOM)


## onReceiveInteractItem(itemId): I sent it an item: its gold, its stun
func onReceiveInteractItem(itemId: int) -> void:
	var item := LobbyModule.getInstance().getGameItem(itemId)
	addGold(float(item.get("goldReceivedByChannel", 0)))
	_stunTime += float(item.get("stunSecond", 0))


func getStunToSecond() -> float:
	return SystemModule.getInstance().getTimeServer() / 1000.0 + _stunTime


func addGold(gold: float) -> float:
	_userInRoom["gold"] += gold
	return _userInRoom["gold"]


func isUsingItem(itemId: int) -> bool:
	return _skillItem.has(itemId)


## brick / shrimp paste / cash bounce off a bot with a tracker or speed up
func isBlockedFromReceivingItem(itemId: int) -> bool:
	var I := ItemConstants.ITEM_ID
	if not itemId in [I.SHIT, I.BRICK, I.CASH]:
		return false
	return _skillItem.has(I.TRACKER) or _skillItem.has(I.SPEED_UP)


## onOutOfGold: send a flower then leave, or just leave
func onOutOfGold() -> void:
	if sendItemCount < MAX_SEND_ITEM_COUNT and randf() < BotConstants.P_SEND_ITEM_ON_OUT_OF_GOLD:
		_forceAction(BotConstants.ACTION_SEND_ITEM, 0.0)
	else:
		_forceAction(BotConstants.ACTION_LEAVE_ROOM)


## sendItemInteract: to me (through the server, INGAME_BOT_SEND_ITEM) or to the other bot (made-up USE_ITEM)
func sendItemInteract() -> void:
	var itemId: int = BotConstants.ITEMS_INTERACT.pick_random()
	var other := BotFreemodeManager.getInstance().getOtherBot(getUserId())
	if other == null:
		RoomModule.getInstance().sendBotSendItemRequest(itemId, 1, getUserId())
	else:
		var goldSend := float(LobbyModule.getInstance().getGameItem(itemId).get("goldReceivedByChannel", 0))
		_sendUseItem(other.getUserId(), other.getGold() + goldSend, itemId)
	sendItemCount += 1


## the server answered my bot item request: the item flies from the bot to me
func sendItemInteractToUser(itemId: int, _amount: int, userMoney: float) -> void:
	_sendUseItem(RoomModule.getInstance().myUserId, userMoney, itemId)


func _sendUseItem(toUserId: int, toMoney: float, itemId: int) -> void:
	var cmd := RoomPackets.CmdReceiveIngameUseItem.new()
	cmd.result = 1  # RETURN_CODE.INGAME.USE_ITEM.SUCCESS
	cmd.userId = getUserId()
	cmd.money = getGold()
	cmd.toUserId = toUserId
	cmd.toMoney = toMoney
	cmd.itemId = itemId
	cmd.stunToSecond = 0
	cmd.itemAmount = 1
	RoomModule.getInstance().cmdReceiveIngameUseItem(cmd)

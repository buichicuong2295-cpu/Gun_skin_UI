## BotFreemodeManager — src/game/bot-freemode/BotManager.js: the client bots of my freemode room (at most 2).
## RoomScene asks every 30 s (GAME_FUNCTION.USE_BOT_CLIENT) and adds one when I am alone: a random name / avatar
## comes from the server (PROFILE_AVATAR for user -1, AvatarModule -> addBotInfo). A real player joining makes the
## bots leave; bot bullets catch by chance on the client (onBulletBotCollision).
class_name BotFreemodeManager
extends RefCounted

static var _inst: BotFreemodeManager = null

var availableBotId := 1
var _bots: Array[BotModule] = []


static func getInstance() -> BotFreemodeManager:
	if _inst == null:
		_inst = BotFreemodeManager.new()
	return _inst


static func isEnabled() -> bool:
	return SystemModule.isOn("USE_BOT_CLIENT")


func hasBot() -> bool:
	return not _bots.is_empty()


func getBots() -> Array[BotModule]:
	return _bots


## onBulletBotCollision(hordeId, bulletPower, botId): a bot bullet hit a fish: caught with the fish's hit rate
## chance (the gold toad always drops coins); only the bot-catchable fish
func onBulletBotCollision(hordeId: int, bulletPower: float, botId: int) -> void:
	var room := RoomScene.instance
	if not hasBot() or room == null:
		return
	var fish := room.fishManager.getFishByHordeId(hordeId)
	var bot := getBotById(botId)
	if fish == null or bot == null:
		return
	var t := fish.type
	if not BotConstants.SUPER_BOT_ENABLED and not BotConstants.CATCHABLE.has(t):
		return
	if BotConstants.fishesCanNotCatch.has(t):
		return
	if t != RoomConstants.FishType.FISH_COC:
		var hitRate := fish.getHitRate()
		if hitRate > 0 and randf() < 1.0 / hitRate:
			bot.onCatchFish(fish, bulletPower, false)
	else:
		bot.onCatchFish(fish, bulletPower, true)


func getBotById(botId: int) -> BotModule:
	for b in _bots:
		if is_instance_valid(b) and b.getUserId() == botId:
			return b
	return null


## a random other bot, or null
func getOtherBot(botId: int) -> BotModule:
	var others := _bots.filter(func(b): return is_instance_valid(b) and b.getUserId() != botId)
	return others.pick_random() if not others.is_empty() else null


## the first bot always, a second one half of the time
func checkAddBotToFreeMode() -> void:
	if _bots.size() >= BotConstants.MAX_BOT_COUNT:
		return
	if _bots.is_empty() or randf() < BotConstants.P_ADD_2ND_BOT:
		AvatarModule.getInstance().sendGetAvatar(-1)


func addBotImmediately() -> void:
	if _bots.size() >= BotConstants.MAX_BOT_NUM:
		return
	AvatarModule.getInstance().sendGetAvatar(-1)


## checkAddBotForTut (RoomScene._checkTutorial): in the tutorial MAX_BOT_NUM bots come, 0.5 s then 1 s apart
## (setTimeout; tutBotRequests counts the timers that fired)
var tutBotRequests := 0


func checkAddBotForTut() -> void:
	if not TutorialData.getInstance().inTutorial():
		return
	var tree := Engine.get_main_loop() as SceneTree
	var delay := 0.5
	for i in BotConstants.MAX_BOT_NUM:
		tree.create_timer(delay).timeout.connect(func():
			tutBotRequests += 1
			addBotImmediately())
		delay += 1.0


func onReceiveNewHordes() -> void:
	for b in _bots:
		b.onReceiveNewHordes()


func removeBot(botId: int) -> void:
	for i in _bots.size():
		var b := _bots[i]
		if is_instance_valid(b) and b.getUserId() == botId:
			_bots.remove_at(i)
			b.turnOff()
			b.queue_free()
			onChangeNumBot()
			return


func removeAllBot() -> void:
	var had := not _bots.is_empty()
	while not _bots.is_empty():
		var b: BotModule = _bots.pop_front()
		if is_instance_valid(b):
			b.turnOff()
			b.queue_free()
	if had:
		onChangeNumBot()


## the room is gone: forget the bots without the leave packets
func clear() -> void:
	_bots.clear()


func onNewUserJoinRoom() -> void:
	for b in _bots:
		b.onNewUserJoinRoom()


func updateBotAction(dt: float) -> void:
	for b in _bots.duplicate():
		if is_instance_valid(b):
			b.updateBehavior(dt)


func onReceiveInteractItem(botId: int, itemId: int) -> void:
	var b := getBotById(botId)
	if b:
		b.onReceiveInteractItem(itemId)


## INGAME_BOT_SEND_ITEM: the server took the bot's item for me
func onReceiveBotSendItemResponse(botId: int, itemId: int, amount: int, userMoney: float) -> void:
	var b := getBotById(botId)
	if b:
		b.sendItemInteractToUser(itemId, amount, userMoney)


## addBotInfo(userName, avatar) (the server's random player): a new bot joins my room
func addBotInfo(userName: String, avatar: String) -> void:
	var room := RoomScene.instance
	# a bot avatar may come after leaving / relogin: no zone gun list yet (INGAME_ZONE_INFO_NEW) = no half-made bot
	if room == null or not RoomModule.getInstance().hasGunChannel() or _bots.size() > BotConstants.MAX_BOT_COUNT:
		return
	var botId := -availableBotId
	availableBotId += 1
	var bot := BotModule.new(botId, userName, avatar)
	room.add_child(bot)
	_bots.append(bot)
	bot.goLive()
	onChangeNumBot()


func onChangeNumBot() -> void:
	RoomModule.getInstance().sendNumBot(_bots.size())

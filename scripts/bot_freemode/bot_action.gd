## BotAction — src/game/bot-freemode/BotAction.js: one step of a bot's behaviour. runThisAction waits _delay, then
## runs _handleAction every _interval, _repeat times (-1 = until the action's duration is over).
class_name BotAction
extends RefCounted

var actionId := -1
var _bot: BotModule
var _repeat := 1
var _delay := 0.0
var _interval := 0.0
var _lastTime := 0.0
var _duration := 5.0


func _init(bot: BotModule, id: int = -1) -> void:
	_bot = bot
	actionId = id
	reset()


func reset() -> void:
	_lastTime = 0
	_repeat = 1
	_delay = 0
	_interval = 0
	_duration = 5
	match actionId:
		BotConstants.ACTION_IDLE:
			_duration = BotConstants.random(1, 4, true)
		BotConstants.ACTION_CHANGE_GUN:
			_delay = 0.5
			_duration = 1.3
		BotConstants.ACTION_FISH_SHOOT:
			_repeat = -1
			var shotContinuous := randf() < BotConstants.P_CONTINUOUS_SHOOTING or _bot.isUsingItem(ItemConstants.ITEM_ID.TRACKER)
			if shotContinuous:
				_interval = BotConstants.random(0.222, 0.3, true)
				_duration = BotConstants.random(3, 15)
			else:
				_interval = BotConstants.random(0.4, 0.7, true)
				_duration = BotConstants.random(0.5, 3, true)
		BotConstants.ACTION_LEAVE_ROOM:
			_delay = BotConstants.random(0, 3)
			_duration = 1
		BotConstants.ACTION_CHAT_EMO:
			_delay = BotConstants.random(0, 2, true)
			_duration = 0.5
		BotConstants.ACTION_SEND_ITEM:
			_delay = BotConstants.random(1, 2, true)
			_duration = 2


func runThisAction(dt: float) -> void:
	if _delay > 0:
		_delay -= dt
		return
	if _repeat == 0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _lastTime >= _interval:
		_lastTime = now
		_handleAction()
		_repeat -= 1


func _handleAction() -> void:
	match actionId:
		BotConstants.ACTION_CHANGE_GUN: _bot.changeGun()
		BotConstants.ACTION_FISH_SHOOT: _bot.shotFish()
		BotConstants.ACTION_LEAVE_ROOM: _bot.removeMyself()
		BotConstants.ACTION_CHAT_EMO: _bot.sendReaction()
		BotConstants.ACTION_SEND_ITEM: _bot.sendItemInteract()


## the action time in seconds
func getActionDuration() -> float:
	return _duration + _delay


func finishAction() -> void:
	if actionId == BotConstants.ACTION_CHAT_EMO or actionId == BotConstants.ACTION_SEND_ITEM:
		_bot.setActionWeight(actionId, 0)

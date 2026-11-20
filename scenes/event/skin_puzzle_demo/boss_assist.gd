extends Node

const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const CHANCE := 0.60

var _rng := RandomNumberGenerator.new()
var _room_id := 0
var _attempted := {}
var grants := 0


func _ready() -> void:
	RoomModule.getInstance().addDelegate(self)


func _exit_tree() -> void:
	RoomModule.getInstance().removeDelegate(self)


func onResponseFire(result: Dictionary) -> void:
	if not OS.is_debug_build() or GC.SERVER_ID != GC.SERVER_SANDBOX or result.get("amountDead", -1) != 0:
		return
	var room := RoomScene.instance
	if not is_instance_valid(room) or room.myUserId <= 0 or result.get("userId", 0) != room.myUserId:
		return
	var tracker := room._skinPuzzleIcon
	if not is_instance_valid(tracker) or TutorialData.getInstance().inTutorial():
		return
	var room_id := room.get_instance_id()
	if room_id != _room_id:
		_room_id = room_id
		_attempted.clear()
	var horde_id := int(result.get("hordeId", -1))
	if horde_id < 0 or _attempted.has(horde_id):
		return
	var boss := room.fishManager.getFishByHordeId(horde_id)
	if not is_instance_valid(boss) or Progress.boss_reward(boss.type) == 0:
		return
	_attempted[horde_id] = true
	if _rng.randf() >= CHANCE:
		return
	tracker.call("record_boss_catch", boss.type, room.skin_pearl_event_id(horde_id, true), true)
	grants += 1
	NotificationLayer.getInstance().notifyBot("Hỗ trợ test +%d Ngọc Trai Đen" % Progress.boss_reward(boss.type))
	print("[BossAssist] Sandbox prototype hunt credit granted")

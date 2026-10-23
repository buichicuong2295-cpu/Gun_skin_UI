## Leaving a room with a live client bot: the bot's leave (removeAllBot on exit) gives no "X vừa rời phòng" card. The
## JS notify layer went with the room scene; ours is the game's, so the cards showed in the lobby after leaving.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_room_leave_notify.gd
extends Node


func run() -> int:
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	var rm := RoomModule.getInstance()
	rm.myUserId = 1
	rm.gunList = [{"gunID": 0, "gunPower": 10}, {"gunID": 1, "gunPower": 20}, {"gunID": 2, "gunPower": 50}]
	rm.curGunChannel = [{"gunPower": 10, "isActive": true}, {"gunPower": 20, "isActive": true}, {"gunPower": 50, "isActive": true}]
	SystemModule.GAME_FUNCTION["USE_BOT_CLIENT"] = true
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000, "gunPower": 10, "level": 12}]
	room.onZoneInfo(z)
	var av := AvatarModule.ProfileAvatarResponse.new()
	av.userId = -1
	av.userName = "Bot Một"
	av.avatar = ""
	AvatarModule.getInstance().onGetAvatarResponse(av)
	var bot := BotFreemodeManager.getInstance().getBotById(-1)
	bot.setActionWeight(BotConstants.ACTION_IDLE, 1)
	await get_tree().create_timer(2.0).timeout
	if not bot.isLive():
		print("FAIL bot live")
		return 1
	var nl := NotificationLayer.getInstance()
	await get_tree().process_frame
	var before := nl._queue.size() + nl._listItems.size()
	room.queue_free()
	await get_tree().create_timer(0.3).timeout
	var after := nl._queue.size() + nl._listItems.size()
	var ok := after == before
	print(("PASS " if ok else "FAIL ") + "no leave card for the bots once the room goes (%d -> %d)" % [before, after])
	return 0 if ok else 1

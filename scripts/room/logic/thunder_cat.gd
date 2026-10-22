## ThunderCat — src/game/room/logic/fish/ThunderCat.js: the thunder cat boss. When caught it stays where it is; the
## server's THUNDER_CAT_SKILL (INGAME_SKILL active) makes it play "catch" (time scale 0.7), shake the table, stun
## every fish (shock: still + fast animation) and — when I caught it — send the list of stunned fish
## (INGAME_THUNDER_CAT_SKILL). 0.8 s later it flies to the winner's cannon (the catch callback) or fades.
class_name ThunderCat
extends Fish

var callback := Callable()
var playedAnimShock := false
var catchFishes: Array = []


func setCallback(cb: Callable) -> void:
	callback = cb


func _spine() -> SpineSprite:
	return spineSkin as SpineSprite


func playAnimShock(userId: int) -> void:
	if playedAnimShock:
		return
	blockMove = true
	canTargeting = false
	playedAnimShock = true
	var room := RoomScene.instance
	catchFishes = room.fishManager.getListFishIdForShock() if room else []
	var sp := _spine()
	if sp:
		sp.get_animation_state().set_time_scale(0.7)
		sp.get_animation_state().set_animation("catch", false, 0)
	var t := create_tween()
	t.tween_interval(0.8)
	t.tween_callback(func():  # JS order: the callback (performEffectCatch, which skips a dead fish) first, then isDead
		if callback.is_valid():
			var cb := callback
			callback = Callable()
			cb.call()
		else:
			var f := create_tween()
			f.tween_property(self, "modulate:a", 0.0, 0.25)
			f.tween_callback(queue_free)
		isDead = true
		isMovingDone = true
		if sp:
			sp.get_animation_state().set_animation("idle", true, 0))
	doEffectShake()
	Sound.playSoundEffect(SoundEffects.shock)
	if room:
		room.playEffectShockAllFish()
	if userId == RoomModule.getInstance().myUserId:
		RoomModule.getInstance().cmdSendThunderCatFishAffected(catchFishes)


## createHorizontalShake(3, 0.1, 0.035, 10) twice on the table background
func doEffectShake() -> void:
	var room := RoomScene.instance
	if room == null:
		return
	var bgr := room.imageBgr
	var base := bgr.position
	var t := bgr.create_tween()
	for i in 6:
		t.tween_property(bgr, "position:x", base.x + 10, 0.035)
		t.tween_property(bgr, "position:x", base.x, 0.035)
		t.tween_property(bgr, "position:x", base.x - 10, 0.035)
		t.tween_property(bgr, "position:x", base.x, 0.035)
		t.tween_interval(0.1)

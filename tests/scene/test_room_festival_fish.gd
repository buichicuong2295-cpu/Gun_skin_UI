## FestivalFish (Event16) basket mode offline (71e3c1c8be): the bubble holds the basket standing still (no spin / swap),
## no bubble once today's baskets are all received (EVENT16_BASKET_CHANGED), the fruits again out of basket mode;
## the fish-lib preview never shows the bubble.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_festival_fish.gd [shot_dir]
extends Node

const F := Event16Constants.FRUIT_IDS
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var net := Event16NetworkHandler.getInstance()
	var data := Event16Data.getInstance()
	data.clearLogin()
	var basket := ItemConstants.ITEM_ID.EVENT16_FRUIT_BASKET
	net.onEvent16Info({"endTime": Time.get_unix_time_from_system() + 3600, "tokenPrice": 1000, "tokenUnit": 1,
		"exchanges": [], "ingameDrops": [{"gunValue": 100, "fruitIds": [F[0], basket]}], "basketToday": 2,
		"basketLimit": 5})
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 500000, "avatar": "", "level": 30}
	var rm := RoomModule.getInstance()
	rm.myUserId = 1
	rm.gunList = [{"gunID": 0, "gunPower": 100}, {"gunID": 1, "gunPower": 1000}]
	rm.curGunChannel = [{"gunPower": 100, "isActive": true}, {"gunPower": 1000, "isActive": true}]
	var room := RoomScene.new()
	add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 500000, "gunPower": 100, "level": 30}]
	room.onZoneInfo(z)
	room.myGun.changeGun(0)
	await get_tree().create_timer(0.3).timeout
	var orbit: int = OrbitConfig.orbitList.keys()[0]
	var n := OrbitConfig.getOrbitById(orbit).size()
	room.addFishToWave({"hordeId": 702, "fishId": RoomConstants.FishType.FESTIVAL_FISH, "orbitId": orbit,
		"appearSecond": -n / 60.0 * 0.5,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}})
	await get_tree().create_timer(1.3).timeout
	var ff: Fish = room.fishManager.getFishByHordeId(702)
	_check("basket mode: the basket in the bubble", ff != null and ff._imgBubble.visible and ff._fruitPool == [basket]
		and ff._isBasketPool() and ff._imgFruit.visible and ff._imgFruit.texture != null)
	await get_tree().create_timer(1.2).timeout
	_check("basket stands still (no spin / swap)", ff._fruitPool == [basket] and ff._imgFruit.visible
		and is_equal_approx(ff._imgFruit.rotation_degrees, 0.0) and ff._imgFruit.scale == Vector2.ONE)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("festival_fish_basket.png"))
	# today's baskets all received: no bubble (EVENT16_BASKET_CHANGED refreshes the fish)
	data.setBasketProgress(5, 5)
	EventBus.dispatchCustomEvent(CustomEvent.EVENT16_BASKET_CHANGED)
	_check("basket limit reached: no bubble", ff._fruitPool.is_empty() and not ff._imgBubble.visible
		and not ff._imgFruit.visible)
	# out of basket mode: the fruits of my gun again
	data.setBasketProgress(0, 0)
	EventBus.dispatchCustomEvent(CustomEvent.EVENT16_BASKET_CHANGED)
	_check("fruit mode: the fruits + bubble back", ff._imgBubble.visible and ff._fruitPool == [F[0], basket]
		and not ff._isBasketPool())
	# the fish-lib preview: no bubble
	var review := Fish.new()
	add_child(review)
	review.setUpForReview(RoomConstants.FishType.FESTIVAL_FISH)
	_check("review fish: no bubble", review._isReview and (review._imgBubble == null or not review._imgBubble.visible))
	review.setFruitByGunPower(100)
	_check("review fish: still no bubble after a gun change",
		review._imgBubble == null or not review._imgBubble.visible)
	review.queue_free()
	room.queue_free()
	data.clearLogin()
	return _fail

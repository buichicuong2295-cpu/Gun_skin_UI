## NotificationLayer offline: cards drop in one after the other (at most 3), each kind lays out its picture /
## message, they go back to the pool after their life time; notifyBot in the middle.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_notification_layer.gd [shot_dir]
extends Node

const ID := ItemConstants.ITEM_ID
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.3, 0.5)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var nl := NotificationLayer.getInstance()
	await get_tree().process_frame
	_check("layer in the tree", nl.is_inside_tree() and nl.size.x > 0)
	nl.notify("Plain message")
	nl.notifyJoinRoom("Player With A Long Name", "")
	nl.notifyItemCollected(ID.FREEZE, 3)
	nl.notifyPersonalRecordComplete(1, 2)
	_check("queued one by one", nl.getQueueSize() >= 3)
	# a card drops every ~1 s and lives ~2.5 s: three on screen around 2.3 s
	await get_tree().create_timer(2.3).timeout
	var items := nl.getShowingItems()
	_check("three cards at most", items.size() == 3)
	_check("newest on top", items.size() == 3 and items[0].position.y < items[1].position.y and items[1].position.y < items[2].position.y)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("notification_cards.png"))
	await get_tree().create_timer(1.0).timeout
	items = nl.getShowingItems()
	var rec := items[0]
	_check("record card: rich text + medal", rec._messageRichText != null and rec._leftSprite is PersonalRecordIcon)
	var col := items[1]
	_check("item card: left picture + wrapped message", col.getType() == NotificationItem.TYPE_ONE_IMAGE and col._leftSprite != null \
		and col._message.position.x > col._leftImage.position.x + col._leftImage.size.x)
	nl.notifyBot("Bot message in the middle")
	await get_tree().create_timer(0.5).timeout
	_check("bot message", nl.getBotItem().visible and nl.getBotItem().modulate.a > 0.5)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("notification_layer.png"))
	await get_tree().create_timer(4.0).timeout
	_check("all gone back to the pool", nl.getShowingItems().is_empty() and nl._pool.size() >= 3)
	nl.notify("Reused")
	await get_tree().create_timer(0.3).timeout
	_check("pooled card reused", nl.getShowingItems().size() == 1 and nl._pool.size() >= 2)
	# a counted fish caught: the dragon palace quest card (MapSagaModule.onFishCaught -> notifyMapSagaProgress)
	var module := MapSagaModule.getInstance()
	module.reset()
	var dragon := module.getMapData(RoomConstants.ROOM_TYPE.DRAGON_PALACE)
	var c := MapSagaCondition.new()
	c.setCondition(MapSagaConstants.CONDITION.CATCH_DRAGON)
	c.setCurrentValue(1)
	c.setUnlockValue(5)
	c.setUnlockCurrency(MapSagaCondition.UnlockCurrency.new())  # the server always sends one
	dragon.setConditions([c])
	await get_tree().create_timer(3.0).timeout
	module.onFishCaught(RoomConstants.FishType.DRAGON)
	await get_tree().create_timer(0.6).timeout
	var cards := nl.getShowingItems()
	_check("map saga progress card", c.getCurrentValue() == 2 and cards.size() == 1 and cards[0]._leftSprite is MapSagaQuestMilestone)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("notification_map_saga.png"))
	module.reset()
	return _fail

## NotificationLayer — ported from src/libs/meow/mvc/view/notify/NotificationLayer.js + src/game/system/ui/NotificationLayer.js
## The notification cards that drop in from the top centre of the screen (at most 3, newest on top, the older ones
## pushed down with a little bounce), each staying its life time; plus the "bot" message in the middle (notifyBot).
## One layer for the whole game on a CanvasLayer above the scenes (RootScene._addNotifyLayer, ZORDER.NOTIFY).
##   JS: game.getNotificationLayer().notifyJoinRoom(name, avatar)  ->  GD: NotificationLayer.getInstance().notifyJoinRoom(name, avatar)
class_name NotificationLayer
extends Control

const CANVAS_LAYER := 90
const POOL_MAX := 15  # notificationItemPool._max

static var _inst: NotificationLayer = null

var _listItems: Array[NotificationItem] = []  # showing, newest first
var _queue: Array[NotificationItem] = []  # waiting to drop in
var _isShowingItem := false
var _pool: Array[NotificationItem] = []
var _botItem: NotificationItem = null

var _maxItems := 3  # RootScene: setMaxNotification(3)
var _itemMargin := 15.0
var _topMargin := 50.0
var _vy := 700.0  # NotificationLayer.ctor: setVy(700)
var _deltaYFallDown := 15.0  # cheat()
var _deltaScaleY := 0.1


static func getInstance() -> NotificationLayer:
	if not is_instance_valid(_inst):
		var tree := Engine.get_main_loop() as SceneTree
		var canvas := CanvasLayer.new()
		canvas.name = "NotificationCanvas"
		canvas.layer = CANVAS_LAYER
		_inst = NotificationLayer.new()
		canvas.add_child(_inst)
		if tree:
			tree.root.add_child.call_deferred(canvas)
	return _inst


## game.getNotificationLayer(): the layer if it exists (no creation)
static func get_() -> NotificationLayer:
	return _inst if is_instance_valid(_inst) else null


func _init() -> void:
	name = "NotificationLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for it in _pool:
			if is_instance_valid(it):
				it.free()
		_pool.clear()
		if _inst == self:
			_inst = null


func _winSize() -> Vector2:
	if size.x > 0 and size.y > 0:
		return size
	return GameUtils.getWinSize(self)


func setMaxNotification(v: int) -> void:
	_maxItems = v


func setMarginItem(v: float) -> void:
	_itemMargin = v


func setTopMargin(v: float) -> void:
	_topMargin = v


func setVy(v: float) -> void:
	_vy = v


# ──────────────────────── items / pool ────────────────────────

## createDefaultItem: 445 x 100, message 22, names 20, margin 15, 2 s
func createDefaultItem() -> NotificationItem:
	var item := NotificationItem.new("system_toast_bg.png")
	item.setContentSize(NotificationItem.DEFAULT_SIZE)
	var font := Utility.getDefaultFont()
	item.setMessageFontName(font)
	item.setMessageFontSize(22)
	item.setNameFontSize(20)
	item.setNameFontName(font)
	item.setMargin(15)
	item.setLifeTime(2)
	return item


## notificationItemPool.get
func getItem() -> NotificationItem:
	var item: NotificationItem = _pool.pop_back() if not _pool.is_empty() else null
	if item == null:
		item = createDefaultItem()
	else:
		item.resetFontSize()
		item.setLifeTime(2)
	if item.get_parent():
		item.get_parent().remove_child(item)
	item.reset()
	return item


## notificationItemPool.put
func _putItem(item: NotificationItem) -> void:
	if not is_instance_valid(item):
		return
	_killTween(item)
	if item.get_parent():
		item.get_parent().remove_child(item)
	if _pool.size() >= POOL_MAX:
		item.queue_free()
		return
	_pool.append(item)


## each card has a move tween (drop in / pushed down) and a life tween (wait, fade out, back to the pool)
func _killTween(item: Node, key: StringName = &"") -> void:
	for k in ([key] if key != &"" else [&"_move", &"_life"]):
		if not item.has_meta(k):
			continue
		var t = item.get_meta(k)
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
		item.remove_meta(k)


func _setTween(item: Node, t: Tween, key: StringName = &"_move") -> void:
	_killTween(item, key)
	item.set_meta(key, t)


## the item's centre (its pivot)
func _setCentre(item: Control, c: Vector2) -> void:
	item.position = c - item.size * 0.5


func _centre(item: Control) -> Vector2:
	return item.position + item.size * 0.5


## addItem: queued, hidden, shown one after the other
func addItem(item: NotificationItem) -> void:
	if not is_instance_valid(item):
		return
	if item.get_parent():
		item.get_parent().remove_child(item)
	add_child(item)
	item.visible = false
	_queue.append(item)
	set_process(true)


func _process(_dt: float) -> void:
	if _queue.is_empty():
		set_process(false)
		return
	if not _isShowingItem:
		var item: NotificationItem = _queue.pop_front()
		_showItem(item)


## showItem: drop in from above the top edge, push the others down, bounce (squash), wait, fade out
func _showItem(item: NotificationItem) -> void:
	if not is_instance_valid(item):
		return
	item.visible = true
	item.fixMessageSize()
	_isShowingItem = true
	_listItems.push_front(item)
	_trimListNotify()
	item.modulate.a = 0.0
	item.scale = Vector2.ONE
	var x := _winSize().x * 0.5
	var y := -item.size.y * 0.5  # Godot y, down
	_setCentre(item, Vector2(x, y))
	var h := item.size.y
	var dt := _deltaYFallDown
	var t := item.create_tween()
	_setTween(item, t)
	var total := 0.0
	# moveToQueue
	var dy := _topMargin - _itemMargin
	var d := dy / _vy
	y += dy
	t.tween_property(item, "position:y", y - h * 0.5, d)
	total += d
	# allmovedown: the older cards go down one slot (overshoot, back up)
	t.tween_callback(_moveOthersDown)
	# movedown (squash in the last quarter)
	dy = h + _itemMargin + dt
	d = dy / _vy
	y += dy
	t.tween_property(item, "position:y", y - h * 0.5, d)
	t.parallel().tween_property(item, "scale", Vector2(1, 1 - _deltaScaleY), d * 0.25).set_delay(d * 0.75)
	total += d
	# moveup
	dy = dt * 1.75
	d = dy / (_vy * 0.4)
	y -= dy
	t.tween_property(item, "position:y", y - h * 0.5, d)
	t.parallel().tween_property(item, "scale", Vector2(1, 1 + _deltaScaleY * 0.5), d)
	total += d
	# movedown2
	dy = dt * 0.75
	d = dy / (_vy * 0.3)
	y += dy
	t.tween_property(item, "position:y", y - h * 0.5, d)
	t.parallel().tween_property(item, "scale", Vector2.ONE, d)
	total += d
	# fade in, the moves, idle, fade out, gone
	var life := item.create_tween()
	_setTween(item, life, &"_life")
	life.tween_property(item, "modulate:a", 1.0, 0.15)
	life.tween_interval(maxf(0.0, total - 0.15) + item.getLifeTime())
	life.tween_property(item, "modulate:a", 0.0, 0.1)
	life.tween_callback(_removeItem.bind(item))
	get_tree().create_timer(total + 0.5).timeout.connect(func(): _isShowingItem = false)


func _moveOthersDown() -> void:
	for i in range(1, _listItems.size()):
		var it := _listItems[i]
		if not is_instance_valid(it):
			continue
		var dy := it.size.y + _itemMargin + _deltaYFallDown
		var y := it.position.y + dy
		var t := it.create_tween()
		_setTween(it, t)
		t.tween_property(it, "position:y", y, dy / _vy)
		t.tween_property(it, "position:y", y - _deltaYFallDown, _deltaYFallDown / _vy)


## removeLastItem: the item leaves the list and goes back to the pool
func _removeItem(item: NotificationItem) -> void:
	_listItems.erase(item)
	_putItem(item)


## trimListNotify: cards past the limit fade out
func _trimListNotify() -> void:
	for i in range(_maxItems, _listItems.size()):
		var it := _listItems[i]
		if not is_instance_valid(it):
			continue
		var t := it.create_tween()
		_setTween(it, t, &"_life")
		t.tween_property(it, "modulate:a", 0.0, 0.1)
		t.tween_callback(_removeItem.bind(it))


func getShowingItems() -> Array[NotificationItem]:
	return _listItems


func getQueueSize() -> int:
	return _queue.size()


# ──────────────────────── game notifications ────────────────────────

func notify(message: String) -> void:
	var item := getItem()
	item.setType(NotificationItem.TYPE_MESSAGE_ONLY)
	item.setMessage(message)
	addItem(item)


## notifyBot(message): one message in the middle (pops in, 1 s, fades out bigger)
func notifyBot(message: String) -> void:
	if _botItem == null or not is_instance_valid(_botItem):
		_addBotItem()
	_botItem.setMessage(message)
	_botItem.adjustSize()
	_setCentre(_botItem, _winSize() * 0.5)
	_botItem.visible = true
	_botItem.modulate.a = 0.0
	_botItem.scale = Vector2.ONE * 0.75
	var t := _botItem.create_tween()
	_setTween(_botItem, t)
	t.tween_property(_botItem, "modulate:a", 1.0, 0.1)
	t.parallel().tween_property(_botItem, "scale", Vector2.ONE * 1.1, 0.2)
	t.tween_property(_botItem, "scale", Vector2.ONE, 0.2)
	t.tween_interval(_botItem.getLifeTime())
	t.tween_property(_botItem, "modulate:a", 0.0, 0.2)
	t.parallel().tween_property(_botItem, "scale", Vector2.ONE * 1.1, 0.2)


## notifyBotWithHtmlText(message): notifyBot with the message as an HtmlText (<font color=...> tags)
func notifyBotWithHtmlText(message: String = "") -> void:
	notifyBot(message)
	_botItem.enableUseCustomHtmlText()


func _addBotItem() -> void:
	_botItem = NotificationItem.new("system_toast_bg.png")
	_botItem.name = "_botItem"
	_botItem.setContentSize(Vector2(360, 70))
	var font := Utility.getDefaultFont()
	_botItem.setMessageFontName(font)
	_botItem.setMessageFontSize(25)
	_botItem.setNameFontSize(20)
	_botItem.setNameFontName(font)
	_botItem.setMargin(15)
	_botItem.setLifeTime(1)
	_botItem.setType(NotificationItem.TYPE_MESSAGE_ONLY)
	_botItem.visible = false
	_botItem.z_index = 1
	add_child(_botItem)


func getBotItem() -> NotificationItem:
	return _botItem


func notifyWithOneSprite(message: String, sprite: Node, fontSize: int = 0) -> NotificationItem:
	var item := getItem()
	item.setType(NotificationItem.TYPE_ONE_IMAGE)
	item.setMessage(message)
	item.setLeftSprite(sprite)
	if fontSize > 0:
		item.setMessageFontSize(fontSize)
	else:
		item.autoAdjustFontSize()
	addItem(item)
	return item


## notifyWithOneSpriteAndRichText: the message has CustomRichText tags
func notifyWithOneSpriteAndRichText(message: String, sprite: Node, fontSize: int = 0) -> NotificationItem:
	var item := getItem()
	item.setType(NotificationItem.TYPE_ONE_IMAGE)
	item.setMessage(message)
	item.setLeftSprite(sprite)
	if fontSize > 0:
		item.setMessageFontSize(fontSize)
	else:
		item.autoAdjustFontSize()
	item.enableUseCustomRichText()
	addItem(item)
	return item


## addNotifyWithWidget(widget): the widget alone (as child "widget"); the caller sizes the item
func addNotifyWithWidget(widget: Node) -> NotificationItem:
	var item := getItem()
	item.setType(NotificationItem.TYPE_WIDGET)
	if widget.get_parent():
		widget.get_parent().remove_child(widget)
	widget.name = "widget"
	item.add_child(widget)
	addItem(item)
	return item


## notifyMapSagaProgress(mapId, condition): "Map saga: <map>" over the map's first quest row (MapSagaQuestMilestone)
func notifyMapSagaProgress(mapId: int, condition: MapSagaCondition) -> NotificationItem:
	var sprite := MapSagaQuestMilestone.create()
	sprite.setInfo(mapId, condition)
	sprite.scale = Vector2.ONE * 0.8
	var item := getItem()
	item.setType(NotificationItem.TYPE_ONE_IMAGE)
	item.setMessage(Localization.text("map_saga") + ": " + MapSagaUtils.getMapName(mapId))
	item.setOneSpriteCenter(sprite)
	addItem(item)
	return item


func notifyWithOneAvatar(message: String, avatar: String) -> NotificationItem:
	return notifyWithOneSprite(message, Avatar.create(avatar, Avatar.AVATAR_TYPE_SQUARE))


func notifyWithOneImage(message: String, imageName: String, borderName: String = "") -> NotificationItem:
	var item := getItem()
	item.setType(NotificationItem.TYPE_ONE_IMAGE)
	item.setMessage(message)
	item.setLeftImage(imageName)
	item.setLeftBorder(borderName)
	addItem(item)
	return item


## a JS number in a string: 5.0 -> "5" (the packets read amounts as doubles)
static func _numStr(n) -> String:
	if n is float and is_equal_approx(n, roundf(n)):
		return str(int(n))
	return str(n)


static func _inTutorial() -> bool:
	return TutorialData.getInstance().inTutorial()


func notifyJoinRoom(userName: String, avatar: String) -> void:
	var message := Localization.text("notice_user_join_room").replace("@name@", MeowUtils.sortenString(userName, 12))
	notifyWithOneAvatar(message, avatar)


func notifyLeaveRoom(userName: String, avatar: String) -> void:
	var message := Localization.text("notice_user_leave_room").replace("@name@", MeowUtils.sortenString(userName, 12))
	notifyWithOneAvatar(message, avatar)


func notifyFriendSendMeGift(userName: String, avatar: String, giftName: String, numGift) -> void:
	var message := Localization.text("txt_friend_send_you_gift").replace("@name@", MeowUtils.sortenString(userName, 12)) \
		.replace("@num@", _numStr(numGift)).replace("@gift@", giftName)
	notifyWithOneAvatar(message, avatar)


func notifyFriendSendFriendGift(fromAvatar: String, fromName: String, toName: String, giftName: String, numGift) -> void:
	var message := Localization.text("txt_friend_send_friend_gift") \
		.replace("@fromName@", MeowUtils.sortenString(fromName, 12)).replace("@toName@", MeowUtils.sortenString(toName, 12)) \
		.replace("@numGift@", _numStr(numGift)).replace("@giftName@", giftName)
	notifyWithOneAvatar(message, fromAvatar)


func notifyFriendThrowMeItem(userName: String, avatar: String, itemName: String) -> void:
	var message := Localization.text("txt_friend_throw_me_item").replace("@name@", MeowUtils.sortenString(userName, 12)) \
		.replace("@itemName@", itemName)
	notifyWithOneAvatar(message, avatar)


func notifyFriendThrowFriendItem(fromAvatar: String, fromName: String, toName: String, itemName: String) -> void:
	var message := Localization.text("txt_friend_throw_friend_item") \
		.replace("@fromName@", MeowUtils.sortenString(fromName, 12)).replace("@toName@", MeowUtils.sortenString(toName, 12)) \
		.replace("@itemName@", itemName)
	notifyWithOneAvatar(message, fromAvatar)


## notifyItemCollected(itemID, amount): the item icon in a square frame + "TXT_ITEM_COLLECTED"
func notifyItemCollected(itemID: int, itemAmount: float) -> void:
	var cfg := ItemsManager.getInstance().getItemConfig(itemID)
	var itemName: String = cfg.getName() if cfg else ""
	var message := Localization.text("TXT_ITEM_COLLECTED").replace("@itemName@", itemName) \
		.replace("@itemAmount@", MeowUtils.formatNumber(itemAmount, 13, true))
	var file := ItemUtils.getItemImage(itemID)
	if file == "":
		return
	var frameTex := ResMgr.getFrame("avatar_frame_square.png")
	var iconTex := ResMgr.getFrame(file)
	if frameTex == null or iconTex == null:
		return
	var frame := TextureRect.new()
	frame.texture = frameTex
	frame.size = frameTex.get_size()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = iconTex
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = frame.size - Vector2(10, 10)  # meow.cc.rescale(icon, w - 10, h - 10)
	icon.position = Vector2(5, 5)
	frame.add_child(icon)
	notifyWithOneSprite(message, frame)


## notifyAchievementComplete(achievement): its finished description with its sprite
func notifyAchievementComplete(achievementItem) -> void:
	if _inTutorial() or achievementItem == null:
		return
	var message := Localization.text("txt_room_notify_achievement_complete") \
		.replace("@achievement@", achievementItem.getFinishedDescription())
	var sprite: Node = achievementItem.getSprite() if achievementItem.has_method("getSprite") else null
	notifyWithOneSprite(message, sprite)


## notifyQuestComplete(quest): "room_notify_quest_complete" with the quest's sprite (Quest.getSprite: the icon on
## quest_n_icon_base.png); font 23 (MM / BR / SA 20, IN / RU 18), one less when the description is too long
func notifyQuestComplete(questObject) -> void:
	if _inTutorial() or questObject == null:
		return
	var message := Localization.text("room_notify_quest_complete").replace("@quest@", questObject.getDescription())
	var tooLong: bool = questObject.isTooLongDescription() if questObject.has_method("isTooLongDescription") else false
	var fontSize := 23
	var lang := GC.DEFAULT_LANGUAGE
	if lang == LangsConfig.MM or lang == LangsConfig.BR or lang == LangsConfig.SA:
		fontSize = 20
	elif lang == LangsConfig.IN or lang == LangsConfig.RU:
		fontSize = 18
	notifyWithOneSprite(message, questObject.getSprite(), fontSize - 1 if tooLong else fontSize)


## notifyEventActionAccumulateComplete(index, num, eventNameKey): "<event>: <action with the amount>" (rich text,
## font 19) with the action's icon (EventActionUtils.getSpriteNotify); Event23 / Event24 quest progress
func notifyEventActionAccumulateComplete(index: int, num: float, eventNameKey: String = "") -> void:
	if _inTutorial():
		return
	if eventNameKey == "":
		eventNameKey = "TXT_EVENT13"
	notifyWithOneSpriteAndRichText(EventActionUtils.getAccumulateMessage(index, num, eventNameKey),
		EventActionUtils.getSpriteNotify(index), 19)


## notifyStreakComplete(questInfo, currentStreak): a StreakNotifyItemWidget (the streak quest done + the streak
## count) alone, the item sized to it, no card background
func notifyStreakComplete(questInfo, currentStreak: int) -> void:
	if _inTutorial() or questInfo == null:
		return
	var widget := StreakNotifyItemWidget.create()
	widget.setInfo(questInfo, currentStreak)
	var item := addNotifyWithWidget(widget)
	item.setContentSize(widget.getContentSize())
	widget.position = (item.size - widget.size) * 0.5  # UIUtils.alignCenter (anchor 0.5)
	item.hideImgBg()


## TEXT_CONSTANT.RICH_TEXT.TXT_PERSONAL_RECORD_COMPLETE
const TXT_PERSONAL_RECORD_COMPLETE := "<stroke = 2;#000000><color = #FFFFFF>%s </color></stroke><stroke = 2;#000000><color = #FCCE00>%s</color></stroke>"


## notifyPersonalRecordComplete(id, level): the record medal (scale 0.65) + "Danh hiệu: <title>"
func notifyPersonalRecordComplete(id: int, level: int) -> void:
	var message := TXT_PERSONAL_RECORD_COMPLETE % [Localization.text("txt_personal_record") + ": ",
		PersonalRecordUtils.getRecordTitle(id, level)]
	var icon := PersonalRecordIcon.create()
	icon.setInfo(id, level)
	notifyWithOneSpriteAndRichText(message, icon, 22)
	icon.scale = Vector2.ONE * 0.65


## notifyPersonalRecord1stLogin(milestone data): a PersonalRecordMilestone row (scale 0.75), 445 x 189, 5 s
func notifyPersonalRecord1stLogin(milestoneData) -> void:
	var milestone := PersonalRecordMilestone.create()
	milestone.setInfo(milestoneData)
	milestone.setupForNotify()
	var item := addNotifyWithWidget(milestone)
	item.setContentSize(NotificationItem.PERSONAL_RECORD_SIZE)
	item.setLifeTime(5)
	milestone.position = item.size * 0.5
	milestone.scale = Vector2.ONE * 0.75

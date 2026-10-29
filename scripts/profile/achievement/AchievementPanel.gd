## AchievementPanel — ported from src/game/profile/achievement/view/AchievementPanel.js
## (layout Res.PROFILE_ACHIEVEMENT_PANEL_CCS): grand progress bar + chest (shakes when it can be claimed, hint of
## its gems while held), list of achievements (ScrollList over _listAchievement, sorted by progress, finished last),
## lock panel (unlock level / days) until achievements are unlocked.
## The node's origin is the layout's origin (panel centre is 15 px lower, like the JS widget).
## unlock: the lock opening animation (nothing calls it in the JS either). TODO(GĐ3): TW rich text of the unlock level.
class_name AchievementPanel
extends BaseNode

var _slots: Array = []  # AchievementItem
var _scroll: ScrollList = null
var _canClaimChest := false
var _isClaimingChest := false
var _chestTween: Tween = null


func _init() -> void:
	super()
	syncAllChild(Res.PROFILE_ACHIEVEMENT_PANEL_CCS)
	var list: Control = ui("_listAchievement")
	_scroll = ScrollList.new()
	_scroll.separation = 0
	_scroll.size = list.size
	_scroll.item_align = ScrollList.ItemAlign.CENTER
	list.add_child(_scroll)
	UIUtils.loadTexture(ui("_rewardIcon"), "common_diamond.png")
	(ui("_hintRewardBackground") as Control).scale = Vector2.ZERO
	InventoryItemUI._setText(ui("_hintProgress"), Localization.text("txt_achievement_hint"))
	InventoryItemUI._setText(ui("_txtUnlockAtLevel"), Localization.text("txt_unlock_at_level"))
	InventoryItemUI._setText(ui("_txtUnlockAfter"), Localization.text("txt_or_unlock_after"))
	var w: float = (ui("_panelMain") as Control).size.x
	InventoryItemUI._fitWidth(ui("_hintProgress"), w - 20)
	InventoryItemUI._fitWidth(ui("_txtUnlockAtLevel"), w - 60)
	InventoryItemUI._fitWidth(ui("_txtUnlockAfter"), w - 60)
	var chest: BaseButton = ui("_chest")
	chest.button_down.connect(_onChestDown)
	chest.button_up.connect(_hideHintReward)


func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.ACHIEVEMENT_UPDATE_INFO, func(_v): updatePanel())
	EventBus.addListenerToNode(self, CustomEvent.ACHIEVEMENT_CLAIM_GRAND_ACHIEVEMENT, claimChest)


func syncData() -> void:
	if AchievementData.getInstance().isEnable():
		updatePanel()
	else:
		checkUnlock()


func updatePanel() -> void:
	if not _scroll.is_inside_tree():
		updatePanel.call_deferred()
		return
	if _slots.is_empty():
		for a in AchievementData.getInstance().achievements:
			if a.achievementType != AchievementData.GRAND:
				var slot := AchievementItem.new(a.id)
				slot.setDelegate(self)
				_slots.append(slot)
	for s in _slots:
		s.updateItem()
	updateGrandProgress()
	sortList()
	checkUnlock()


## finished-all last, then by progress (descending)
func sortList() -> void:
	_slots.sort_custom(func(a, b) -> bool:
		if a._achievement.isClaimAllMilestone() != b._achievement.isClaimAllMilestone():
			return b._achievement.isClaimAllMilestone()
		return a._achievement.getPercentProgress() > b._achievement.getPercentProgress())
	for item in _scroll.get_items():
		for c in item.get_children():
			item.remove_child(c)
	_scroll.clear_items()
	for s in _slots:
		var cell := Control.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.custom_minimum_size = AchievementItem.SIZE
		cell.size = AchievementItem.SIZE
		if s.get_parent():
			s.get_parent().remove_child(s)
		cell.add_child(s)
		s.position = AchievementItem.SIZE * 0.5 - Vector2(0, -3)
		_scroll.add_item(cell)


func updateGrandProgress() -> void:
	var grand := AchievementData.getInstance().getAchievementGrand()
	if grand == null or grand.milestones.is_empty():
		return
	var m := grand.getCurrentMilestone()
	InventoryItemUI._setText(ui("_labelProgress"), str(int(grand.currentAccumulate)) + "/" + str(int(m.requiredAccumulate)))
	(ui("_progressBar") as Range).value = grand.currentAccumulate / m.requiredAccumulate * 100.0 if m.requiredAccumulate > 0 else 0.0
	InventoryItemUI._setText(ui("_rewardAmount"), "x" + MeowUtils.formatNumber(m.giftTicket, 4, true))
	if m.isFinished():
		ui("_progressBar").visible = false
		UIUtils.loadTexture(ui("_imgBackgroundProgressBar"), "QuestYellowBar.png")
		_shakingChest()
		_canClaimChest = true
	else:
		ui("_progressBar").visible = true
		UIUtils.loadTexture(ui("_imgBackgroundProgressBar"), "QuestTransBar.png")
		_unShakingChest()
		_canClaimChest = false


func _onChestDown() -> void:
	if not _canClaimChest:
		_showHintReward()
	elif not _isClaimingChest:
		var grand := AchievementData.getInstance().getAchievementGrand()
		if grand and grand.getCurrentMilestone().isFinished():
			AchievementNetworkHandler.getInstance().sendAchievementClaimRequest(-1)
		_isClaimingChest = true


## grand chest claimed: the chest jumps, then the claim layer
func claimChest(items) -> void:
	var chest: Control = ui("_chest")
	var anim := TextureRect.new()
	anim.texture = (chest.get_theme_stylebox("normal") as StyleBoxTexture).texture if chest.get_theme_stylebox("normal") is StyleBoxTexture else null
	anim.size = chest.size
	anim.pivot_offset = anim.size * 0.5
	anim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(anim)
	anim.global_position = chest.global_position
	var t := anim.create_tween()
	t.tween_property(anim, "scale", Vector2(1.3, 0.7), 0.3)
	t.tween_property(anim, "scale", Vector2(0.7, 1.3), 0.2)
	t.parallel().tween_property(anim, "position", -anim.size * 0.5, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(anim, "scale", Vector2(1.3, 0.7), 0.2)
	t.tween_property(anim, "scale", Vector2.ONE, 0.3)
	t.tween_property(anim, "modulate:a", 0.0, 0.5)
	t.tween_callback(func():
		anim.queue_free()
		_isClaimingChest = false
		RewardManager.showClaimItemLayer(items if items is Array else []))


func _shakingChest() -> void:
	_unShakingChest()
	var chest: Control = ui("_chest")
	chest.pivot_offset = chest.size * 0.5
	_chestTween = chest.create_tween().set_loops()
	_chestTween.tween_property(chest, "scale", Vector2(1.3, 1.3), 0.5)
	for i in 5:
		_chestTween.parallel().tween_property(chest, "rotation_degrees", -30.0, 0.15)
		_chestTween.tween_property(chest, "rotation_degrees", 30.0, 0.15)
	_chestTween.tween_property(chest, "scale", Vector2.ONE, 0.5)
	for i in 7:
		_chestTween.tween_property(chest, "rotation_degrees", -20.0, 0.3)
		_chestTween.tween_property(chest, "rotation_degrees", 20.0, 0.3)


func _unShakingChest() -> void:
	if _chestTween:
		_chestTween.kill()
		_chestTween = null
	var chest: Control = ui("_chest")
	chest.rotation = 0
	chest.scale = Vector2.ONE


func _showHintReward() -> void:
	var hint: Control = ui("_hintRewardBackground")
	hint.scale = Vector2(0.1, 0.1)
	hint.modulate.a = 100 / 255.0
	var t := hint.create_tween()
	t.tween_property(hint, "scale", Vector2(1.1, 1.1), 0.2)
	t.tween_property(hint, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hint.create_tween().tween_property(hint, "modulate:a", 1.0, 0.4)


func _hideHintReward() -> void:
	var hint: Control = ui("_hintRewardBackground")
	hint.create_tween().tween_property(hint, "scale", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hint.create_tween().tween_property(hint, "modulate:a", 0.0, 0.4)


func checkUnlock() -> void:
	var d := AchievementData.getInstance()
	var unlocked := d.isUnlocked()
	var lock: Control = ui("_panelLock")
	lock.visible = not unlocked
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE if unlocked else Control.MOUSE_FILTER_STOP
	ui("_imgBackgroundProgressBar").visible = unlocked
	if not unlocked:
		InventoryItemUI._setText(ui("_txtLevelUnlock"), str(d.getUnlockLevel()))
		InventoryItemUI._setText(ui("_txtTimeLeft"), str(d.getUnlockRemainTime()) + " " + Localization.text("day_text"))


## unlock: the lock body shakes (+30 / -60 / +30 degrees, 0.2 s each, sine out), fades out 0.5 s while the head
## fades and flies 20 px up-right, then the lock panel fades out 0.5 s and lets the touches through
func unlock() -> void:
	ui("_imgBackgroundProgressBar").visible = false
	InventoryItemUI._setText(ui("_txtTimeLeft"), "0 " + Localization.text("day_text"))
	var body: Control = ui("_imgLockBody")
	var head: Control = ui("_imgLockHead")
	var lock: Control = ui("_panelLock")
	body.pivot_offset = body.size * 0.5
	var t := body.create_tween()
	for r in [30.0, -60.0, 30.0]:
		t.tween_property(body, "rotation_degrees", r, 0.2).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		var h := head.create_tween().set_parallel()
		h.tween_property(head, "modulate:a", 0.0, 0.5)
		h.tween_property(head, "position", Vector2(20, -20), 0.5).as_relative())
	t.tween_property(body, "modulate:a", 0.0, 0.5)
	t.tween_callback(func():
		var p := lock.create_tween()
		p.tween_property(lock, "modulate:a", 0.0, 0.5)
		p.tween_callback(func():
			ui("_imgBackgroundProgressBar").visible = true
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE))


## where claimed rewards fly: achievement points to the icon by the bar, the rest to the top of the screen
func getClaimGiftPos(itemId: int) -> Vector2:
	if itemId == ItemConstants.ITEM_ID.ACHIEVEMENT_POINT:
		return GameUtils.getWorldPosition(ui("_imgAchieveIcon"))
	var win := GameUtils.getWinSize(self)
	return Vector2(win.x * 0.5, win.y)

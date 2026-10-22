## StreakMilestoneWidget — ported from src/game/streak/ui/StreakMilestoneWidget.js (layout Ccs.StreakMilestoneWidget)
## One streak milestone: day, reward icon + amount; state timelines StateNext / StateComplete (glow blinks, the box
## wobbles, tap = claim) / StateClaimed (tick). The node's origin is the widget centre.
class_name StreakMilestoneWidget
extends BaseNode

## StreakMilestoneInfo.Status
const STATUS_CLAIMED := 1
const STATUS_COMPLETED := 2
const STATUS_NEXT := 3

var _day := 0
var _status := -1
var _tweens: Array = []


func _init() -> void:
	super()
	syncAllChild(Ccs.StreakMilestoneWidget)
	name = "StreakMilestoneWidget"
	var content: Control = ui("_layoutContent")
	content.mouse_filter = Control.MOUSE_FILTER_STOP
	content.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_claim())


func _claim() -> void:
	if _status == STATUS_COMPLETED:
		StreakManager.getInstance().sendClaimMilestoneRequest()


func setData(m: StreakData.MilestoneInfo) -> void:
	_day = m.getDay()
	(ui("_txtDayLabel") as Label).text = str(_day)
	var rewards := m.getRewards()
	if rewards.is_empty():
		return
	var r: RewardItemData = rewards[0]
	UIUtils.loadImage(ui("_imgIcon"), ItemUtils.getItemImage(r.getID()))  # ck.ImageView loadItemId (LimitSize)
	(ui("_txtAmount") as Label).text = MeowUtils.formatNumber(r.getAmount(), 4, true)


func getDay() -> int:
	return _day


func getStatus() -> int:
	return _status


func setStatus(status: int) -> void:
	if _status == status:
		return
	_status = status
	for t in _tweens:
		if t:
			t.kill()
	_tweens.clear()
	var content: Control = ui("_layoutContent")
	content.scale = Vector2.ONE
	match status:
		STATUS_CLAIMED:
			playAction("StateClaimed")
		STATUS_COMPLETED:
			playAction("StateComplete")
			# AnimationUtils.fadeIdle(glow) + touchMe(content)
			_tweens.append(ActionUtils.fadeIdle(ui("_imgGlowHighlight")))
			content.pivot_offset = content.size * 0.5
			var t := content.create_tween().set_loops()
			t.tween_property(content, "scale", Vector2(1.08, 1.08), 0.3)
			t.tween_property(content, "scale", Vector2.ONE, 0.3)
			t.tween_interval(0.6)
			_tweens.append(t)
		STATUS_NEXT:
			playAction("StateNext")

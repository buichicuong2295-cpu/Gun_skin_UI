## GuiRewardNode — ported from src/game/friend/ui/GuiRewardNode.js (layout Res.GRewardNode)
## "+N" (gold icon, or another icon) that floats up 35 px and fades in its last quarter, then is freed.
## The node's origin is the layout origin (right end of the text).
class_name GuiRewardNode
extends BaseNode


func _init() -> void:
	super()
	syncAllChild(Res.GRewardNode)
	var l: Label = ui("labelReward")
	Utility._settings(l).font = Utility.getNumberFont()
	l.clip_text = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func setReward(reward: float) -> void:
	var t := MeowUtils.numberToStringWithComma(absf(reward)) if absf(reward) >= 1000 else str(int(absf(reward)))
	(ui("labelReward") as Label).text = ("+" if reward >= 0 else "-") + t


func setIcon(file: String) -> void:
	Utility.reloadImageTexture(ui("imageIcon"), file)


func runActionFly(callback: Callable = Callable(), duration: float = 1.0, dy: float = 35.0) -> void:
	visible = true
	modulate.a = 1
	var t := create_tween()
	t.tween_property(self, "position:y", position.y - dy * duration, duration)
	t.parallel().tween_property(self, "modulate:a", 0.0, 0.25 * duration).set_delay(0.75 * duration)
	t.tween_callback(func():
		if callback.is_valid():
			callback.call()
		queue_free())

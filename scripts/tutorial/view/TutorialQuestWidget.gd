## TutorialQuestWidget — ported from src/game/tutorial_new/view/TutorialQuestWidget.js (layout Ccs.TutorialQuestWidget)
## The quest of the current tutorial step over the room: description, progress bar "n/m", the gifts ("receive"), and
## the mermaid teacher with a speech bubble (talk). Zero-size node: its origin is the widget point.
class_name TutorialQuestWidget
extends BaseNode

var _imgProgressW := 0.0
var _info: TutorialQuest = null
var _talkTimer: SceneTreeTimer = null


static func create() -> TutorialQuestWidget:
	return TutorialQuestWidget.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.TutorialQuestWidget)
	_imgProgressW = (ui("_imgProgress") as Control).size.x
	ui("_imgChar").visible = false
	ui("_nodeTalk").visible = false
	_setText(ui("_txtRewards"), Localization.text("TXT_LUCKY_STAR_RECEIVE"))


static func _setText(n: Node, t: String) -> void:
	if n is HtmlText:
		(n as HtmlText).setString(t)
	elif n is Label:
		(n as Label).text = t


## the gift node in the screen (the claimed gifts fly from there)
func getPosItem() -> Vector2:
	return GameUtils.getWorldPosition(ui("_nodeGift"))


func getInfo() -> TutorialQuest:
	return _info


func setInfo(info: TutorialQuest) -> void:
	if info == null:
		return
	_info = info
	_setText(ui("_txtDescription"), info.getDescription())
	updateProgress()
	addGift()


func addGift() -> void:
	var node: Control = ui("_nodeGift")
	for c in node.get_children():
		c.queue_free()
	for gift in _info.getGifts():
		var item := ItemCell.create()
		item.setMaxChar(5)
		item.setID(gift.getID())
		item.setAmount(gift.getAmount())
		node.add_child(item)
		item.setAlignVerticalCenter()


func updateProgress() -> void:
	_setText(ui("_txtProgress"), "%d/%d" % [_info.getProgress(), _info.getRequire()])
	var percent := clampf(float(_info.getProgress()) / _info.getRequire(), 0, 1) if _info.getRequire() > 0 else 0.0
	var bar: Control = ui("_imgProgress")
	bar.size.x = _imgProgressW * percent
	bar.visible = percent > 0  # a 0-wide 9-patch draws its caps


func updateInfo(info: TutorialQuest) -> void:
	if _info == info:
		return
	_info = info
	updateProgress()
	addGift()


func finishClaimGifts() -> void:
	if _info and _info.isFinished():
		visible = false


func hideTalk() -> void:
	var c: Control = ui("_imgChar")
	var t := c.create_tween()
	t.tween_property(c, "modulate:a", 0.0, 0.25)
	t.tween_callback(func(): c.visible = false)


## talk(mess, showTime): the teacher pops in, then her bubble; she goes after showTime
func talk(mess: String, showTime: float) -> void:
	_setText(ui("_txtMess"), mess)
	var c: Control = ui("_imgChar")
	ui("_nodeTalk").visible = false
	c.visible = true
	_popIn(c, 0.3, showImgTalk, 0.5)
	if not is_inside_tree():
		return
	var timer := get_tree().create_timer(showTime)
	_talkTimer = timer
	timer.timeout.connect(func():
		if is_instance_valid(self) and _talkTimer == timer:
			hideTalk())


func showImgTalk() -> void:
	var n: Control = ui("_nodeTalk")
	n.visible = true
	_popIn(n, 0.25, Callable(), 0.5)


## AnimationUtils.popIn: scale 0 -> 1 (back out) + fade in, after delay
static func _popIn(node: Control, duration: float, callback: Callable, delay: float) -> void:
	node.scale = Vector2.ZERO
	node.modulate.a = 0
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(node, "modulate:a", 1.0, duration)
	if callback.is_valid():
		t.tween_callback(callback)

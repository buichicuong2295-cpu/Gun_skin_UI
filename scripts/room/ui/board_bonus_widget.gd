## BoardBonusWidget — src/game/room/ui/itembuff/BoardBonusWidget.js (layout _ccs.BoardBonusWidget): the "+N%" badge
## a buff item adds to a boss board (normal / "bạo kích" special above 100 %, the buff icon, the fx_buff_item spine),
## popping in 0.5 s after the board and moving to its final spot 2 s later when the board has one.
## BoardHighlightGoldWidget (same file in the JS): the reward text of the board counts up from the reward without the
## bonus to the full reward (60 frames after 1 s) with a glow and a particle, then pops.
class_name BoardBonusWidget
extends BaseNode

const CCS := "res://scenes/ccs/game/freemode/itemBuff/BoardBonusWidget.tscn"

var _positionFinal = null
var _isSpecial := false


func _init() -> void:
	super()
	name = "_bonusWidget"
	syncAllChild(CCS)


func setPositionFinal(p) -> void:
	_positionFinal = p


func setData(percentValue: int, buffId: int) -> void:
	_isSpecial = percentValue > 100
	for i in 3:
		(ui("_txtPercent%d" % i) as Label).text = "+%d%%" % percentValue
	_setIsSpecial(_isSpecial)
	_setBuffId(buffId)


func _setIsSpecial(special: bool) -> void:
	Utility.reloadImageTexture(ui("_imgBg"), "fish_board_buff_bg_2.png" if special else "fish_board_buff_bg.png")
	var o0 := "#A13544" if special else "#C72010"
	var o1 := "#FF9424" if special else "#FF5A88"
	var o2 := "#FFFF00" if special else "#FFC1D7"
	Utility.setOutline(ui("_txtPercent0"), Color(o0), 2)
	Utility.setOutline(ui("_txtPercent1"), Color(o1), 5)
	Utility.setOutline(ui("_txtPercent2"), Color(o2), 8)
	(ui("_imgTextBaoKich") as CanvasItem).visible = special


func _setBuffId(buffId: int) -> void:
	var spine := SpineUtils.createFromAtlas(Res.spine_spine_buff_item)
	if spine:
		spine.name = "spine"
		(ui("_nodeSpine") as Node).add_child(spine)
		spine.get_skeleton().set_skin_by_name("super" if _isSpecial else "normal")
		spine.get_skeleton().set_slots_to_setup_pose()
		spine.get_animation_state().set_animation("animation", true, 0)
	if buffId > 0:
		Utility.reloadImageTexture(ui("_imgItem"), "itembuff_%d.png" % buffId)
	else:
		(ui("_imgItem") as CanvasItem).visible = false
	visible = false
	var t := create_tween()
	t.tween_interval(0.5)
	t.tween_callback(playEffectShow)


## ActionUtils.scalePopup(this, 2.0, 1.0): 2 -> 0.7 -> 1.1 -> 1
func playEffectShow() -> void:
	visible = true
	scale = Vector2.ONE * 2.0
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE * 0.7, 0.25)
	t.tween_property(self, "scale", Vector2.ONE * 1.1, 0.2)
	t.tween_property(self, "scale", Vector2.ONE, 0.15)
	if _positionFinal != null:
		t.tween_interval(2.0 - 0.6)
		t.tween_property(self, "position", _positionFinal, 0.25)


func isSpecial() -> bool:
	return _isSpecial


## BoardHighlightGoldWidget
class HighlightGold extends BaseNode:
	const CCS := "res://scenes/ccs/game/freemode/itemBuff/BoardHighlightGoldWidget.tscn"
	var _maxChar := 15
	var _rewardOri := 0.0
	var _reward := 0.0
	var _oriWidth := 1.0

	func _init() -> void:
		super()
		name = "_nodeHighlightGold"
		syncAllChild(CCS)
		# the ccs labels are 175 px wide: a Cocos Text draws past its size, a clip_text Label cut a big reward
		for n in ["_txtGold1", "_txtGold2", "_txtGold3"]:
			(ui(n) as Label).clip_text = false
		_oriWidth = maxf(1, (ui("_txtGold1") as Label).get_minimum_size().x)
		if _action and _action.has_animation("default"):
			playAction("default", true)

	func setMaxChar(n: int) -> void:
		_maxChar = n

	func getText() -> String:
		return (ui("_txtGold1") as Label).text

	## setData(reward, bonus %): from reward / (1 + bonus) up to reward in 60 frames after 1 s, then a pop
	func setData(reward: float, bonus: float) -> void:
		_rewardOri = reward / (1 + bonus / 100.0)
		_reward = reward
		setRewardStr(MeowUtils.formatNumber(floorf(_rewardOri), _maxChar, true))
		var glow := ui("_glow") as Control
		glow.scale = Vector2.ONE * ((ui("_txtGold1") as Label).get_minimum_size().x / _oriWidth)
		var p := UIUtils.addParticleEffect(ui("_nodeParticle"), Res.particle_particle_texture)
		if p:
			p.rotation_degrees = 180
		var num := ui("_nodeNumber") as Control
		var from := _rewardOri
		var t := create_tween()
		t.tween_interval(1.0)
		t.tween_property(num, "scale", Vector2.ONE * 1.35, 0.25)
		t.parallel().tween_method(func(v: float): setRewardStr(MeowUtils.formatNumber(floorf(v), _maxChar, true)), from, _reward, 1.0)
		t.tween_callback(func(): setRewardStr(MeowUtils.formatNumber(floorf(_reward), _maxChar, true)))
		t.tween_interval(0.5)
		t.tween_property(num, "scale", Vector2.ONE * 0.7, 0.25)
		t.tween_property(num, "scale", Vector2.ONE * 1.1, 0.2)
		t.tween_property(num, "scale", Vector2.ONE, 0.15)

	func setRewardStr(s: String) -> void:
		for n in ["_txtGold1", "_txtGold2", "_txtGold3"]:
			(ui(n) as Label).text = s

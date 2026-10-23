## DragonGachaLayer — src/game/room/ui/gui/DragonGachaLayer.js (+ DragonEffect_Choose, DragonGachaConfig; layouts
## Res.DragonGachaCCS / Res.DragonGachaChooseCCS): the 5-multiplier gacha after I catch one of the 5 element dragons
## (METAL..EARTH, dragon palace). The asia dragon spine (element skin) plays "start2", then an aura jumps between the
## 5 multipliers (2 slots a step, every 0.19 s, 10..15 steps ending on the drawn one), the last one pops (x2.25),
## then the callback (my gold) and the dragon board.
## The moving aura trails a cc.ParticleSun in the element's colours (particleColorStart / End, 0..255).
class_name DragonGachaLayer
extends BaseNode

const FAST := 0.19
const CONFIG := {
	65: {"aura_bg": "Metal_Aura.png", "aura_choose_bg": "Meta_Aura_Choose.png", "light1": "#D9D9D9", "light2": "#CBCBCB", "label": "#372E25", "skin": "metal",
		"p_start": Color(180, 180, 180, 15), "p_end": Color(255, 180, 0, 50)},
	66: {"aura_bg": "Leaf_Aura.png", "aura_choose_bg": "Leaf_Aura_Choose.png", "light1": "#6AFFA2", "light2": "#69E51D", "label": "#004600", "skin": "leaf",
		"p_start": Color(255, 180, 0, 100), "p_end": Color(180, 180, 180, 15)},
	67: {"aura_bg": "Water_Aura.png", "aura_choose_bg": "Water_Aura_Choose.png", "light1": "#2A8FFF", "light2": "#1DCEE5", "label": "#084159", "skin": "water",
		"p_start": Color(255, 180, 0, 100), "p_end": Color(180, 180, 180, 15)},
	68: {"aura_bg": "Fire_Aura.png", "aura_choose_bg": "Fire_Aura_Choose.png", "light1": "#FFD66A", "light2": "#FF2A00", "label": "#651300", "skin": "fire",
		"p_start": Color(255, 180, 0, 100), "p_end": Color(180, 180, 180, 15)},
	69: {"aura_bg": "Earth_Aura.png", "aura_choose_bg": "Earth_Aura_Choose.png", "light1": "#FFFF6A", "light2": "#FFFF00", "label": "#4D2C07", "skin": "earth",
		"p_start": Color(255, 180, 0, 100), "p_end": Color(180, 180, 180, 15)},
}

var _frame1: Sprite2D
var _frame2: Sprite2D
var _aura: Control
var _auraMove: Control
var _txtX: Array = []  # Label
var _chooses: Array = []  # BaseNode (Effect_Choose)
var _spine: SpineSprite = null
var _fishType := 0
var _boardType := -1
var _finalReward := 0.0
var _bonusPercent := 0
var _hordeId := -1
var _steps: Array = []
var _curIndex := 0
var _stepTimer := -1.0
var _callback := Callable()
var _bgr: ColorRect
var _particle: CCParticleSystem


static func isDragonGacha(fishType: int) -> bool:
	return fishType >= RoomConstants.FishType.METAL_DRAGON and fishType <= RoomConstants.FishType.EARTH_DRAGON


func _init() -> void:
	super()
	name = "_dragonGacha"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bgr = ColorRect.new()
	_bgr.color = Color(0, 0, 0, 60 / 255.0)
	_bgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bgr)
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	syncAllChild(Res.DragonGachaCCS)
	_frame1 = ui("_frame1")
	_frame2 = ui("_frame2")
	_aura = ui("_aura")
	_auraMove = ui("_auraMove")
	CCZOrder.setLocalZOrder(_aura, 1)
	CCZOrder.setLocalZOrder(_auraMove, 1)
	# _aura / _auraMove are ccs ParticleObjectData (effectChoose.plist, blend 775/1 ~ additive) at their node point
	for a in [_aura, _auraMove]:
		var p := CCParticleSystem.create(Res.dragon_gacha_aura_plist)
		p.name = "aura"
		a.add_child(p)
		p.position = Vector2.ZERO
	# _frame2 BlendFunc 770/1
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_frame2.material = add
	# cc.ParticleSun at the moving aura's (0, 0): life 0.2 +- 0.15, speed 20 +- 5, size 150, fire.png
	var sun := CCParticleSystem.createSun()
	sun.name = "particle"
	sun.life = 0.2
	sun.lifeVar = 0.15
	sun.speed = 20
	sun.speedVar = 5
	sun.startSize = 150
	_auraMove.add_child(sun)
	_particle = sun
	sun.position = Vector2(0, _auraMove.size.y)  # Cocos (0, 0) = the bottom-left
	for i in 5:
		var t: Label = ui("_txtX%d" % i)
		_txtX.append(t)
		var c := BaseNode.new()
		c.name = "effectChoose"
		c.syncAllChild(Res.DragonGachaChooseCCS)
		c.position = _center(t)
		c.visible = false
		CCZOrder.addChild(_frame1, c, 2)
		_chooses.append(c)
	visible = false


func _ready() -> void:
	getRootNode().position = get_viewport_rect().size * 0.5


static func _center(c: Control) -> Vector2:
	return c.position + c.size * 0.5


func setFinishGachaCallback(cb: Callable) -> void:
	_callback = cb


func setFinalReward(r: float) -> void:
	_finalReward = r


func setBonusPercent(b: int) -> void:
	_bonusPercent = b


func setHordeId(h: int) -> void:
	_hordeId = h


## the biggest multiple goes to slot 0 (top)
func setMultiples(multiples: Array) -> void:
	var maxV := 0
	var maxId := 0
	for i in multiples.size():
		if multiples[i] > maxV:
			maxV = multiples[i]
			maxId = i
	multiples[maxId] = multiples[0]
	multiples[0] = maxV
	for i in mini(multiples.size(), _txtX.size()):
		var s := "x" + MeowUtils.formatNumber(multiples[i], 4, true)
		_txtX[i].text = s
		var lb := _chooses[i].ui("_txtX") as Label
		if lb:
			lb.text = s


func setFishType(fishType: int) -> void:
	_fishType = fishType
	var cfg: Dictionary = CONFIG.get(fishType, {})
	if cfg.is_empty():
		return
	_particle.startColor = cfg["p_start"]
	_particle.endColor = cfg["p_end"]
	for f in [_frame1, _frame2]:
		var tex := ResMgr.getFrame(cfg["aura_bg"])
		if tex:
			f.texture = tex
	for i in _chooses.size():
		var c: BaseNode = _chooses[i]
		c.scale = Vector2.ONE
		c.modulate.a = 1
		c.visible = false
		for n in ["_aura_1", "_aura_2"]:
			var tex := ResMgr.getFrame(cfg["aura_choose_bg"])
			if tex:
				(c.ui(n) as Sprite2D).texture = tex
		(c.ui("_aura_light_1") as CanvasItem).self_modulate = Color(cfg["light1"])
		(c.ui("_aura_light_2") as CanvasItem).self_modulate = Color(cfg["light2"])
		Utility.setTextColor(_txtX[i], Color(cfg["label"]))


## showGacha(multiples, multipleResult, boardType, fishType)
func showGacha(multiples: Array, multipleResult: int, boardType: int, fishType: int) -> void:
	_boardType = boardType
	visible = true
	setFishType(fishType)
	var m := multiples.duplicate()
	setMultiples(m)
	_steps = [m.find(multipleResult)]
	_aura.position = _center(_txtX[0])  # _initPosAura = _txtX0.getPosition()
	_auraMove.position = _aura.position
	_auraMove.visible = false
	playAction("default")
	_showSpine()


func _showSpine() -> void:
	var cfg: Dictionary = CONFIG.get(_fishType, {})
	if _spine == null:
		_spine = SpineUtils.createFromAtlas(Res.spine_dragon_palace_asia_dragon)
		if _spine:
			_spine.name = "spine"
			_spine.scale = Vector2.ONE * 0.7
			CCZOrder.addChild(_frame1, _spine, 0)  # addChild(spine, 0): over the labels, under the auras (1) / chooses (2)
			_spine.animation_completed.connect(func(_s, _st, e):
				var a = e.get_animation() if e else null
				if a == null or a.get_name() == "start2":
					_toStartAnimGacha())
	if _spine == null:
		_toStartAnimGacha()
		return
	_spine.modulate.a = 1
	if not cfg.is_empty():
		_spine.get_skeleton().set_skin_by_name(cfg["skin"])
		_spine.get_skeleton().set_slots_to_setup_pose()
	_spine.get_animation_state().set_animation("start2", false, 0)


## WAITING_START 0.1 s, then FAST steps (2 slots at a time, random way round) ending on the result
func _toStartAnimGacha() -> void:
	if _spine:
		_spine.get_animation_state().set_animation("idle", true, 0)
	_auraMove.visible = true
	var t := create_tween()
	t.tween_interval(0.1)
	t.tween_callback(_startAnimGacha)


func _startAnimGacha() -> void:
	var n := _chooses.size()
	var sign := 1 if randi() % 2 == 0 else -1
	var numStep := randi_range(10, 15)
	var last: int = _steps[0]
	for i in numStep:
		var step := posmod(last + sign * 2, n)
		_steps.append(step)
		last = step
	_steps.reverse()
	_curIndex = 0
	_showCurrentChooseAnim()
	_stepTimer = 0


func _process(dt: float) -> void:
	if _stepTimer < 0:
		return
	_stepTimer += dt
	if _stepTimer >= FAST:
		_stepTimer -= FAST
		_curIndex += 1
		_showCurrentChooseAnim()


func _showCurrentChooseAnim() -> void:
	if _curIndex >= _steps.size():
		_stepTimer = -1
		return
	var id: int = _steps[_curIndex]
	var c: BaseNode = _chooses[id]
	var isLast := _curIndex >= _steps.size() - 1
	if isLast:
		_stepTimer = -1
	var t := _auraMove.create_tween()
	t.tween_property(_auraMove, "position", c.position - _auraMove.size * 0.5, FAST - 0.03)
	t.tween_callback(func():
		c.visible = true
		c.playAction("Play")
		if isLast:
			var h := c.create_tween()
			h.tween_property(c, "scale", Vector2.ONE * 2.25, 0.25)
			h.tween_interval(0.2)
			h.tween_property(c, "scale", Vector2.ONE, 0.15)
			h.tween_callback(_toHide)
		else:
			var hide := c.create_tween()
			hide.tween_interval(0.34)
			hide.tween_callback(func(): c.visible = false))


func getResultMultiple() -> String:
	return _txtX[_steps[-1]].text if not _steps.is_empty() else ""


## the gold, then the dragon board of the element (Dragon5Board — none yet)
func _toHide() -> void:
	visible = false
	if _callback.is_valid():
		var cb := _callback
		_callback = Callable()
		cb.call()
	var room := RoomScene.instance
	if room and room.myGun:
		var board := ShareBoardUtils.showShareBoard(room, room.myGun, _fishType, _finalReward, _boardType, _hordeId)
		if board and board.has_method("setBonusPercent"):
			board.setBonusPercent(_bonusPercent, _fishType)
	_hordeId = -1

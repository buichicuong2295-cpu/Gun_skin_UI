## NocIndexFreeCandlePopup — ported from src/game/mini-game/menu/nocindex/view/reward/NocIndexFreeCandlePopup.js
## (layout Ccs.NocIndexFreeCandlePopup) Free daily candles: the briefcase spine opens, a copy of the candle cell flies
## out to its place, "Nhận" / tap closes (the scene then flies the candles to the HUD).
class_name NocIndexFreeCandlePopup
extends NocIndexPopup

const SCENE_NAME := "NocIndexFreeCandlePopup"
const CELL_SIZE := Vector2(90, 90)
const GIFT_FLY_TIME := 0.35
const GIFT_STAGGER := 0.08
const GIFT_START_SCALE := 0.4
const FLY_Z := 100
const BRIEFCASE_SCALE := 1.0
const BRIEFCASE_OPEN_MAX := 1.6

var _cell: ItemCell = null
var _giftSpecs: Array = []
var _clones: Array = []
var _animPlayed := false
var _briefcase: SpineSprite = null
var _giftsSpawned := false


static func create() -> NocIndexFreeCandlePopup:
	var p := NocIndexFreeCandlePopup.new()
	p.syncAllChild(Ccs.NocIndexFreeCandlePopup)
	p._initPopup(180)
	NocIndexUi.pressable(p.ui("_layoutClaim"), p.hidePopup)
	NocIndexUi.pressable(p.ui("_layoutTouch"), p.hidePopup)
	return p


## Cocos world position of the candle cell (start of the collect)
func getCandleWorldPos():
	return GameUtils.getWorldPosition(_cell) if is_instance_valid(_cell) else null


func setCandle(amount: float) -> void:
	if is_instance_valid(_cell):
		_cell.queue_free()
	_giftSpecs = [{id = NocIndexConstants.CandleItemId, amount = int(amount)}]
	_cell = _buildCell(_giftSpecs[0])
	(ui("_nodeRewards") as Control).add_child(_cell)


func _buildCell(spec: Dictionary) -> ItemCell:
	var cell := ItemCell.create()
	cell.setID(spec.id)
	cell.setAmount(spec.amount)
	cell.setItemSize(CELL_SIZE)
	cell.setItemTouched(false)
	return cell


## the gifts start hidden; the opening plays one frame later (layout resolved)
func showPopup(parent: Node = null) -> void:
	_showIn(SCENE_NAME, 102, parent)
	for c in (ui("_nodeRewards") as Control).get_children():
		c.visible = false
	await get_tree().process_frame
	if is_instance_valid(self):
		_playEnterAnim()


func _playEnterAnim() -> void:
	if _animPlayed:
		return
	_animPlayed = true
	var sp := _createBriefcaseSpine()
	if not sp:
		_spawnFlyingGifts()
		return
	sp.get_animation_state().set_animation("open", false, 0)
	sp.animation_completed.connect(func(_a, _b, _c): _spawnFlyingGifts())
	get_tree().create_timer(BRIEFCASE_OPEN_MAX).timeout.connect(func():
		if is_instance_valid(self):
			_spawnFlyingGifts())


func _createBriefcaseSpine() -> SpineSprite:
	if _briefcase:
		return _briefcase
	var sp := SpineUtils.createFromAtlas(Res.spine_noc_briefcase_atlas)
	if not sp:
		return null
	sp.scale = Vector2.ONE * BRIEFCASE_SCALE
	(ui("_nodeSpine") as Control).add_child(sp)
	_briefcase = sp
	return sp


## a copy of each hidden gift flies from the box to it (back out + grows), then the real one shows
func _spawnFlyingGifts() -> void:
	if _giftsSpawned:
		return
	_giftsSpawned = true
	var popup: Control = ui("_layoutPopup")
	var gifts := (ui("_nodeRewards") as Control).get_children()
	var boxPos := GameUtils.toLocal(popup, GameUtils.getWorldPosition(ui("_nodeSpine")))
	_clones = []
	for i in gifts.size():
		var real: Node = gifts[i]
		var spec: Dictionary = _giftSpecs[i] if i < _giftSpecs.size() else _giftSpecs[0]
		var target := GameUtils.toLocal(popup, GameUtils.getWorldPosition(real))
		var clone := _buildCell(spec)
		clone.position = boxPos
		clone.scale = Vector2.ONE * GIFT_START_SCALE
		clone.z_index = FLY_Z
		popup.add_child(clone)
		_clones.append(clone)
		var t := clone.create_tween()
		t.tween_interval(i * GIFT_STAGGER)
		t.tween_property(clone, "position", target, GIFT_FLY_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(clone, "scale", Vector2.ONE, GIFT_FLY_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_callback(func():
			if is_instance_valid(real):
				real.visible = true
			clone.queue_free())


## closing early: no flying copies, the gifts in place
func _finishEnterAnim() -> void:
	_giftsSpawned = true
	for c in _clones:
		if is_instance_valid(c):
			c.queue_free()
	_clones = []
	for g in (ui("_nodeRewards") as Control).get_children():
		g.scale = Vector2.ONE
		g.visible = true


func hidePopup() -> void:
	_finishEnterAnim()
	super()

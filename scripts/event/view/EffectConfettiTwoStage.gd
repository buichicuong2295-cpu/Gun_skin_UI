## EffectConfettiTwoStage — ported from src/game/effect/EffectConfettiTwoStage.js (res.particle.confetti_two_stage):
## a full-screen layer; after showAfter 15 bursts (confetti-burst.plist, one per particle_1..15.png, shuffled) shoot up
## from the bottom edge, their emission tapered 0.22 / 0.18 / 0.16 s, then 0.78 s later 15 falls
## (confetti-fall.plist) drop from above the top edge; 7.2 s after that the layer removes itself. Takes no input.
class_name EffectConfettiTwoStage
extends Control

const MULTI_COLORS := [Color("#FF4E50"), Color("#FFA645"), Color("#FFD93D"), Color("#6DD47E"),
	Color("#4D9FFF"), Color("#A66CFF"), Color("#FF7AC8"), Color("#4AF2C3")]
const N_TEXTURES := 15

var _showAfter := 0.0
var _isMultiColors := false
var _burstTemplate := Res.particle_confetti_two_stage_burst
var _fallTemplate := Res.particle_confetti_two_stage_fall
var _textureList: Array[String] = []
var _burstEntries: Array = []  # {template, texture}
var _fallEntries: Array = []
var _fallDelay := 0.78
var _cleanupDelay := 7.2
var _idxMultiColors := 0


## EffectConfettiTwoStage.create(showAfter, isMultiColors)
static func create(showAfter: float = 0.0, isMultiColors: bool = false) -> EffectConfettiTwoStage:
	var e := EffectConfettiTwoStage.new()
	e._showAfter = showAfter
	e._isMultiColors = isMultiColors
	return e


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # setContentSize(cc.winSize)
	_textureList = _getTextureList()
	_burstEntries = _shuffleList(_getStageEntries(_burstTemplate))
	_fallEntries = _shuffleList(_getStageEntries(_fallTemplate))


func run() -> void:
	if not is_inside_tree():  # set up before the popup is shown: start once it is in the tree
		if not tree_entered.is_connected(run):
			tree_entered.connect(run, CONNECT_ONE_SHOT)
		return
	var t := create_tween()
	t.tween_interval(maxf(_showAfter, 0.0))
	t.tween_callback(_spawnStage.bind("burst", _burstEntries))
	t.tween_interval(_fallDelay)
	t.tween_callback(_spawnStage.bind("fall", _fallEntries))
	t.tween_interval(_cleanupDelay)
	t.tween_callback(_removeSelf)


func _removeSelf() -> void:
	var p := get_parent()
	if p:
		p.remove_child(self)
	queue_free()


## particle_1..15.png next to the template plist
func _getTextureList() -> Array[String]:
	var template := _burstTemplate if _burstTemplate != "" else _fallTemplate
	var list: Array[String] = []
	if template == "":
		return list
	var baseDir := template.get_base_dir()
	for i in range(1, N_TEXTURES + 1):
		list.append(baseDir.path_join("particle_%d.png" % i))
	return list


func _getStageEntries(template: String) -> Array:
	var entries := []
	if template == "":
		return entries
	for tex in _textureList:
		entries.append({"template": template, "texture": tex})
	return entries


func _spawnStage(stage: String, entries: Array) -> void:
	for i in entries.size():
		_spawnParticle(stage, entries[i], i)


## random scale 0.86..1.16, mirrored half of the time; ALPHA_PREMULTIPLIED = the plist's normal mix
func _spawnParticle(stage: String, entry: Dictionary, index: int) -> void:
	var particle := _createParticle(entry)
	if particle == null:
		return
	var s := randf_range(0.86, 1.16)
	particle.scale = Vector2(s, s)
	if randf() < 0.5:
		particle.scale.x = -s
	particle.setAutoRemoveOnFinish(true)
	if _isMultiColors:
		particle.startColor = _getNextColor()
	add_child(particle)
	particle.position = UIUtils.cocosToLocal(self, _getParticlePosition(stage, index))
	if stage == "burst":
		_taperBurstEmission(particle)


## the template plist with textureFileName = entry.texture
func _createParticle(entry: Dictionary) -> CCParticleSystem:
	var p := CCParticleSystem.create(entry["template"])
	if p.totalParticles <= 0:
		p.free()
		return null
	if ResourceLoader.exists(entry["texture"]):
		p.setTexture(load(entry["texture"]))
	return p


## emission x0.58 after 0.22 s, x0.28 after 0.18 s more, stopSystem after 0.16 s more
func _taperBurstEmission(particle: CCParticleSystem) -> void:
	var baseRate := particle.emissionRate
	if baseRate <= 0 or is_inf(baseRate):
		return
	var t := particle.create_tween()
	t.tween_interval(0.22)
	t.tween_callback(func(): particle.emissionRate = baseRate * 0.58)
	t.tween_interval(0.18)
	t.tween_callback(func(): particle.emissionRate = baseRate * 0.28)
	t.tween_interval(0.16)
	t.tween_callback(particle.stopSystem)


## Cocos point: spread over 8%..92% of the width (+-18), bursts on the bottom edge, falls 48..102 px above the top
func _getParticlePosition(stage: String, index: int) -> Vector2:
	var ratio := (index + 0.5) / N_TEXTURES
	var x := size.x * (0.08 + ratio * 0.84) + randf_range(-18, 18)
	if stage == "fall":
		return Vector2(x, size.y + 48 + (index % 4) * 18)
	return Vector2(x, 0)


func _shuffleList(items: Array) -> Array:
	var list := items.duplicate()
	list.shuffle()
	return list


## CCParticleSystem colours are 0..255 per channel (cc.color)
func _getNextColor() -> Color:
	var col: Color = MULTI_COLORS[_idxMultiColors]
	_idxMultiColors = (_idxMultiColors + 1) % MULTI_COLORS.size()
	return Color(col.r * 255, col.g * 255, col.b * 255, 255)

## EffectAntiBombLayer (EffectAntiBombLayer.js): a bomb was blocked by anti-bomb shields — the bomb flies in from the
## user's corner (plane smoke), the shield emo pops in the middle with additive glows; gone at the end of "anim".
class_name EffectAntiBombLayer
extends Control

var _ccs: Control
var _layoutBomb: Control
var _imgBomb: Control
var _ap: AnimationPlayer


static func create() -> EffectAntiBombLayer:
	return EffectAntiBombLayer.new()


func _init() -> void:
	name = "effectLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = RoomUtil.WIN_SIZE
	_ccs = (load(Res.ccs_effect_anti_bomb) as PackedScene).instantiate() as Control
	add_child(_ccs)
	_ccs.size = size
	_layoutBomb = _ccs.get_node("_layoutBomb")
	_imgBomb = _layoutBomb.get_node("_imgBomb")
	_ap = _ccs.get_node_or_null("AnimationPlayer") as AnimationPlayer
	# particle at the normalized (0.5, -0.2) of the bomb
	var p := UIUtils.addParticleEffect(_imgBomb, Res.particle_plane_smoke, Vector2(_imgBomb.size.x * 0.5, -_imgBomb.size.y * 0.2))
	if p:
		p.name = "particle"
	_initProtectGlow()


## _initProtectGlow: the three glows are additive
func _initProtectGlow() -> void:
	for n in ["_imgGlow01", "_imgGlow02", "_imgGlow03"]:
		var g := _ccs.get_node("_layoutEmo/_layoutGlow/" + n) as CanvasItem
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		g.material = mat


## setChair(chair, isRotation): the bomb comes from that user's corner (flips of the bottom-left layout)
func setChair(chair: int, isRotation: bool = false) -> void:
	var sx := 1.0
	var sy := 1.0
	match chair:
		RoomUtil.CHAIR.BOTTOM_LEFT:
			if isRotation:
				sx = -1
				sy = -1
		RoomUtil.CHAIR.TOP_RIGHT:
			if not isRotation:
				sx = -1
				sy = -1
		RoomUtil.CHAIR.TOP_LEFT:
			if isRotation:
				sx = -1
			else:
				sy = -1
		RoomUtil.CHAIR.BOTTOM_RIGHT:
			if isRotation:
				sy = -1
			else:
				sx = -1
	_layoutBomb.pivot_offset = size * 0.5  # full-size layout (anchors resolve in the tree)
	_layoutBomb.scale = Vector2(sx, sy)


func play() -> void:
	if _ap == null or not _ap.has_animation("anim"):
		queue_free()
		return
	_ap.animation_finished.connect(func(_n): queue_free(), CONNECT_ONE_SHOT)
	_ap.play("anim")

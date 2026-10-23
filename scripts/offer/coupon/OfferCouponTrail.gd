## OfferCouponTrail — src/game/offer-coupon/OfferCouponEffect.js (OfferCouponTrail, layout Ccs.OfferCouponTrail): the
## magic wand (0.3) with a glowing particle tail (particle_trail.plist, additive, free: the particles stay behind)
## flying on a bezier arc (AnimationUtils.bezierFromTo, 0.6 s, quad out) to the offer icons / the gold amounts of
## an offer popup, then the callback and it leaves. Zero-size node, origin = the wand centre.
## (OfferCouponParticle, the glow of the receive popup, is the nested layout played there.)
class_name OfferCouponTrail
extends BaseNode

const DURATION := 0.6
const EXPANSION_RADIUS := 100.0

var _particle: CCParticleSystem = null


## OfferCouponTrail.create()
static func create() -> OfferCouponTrail:
	var t := OfferCouponTrail.new()
	t.syncAllChild(Ccs.OfferCouponTrail)
	t.name = "OfferCouponTrail"
	t._initParticle()
	return t


func _initParticle() -> void:
	_particle = CCParticleSystem.create(Res.particle_particle_trail)
	_particle.name = "particle"
	_particle.blendSrc = 770
	_particle.blendDst = 1
	_particle._updateBlend()
	_particle.setPositionType(CCParticleSystem.TYPE_FREE)
	_particle.position = Vector2.ZERO
	ui("_particle").add_child(_particle)


## OfferCouponTrail.createAnimFromToPos(parent, fromPos, toPos, callback): fromPos / toPos are Godot global (canvas)
## points; the trail is a child of parent
static func createAnimFromToPos(parent: Node, fromPos: Vector2, toPos: Vector2, callback: Callable = Callable()) -> OfferCouponTrail:
	if not is_instance_valid(parent):
		return null
	var trail := OfferCouponTrail.create()
	parent.add_child(trail)
	var inv := Transform2D.IDENTITY
	if parent is CanvasItem:
		inv = (parent as CanvasItem).get_global_transform().affine_inverse()
	var from := inv * fromPos
	var to := inv * toPos
	trail.position = from
	var control := bezierControl(from, to)
	var t := trail.create_tween()
	t.tween_method(func(k: float):
		if is_instance_valid(trail):
			trail.position = bezierPoint(from, control, to, k), 0.0, 1.0, DURATION) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(func():
		if callback.is_valid():
			callback.call()
		trail.queue_free())
	return trail


## OfferCouponTrail.createAnimFromToNode(parent, fromNode, toNode, callback): from / to the nodes' anchor points
static func createAnimFromToNode(parent: Node, fromNode: CanvasItem, toNode: CanvasItem, callback: Callable = Callable()) -> OfferCouponTrail:
	return createAnimFromToPos(parent, anchorGlobal(fromNode), anchorGlobal(toNode), callback)


## a node's anchor point (Control: its pivot; the converted layouts put the Cocos anchor there) in canvas coordinates
static func anchorGlobal(node: CanvasItem) -> Vector2:
	if not is_instance_valid(node):
		return Vector2.ZERO
	var local := (node as Control).pivot_offset if node is Control else Vector2.ZERO
	return node.get_global_transform() * local


## AnimationUtils.bezierFromTo: control points [from, the midpoint pushed 100 px sideways towards the target, to]
static func bezierControl(from: Vector2, to: Vector2) -> Vector2:
	var c := (from + to) * 0.5
	c.x += EXPANSION_RADIUS if to.x > from.x else -EXPANSION_RADIUS
	return c


## cc.bezierTo(d, [from, c, to]) from `from`: cubic with p0 = c1 = from, c2 = c, p3 = to
static func bezierPoint(from: Vector2, c: Vector2, to: Vector2, k: float) -> Vector2:
	var u := 1.0 - k
	return from * (u * u * u + 3 * u * u * k) + c * (3 * u * k * k) + to * (k * k * k)

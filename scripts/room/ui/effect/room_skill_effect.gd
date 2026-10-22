## RoomSkillEffect — shared base of the boss "eat" effects (EffectEatFox / Piranha / Phoenix / ElectricEel / Pegasus).
## The JS layers are added to RoomScene in screen space with RoomUtil.convertPosForMyView; here they live in the
## room's skill-effect layer inside imageInGame (logic space, the board turn does convertPosForMyView), and the
## content is turned back by myRotation so it stays upright.
## Note: the JS roots are plain cc.Node (no cascade opacity), so their fadeIn / fadeOut do not show — not ported.
class_name RoomSkillEffect
extends Node2D

var room: RoomScene
var user: GuiUserInRoom


func _init(p_room: RoomScene, p_user: GuiUserInRoom) -> void:
	room = p_room
	user = p_user


## winSize centre for my seat, RoomUtil.getPosEffectFoxPhoenix(chair) for the others (Cocos point)
func effectPos() -> Vector2:
	return RoomUtil.WIN_SIZE * 0.5 if user.isMine else RoomUtil.getPosEffectFoxPhoenix(user._chair)


## convertPosForMyView(user.getPosition()) as a local position
func cannonPos() -> Vector2:
	return room.toView(user._getCocosPos())


## an upright node at a Cocos point of the board
func addRoot(cocosPos: Vector2, s: float) -> Node2D:
	var root := Node2D.new()
	root.name = "root"
	root.position = room.toView(cocosPos)
	root.rotation_degrees = room.myRotation
	root.scale = Vector2.ONE * s
	add_child(root)
	return root


## a screen offset (Cocos, y up) as a vector in the turned board
func screenOffset(v: Vector2) -> Vector2:
	return Vector2(v.x, -v.y).rotated(deg_to_rad(-room.myRotation))


static func sprite(frame: String, parent: Node, cocosPos := Vector2.ZERO) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = ResMgr.getFrame(frame)
	s.name = frame.get_basename()
	s.position = Vector2(cocosPos.x, -cocosPos.y)
	parent.add_child(s)
	return s


## UIUtils.addBlackLayer(this, alpha): black over the whole board, under the effect
func addBlackLayer(alpha: int) -> ColorRect:
	var r := ColorRect.new()
	r.name = "_bgr"
	r.color = Color(0, 0, 0, alpha / 255.0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = room.imageInGame.size
	r.position = Vector2.ZERO
	CCZOrder.addChild(self, r, -1)  # parent.addChild(layer, -1)
	return r


## the root shrinks into the cannon (MoveTo 0.27 + ScaleTo 0.25), then done
func moveRootToCannon(root: Node2D, done: Callable) -> void:
	var t := root.create_tween()
	t.tween_property(root, "position", cannonPos(), 0.27)
	t.parallel().tween_property(root, "scale", Vector2.ZERO, 0.25)
	t.tween_callback(done)


## the buff-gold board of my seat comes up when my skill effect lands
func showMyBuffGoldBoard() -> void:
	if user.isMine and is_instance_valid(room):
		room.resetPannelBuffGold()
		room.setPannelBuffGoldVisible(true)


func later(seconds: float, f: Callable) -> void:
	var t := create_tween()
	t.tween_interval(seconds)
	t.tween_callback(f)

## EffectBomb — src/game/room/ui/effect/EffectBomb.js: the aim animation on the seat, the bomb flies to a random point,
## a target marker blinks, the aura blows up (x5 = five bombs + a long shake). My first blast asks the server which
## fish died (BOMB_EXPLODE with every fish on the table).
## Lives in the room's skill effect layer (logic space); the JS mixes screen / board points the same way.
class_name EffectBomb
extends Node2D

var room: RoomScene
var itemID := -1
var isMe := false
var sendUseBomb := false


func _init(p_room: RoomScene, p_isMe: bool, p_itemID: int) -> void:
	room = p_room
	isMe = p_isMe
	itemID = p_itemID
	name = "EffectBomb"


## show(zOrder, parent): zOrderItemSkill, above the board
func show_() -> void:
	room.addSkillEffect(self)
	z_index = 3
	var t := create_tween()
	t.tween_interval(8.0)  # the JS layer stays forever (retained); every part is done well before
	t.tween_callback(queue_free)


## playFireEffect(cannon): one bomb to a random point in the middle half of the table
func playFireEffect(cannon: GuiUserInRoom) -> void:
	var sz := RoomUtil.WIN_SIZE
	var target := Vector2(randf_range(sz.x / 4, sz.x / 4 * 3), randf_range(sz.y / 4, sz.y / 4 * 3))
	_aimAnim(cannon, func(): _throw(cannon, target), Callable(), 0.0)


## playFireEffectX5(cannon, pos, delay): the aim animation also blows on the seat when it ends (JS quirk kept)
func playFireEffectX5(cannon: GuiUserInRoom, pos: Vector2, delay: float) -> void:
	_aimAnim(cannon, func(): _throw(cannon, pos), func(s: Sprite2D): _endBombMove(s, s.position, s.get_parent()), delay)


## snipe_A frames once on the seat (at the avatar point), then (delay) the throw
func _aimAnim(cannon: GuiUserInRoom, then: Callable, onSeat: Callable, delay: float) -> void:
	var s := Sprite2D.new()
	s.name = "spriteAnim"
	CCZOrder.addChild(cannon, s, 1000)  # m_pcanon.addChild(spriteAnim, 1000)
	s.position = UIUtils.cocosToLocal(cannon, cannon.imageAvatar.size * 0.5)  # avatar.getPosition() in the seat
	FrameAnim.play(s, FrameAnim.names("snipe_A_", 28, 2, 5), 0.05, 1, func():
		var t := create_tween()
		t.tween_interval(delay)
		t.tween_callback(func():
			if onSeat.is_valid():
				onSeat.call(s)
			else:
				s.queue_free()
			then.call()))


## the bomb flies from the cannon head to the point (0.2 s)
func _throw(cannon: GuiUserInRoom, target: Vector2) -> void:
	var bomb := Sprite2D.new()
	bomb.name = "bomb"
	bomb.texture = load(Res.Bomb_move)
	bomb.position = room.toView(cannon.getHeadPoint(target))
	add_child(bomb)
	Sound.playSoundEffect(SoundEffects.waiting_bomb)
	var t := bomb.create_tween()
	t.tween_property(bomb, "position", room.toView(target), 0.2)
	t.tween_callback(func(): _endBombMove(bomb, bomb.position, self))


## endBombMove: the target marker (snipe_idle_point_B) plays, then the blast; the source sprite goes
func _endBombMove(src: Node2D, at: Vector2, layer: Node) -> void:
	if layer == null:
		return
	var mark := Sprite2D.new()
	mark.name = "spriteAnim"
	mark.position = at
	CCZOrder.addChild(layer, mark, 1000)  # effectLayer.addChild(spriteAnim, 1000)
	FrameAnim.play(mark, FrameAnim.names("snipe_idle_point_B_", 47, 2, 5, 1), 0.05, 1, func():
		var t := create_tween()
		t.tween_interval(0.3)
		t.tween_callback(func(): _endRemoveBombTarget(mark)))
	src.queue_free()


## endRemoveBombTarget: the aura grows x5 and fades (1.5 s, ease in), the boom; my first one sends BOMB_EXPLODE
func _endRemoveBombTarget(mark: Sprite2D) -> void:
	var layer := mark.get_parent()
	if layer == null:
		return
	if itemID == ItemConstants.ITEM_ID.BOMB_5:
		room.shakedByBoomX5()
	var aura := Sprite2D.new()
	aura.name = "bomb_aura"
	aura.texture = load(Res.bom_aura_png)
	aura.position = mark.position
	aura.scale = Vector2.ONE * 2
	CCZOrder.addChild(layer, aura, 0)  # effectLayer.addChild(bomb_aura): under the z 1000 parts of the seat
	if isMe and not sendUseBomb:
		sendUseBomb = true
		RoomModule.getInstance().cmdSendIngameBombExplode(itemID, room.fishManager.getListFishForBomb())
	room.shakedByBoomX1()
	var t := aura.create_tween().set_parallel()
	t.tween_property(aura, "scale", Vector2.ONE * 5, 1.5).set_ease(Tween.EASE_IN)
	t.tween_property(aura, "modulate:a", 0.0, 1.5).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(aura.queue_free)
	mark.queue_free()
	Sound.playSoundEffect(SoundEffects.bomb_explosion)

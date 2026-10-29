## QuestGift — ported from src/game/quest/view/QuestGift.js (layout Ccs.QuestGiftWeekly)
## A weekly gift: rotating glow, item icon (105 px high), amount; moves to posTo, jumps to posJumpTo, then shows the
## glow and fades in the basic / reborn / VIP detail. Positions are Cocos world points; the node's origin is the icon.
## _nodeReborn: my RebornArmorial (MINI).
class_name QuestGift
extends BaseNode

var _posTo := Vector2.ZERO
var _posJumpTo := Vector2.ZERO


static func create(id: int, amount: float, posTo: Vector2, posJumpTo: Vector2) -> QuestGift:
	var g := QuestGift.new()
	g._setup(id, amount, posTo, posJumpTo)
	return g


func _init() -> void:
	super()
	syncAllChild(Ccs.QuestGiftWeekly)


func _setup(id: int, amount: float, posTo: Vector2, posJumpTo: Vector2) -> void:
	_posTo = posTo
	_posJumpTo = posJumpTo
	(ui("_layoutDetail") as CanvasItem).modulate.a = 0.0
	var glow: Control = ui("_glow")
	glow.pivot_offset = glow.size * 0.5
	var icon := ItemUtils.getItemImage(id)
	# UIUtils.getInstance().loadTexture resizes the image to the frame
	for n in ["_icon", "_imgCurrency1", "_imgCurrency2", "_imgCurrency3"]:
		Utility.reloadImageTexture(ui(n), icon)
	var iconNode: TextureRect = ui("_icon")
	if iconNode.texture:
		var s := 105.0 / iconNode.texture.get_size().y
		iconNode.size = iconNode.texture.get_size()
		iconNode.pivot_offset = iconNode.size * 0.5
		iconNode.position = -iconNode.pivot_offset
		iconNode.scale = Vector2(s, s)
	(ui("_txtAmount") as Label).text = "x" + MeowUtils.formatNumber(amount, 9, true)
	(ui("_txtCurrecyReborn") as Label).text = "0"
	(ui("_txtCurrecyVIP") as Label).text = "0"
	(ui("_txtCurrecyBasic") as Label).text = MeowUtils.formatNumber(amount, 9, true)
	# reborn: new RebornArmorial(game.userData.getLevelReborn(), MINI)
	var rebornIcon := RebornArmorial.new(int(LobbyModule.getInstance().getMyUserInfo().get("levelReborn", 0)), RebornArmorial.TYPE_MINI)
	(ui("_nodeReborn") as Node).add_child(rebornIcon)


## setPosition(pos) then the move (0.15 s) -> jump (0.36 s, random height 5..50, 3..4 jumps) -> glow -> detail
func startAt(world: Vector2) -> void:
	position = _local(world)
	var glow: Control = ui("_glow")
	var gt := glow.create_tween().set_loops()
	gt.tween_property(glow, "rotation", TAU, 3.5).from(0.0)
	var t := create_tween()
	t.tween_property(self, "position", _local(_posTo), 0.15)
	var start := _local(_posTo)
	var end := _local(_posJumpTo)
	var height := randf_range(5, 50)
	var jumps := randi_range(3, 4)
	t.tween_method(func(k: float):
		var frac := fmod(k * jumps, 1.0)
		var y := height * 4 * frac * (1 - frac)
		position = start.lerp(end, k) - Vector2(0, y), 0.0, 1.0, 0.36)
	t.tween_callback(func(): glow.visible = true)
	t.tween_interval(0.1)
	t.tween_callback(func():
		var d: CanvasItem = ui("_layoutDetail")
		d.create_tween().tween_property(d, "modulate:a", 1.0, 0.2))


func setMainAmount(amount: float) -> void:
	(ui("_txtAmount") as Label).text = MeowUtils.formatNumber(amount, 13, true)


func setBasicAmount(amount: float) -> void:
	(ui("_txtCurrecyBasic") as Label).text = MeowUtils.formatNumber(amount, 13, true)


func setRebornAmount(amount: float) -> void:
	(ui("_txtCurrecyReborn") as Label).text = MeowUtils.formatNumber(amount, 13, true)


func setVIPAmount(amount: float) -> void:
	(ui("_txtCurrecyVIP") as Label).text = MeowUtils.formatNumber(amount, 13, true)


func _local(world: Vector2) -> Vector2:
	var parent := get_parent()
	return GameUtils.toLocal(parent, world) if parent else world

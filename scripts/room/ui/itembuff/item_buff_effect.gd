## ItemBuffEffect — ported from src/game/room/ui/itembuff/ItemBuffEffect.js (layout Ccs.ItemBuffEffect): the big
## buff picture (+ an additive copy) with its description that pops in the middle when I use a buff ("Show" / "Hide").
## The node's origin is the effect centre.
class_name ItemBuffEffect
extends BaseNode

var _isActive := false
var _txtDesc: Label
var _ap: AnimationPlayer


static func create() -> ItemBuffEffect:
	return ItemBuffEffect.new()


func _init() -> void:
	super()
	name = "ItemBuffEffect"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	syncAllChild(Ccs.ItemBuffEffect)
	_txtDesc = ui("_txtDesc")
	_ap = getRootNode().get_node_or_null("AnimationPlayer") as AnimationPlayer
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD  # blend (SRC_ALPHA, ONE)
	(ui("_sprite2") as CanvasItem).material = m


## setData(buff): the buff picture on both sprites, its description ({percent} = the server effect1)
func setData(buff) -> void:
	var itemId: int = buff.getId()
	var tex := ResMgr.getFrame(ItemUtils.getItemImage(itemId))
	(ui("_sprite1") as Sprite2D).texture = tex
	(ui("_sprite2") as Sprite2D).texture = tex
	_txtDesc.modulate.a = 1.0
	_txtDesc.text = getDescription(itemId)


## ItemBuffData.getDescription
static func getDescription(itemId: int) -> String:
	var cfg := ItemsManager.getInstance().getItemConfig(itemId)
	var desc := cfg.getDescription() if cfg else ""  # already localized
	var server: Dictionary = LobbyModule.getInstance().getBuffItemMap().get(itemId, {})
	var effect = server.get("effect1", 0)
	return desc.replace("{percent}", str(effect) + "%").replace("<a>", "").replace("</a>", "")


func hideTextDesc() -> void:
	_txtDesc.create_tween().tween_property(_txtDesc, "modulate:a", 0.0, 0.2)


## playCCSAnimShow(0, callback) / playCCSAnimHide
func playAnimShow(callback: Callable = Callable()) -> void:
	_play("Show", callback)


func playAnimHide(callback: Callable = Callable()) -> void:
	_play("Hide", callback)


func _play(anim: String, callback: Callable) -> void:
	if _ap == null or not _ap.has_animation(anim):
		if callback.is_valid():
			callback.call()
		return
	_ap.play(anim)
	if callback.is_valid():
		_ap.animation_finished.connect(func(_n): callback.call(), CONNECT_ONE_SHOT)


func isActive() -> bool:
	return _isActive


func setIsActive(v: bool) -> void:
	_isActive = v

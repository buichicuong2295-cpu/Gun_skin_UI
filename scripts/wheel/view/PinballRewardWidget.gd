## PinballRewardWidget — ported from src/game/wheel/view/pinball/PinballRewardWidget.js (layout Ccs.PinballRewardWidget)
## A hole's gift on the pinball table (icon + amount x multiple); the grand hole's frame, a light behind the best
## holes. Also the gift that jumps out of a hole. Zero-size node, origin = the gift centre.
class_name PinballRewardWidget
extends BaseNode

var _itemId := 0
var _amount := 0.0
var _multiple := 1
var _imgLightScale := 1.0
var _lightTween: Tween = null


static func create() -> PinballRewardWidget:
	return PinballRewardWidget.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.PinballRewardWidget)
	name = "rewardWidget"
	ui("_imgGrandRewardBg").visible = false
	var light: Control = ui("_imgLight")
	light.visible = false
	_imgLightScale = light.scale.x
	var icon := ui("_imgIcon") as TextureRect
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func showLight(hasAnim: bool = false) -> void:
	var light: Control = ui("_imgLight")
	light.visible = true
	if _lightTween:
		_lightTween.kill()
		_lightTween = null
	light.scale = Vector2.ONE * _imgLightScale
	if hasAnim:
		_lightTween = light.create_tween().set_loops()
		_lightTween.tween_property(light, "scale", Vector2.ONE * _imgLightScale * 1.3, 1.0)
		_lightTween.tween_property(light, "scale", Vector2.ONE * _imgLightScale, 1.0)


func setData(itemId: int, itemAmount: float) -> void:
	_setItemId(itemId)
	_amount = itemAmount
	_setTextAmount(itemId, itemAmount)


## the icon fills the 50 x 50 box (gold buff items 10 px more)
func _setItemId(itemId: int) -> void:
	_itemId = itemId
	var icon := ui("_imgIcon") as TextureRect
	icon.texture = ResMgr.getTexture(ItemUtils.getItemImage(itemId))
	var big := ItemsManager.getInstance().has_method(&"checkFreemodeBuffGoldItem") \
		and ItemsManager.getInstance().checkFreemodeBuffGoldItem(itemId)
	icon.pivot_offset = icon.size * 0.5 if icon.size != Vector2.ZERO else Vector2(25, 25)
	icon.scale = Vector2.ONE * (60.0 / 50.0 if big else 1.0)


func _setTextAmount(itemId: int, amount: float) -> void:
	(ui("_txtAmount") as Label).text = GameUtils.formatTextAmountItem(itemId, amount, 4, false)


func setMultiple(multiple: int) -> void:
	_multiple = multiple
	_setTextAmount(_itemId, _amount * multiple)


func setIsGrandReward() -> void:
	var big := ItemsManager.getInstance().has_method(&"checkFreemodeBuffGoldItem") \
		and ItemsManager.getInstance().checkFreemodeBuffGoldItem(_itemId)
	if not big:
		ui("_imgGrandRewardBg").visible = true
	ui("_imgBg").visible = false


func getItemId() -> int: return _itemId
func getAmount() -> float: return _amount

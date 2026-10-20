## Event22Milestone — ported from src/game/event/event22/view/Event22Milestone.js (Event22Milestone, layout
## Res.ccs_event_event22_Milestone): "N x token -> rewards" row. UIUtils.setContainer(this, _pnl): zero-size node,
## origin = the panel centre. Event22MilestonePool / ItemCellPool reuse is not needed here.
class_name Event22Milestone
extends BaseNode

const HEIGHT := 70.0
const HEIGHT_SPECIAL := 74.0

var _info: EventExchangeData.ExchangeGiftData = null
var _gifts: Array = []  # ItemCell[]
var _tokens: Array = []  # ItemCell[]
var _glowEffect: EffectGlowRect = null
var _pnl: Control
var _txtXValue: Label
var _nodeGifts: Control
var _nodeTokens: Control
var _highLight: Control
var _hideTween: Tween = null


static func create() -> Event22Milestone:
	var m := Event22Milestone.new()
	m.syncAllChild(Res.ccs_event_event22_Milestone)
	m.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(m._rootNode)
	m._pnl = m.ui("_pnl")
	m._txtXValue = m.ui("_txtXValue")
	m._nodeGifts = m.ui("_nodeGifts")
	m._nodeTokens = m.ui("_nodeTokens")
	m._highLight = m.ui("_highLight")
	m._highLight.visible = false
	m._initEffect()
	return m


func _initEffect() -> void:
	if _glowEffect:
		return
	var width := _pnl.size.x
	var height := 65.0
	_glowEffect = EffectGlowRect.create(width, height)
	_pnl.add_child(_glowEffect)
	_glowEffect.position = Vector2(width * 0.5, _pnl.size.y - height * 0.55)
	EventUiUtils.setLocalZOrder(_txtXValue, 1)


func getID() -> int:
	return _info.getID() if _info else -1


func setInfo(info: EventExchangeData.ExchangeGiftData) -> void:
	_info = info
	setGifts(info.getRewards())
	setTokens(info.getTokens())


func _clear(items: Array, node: Control) -> void:
	for item in items:
		if is_instance_valid(item):
			item.queue_free()
	for c in node.get_children():
		c.queue_free()


func setGifts(gifts: Array) -> void:
	_clear(_gifts, _nodeGifts)
	_gifts = []
	for gift in gifts:
		var item := ItemCell.create()
		item.setID(gift.getID())
		item.setAmount(gift.getAmount())
		Event22Utils.formatItemCell(item, Vector2(45, 45))
		_gifts.append(item)
		_nodeGifts.add_child(item)
	EventUiUtils.layoutHorizontal(_gifts, Vector2(0, 20), 40)


## one icon per token unit; specials with 3+ tokens get the highlight frame
func setTokens(tokens: Array) -> void:
	_clear(_tokens, _nodeTokens)
	_tokens = []
	var specialIds := Event22Utils.getSpecialTokenIds()
	var isSpecial := false
	for token in tokens:
		var itemId: int = token.getID()
		isSpecial = specialIds.has(itemId)
		for k in int(token.getAmount()):
			var item := ItemCell.create()
			item.setID(itemId)
			item.setAmount(1)
			item._txtAmount.visible = false
			_tokens.append(item)
			_nodeTokens.add_child(item)
			Event22Utils.formatItemCell(item, Vector2(50, 50))
			item._txtAmount.visible = false
	_highLight.visible = _tokens.size() >= 3 and isSpecial
	EventUiUtils.layoutHorizontal(_tokens, Vector2(-10, 10), 40)


func highLight(xValue: float) -> void:
	_initEffect()
	_glowEffect.highlight3()
	_txtXValue.visible = true
	_txtXValue.text = "x" + MeowUtils.formatNumber(xValue, 7, true)
	if _hideTween:
		_hideTween.kill()
	_hideTween = create_tween()
	_hideTween.tween_interval(3)
	_hideTween.tween_callback(func():
		_txtXValue.visible = false
		_glowEffect.stopHighlight())


func setHeight(height: float) -> void:
	UIUtils.setCocosHeight(_pnl, height)


func getNodeToken() -> Control:
	return _nodeTokens

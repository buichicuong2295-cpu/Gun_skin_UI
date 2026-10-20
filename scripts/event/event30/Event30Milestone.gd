## Event30Milestone — ported from src/game/event/event30/view/Event30Milestone.js (Event30Milestone,
## layout Ccs.Event30Milestone): one exchange gift "N x token -> reward". UIUtils.setContainer(this, _pnl): zero-size
## node, origin = the panel centre. EffectGlowRect is created stopped and never started in JS: not ported.
## Event30MilestonePool (reuse up to 15) is not needed: milestones are created when the mode changes.
class_name Event30Milestone
extends BaseNode

const WIDTH := 240.0
const HEIGHT := 65.0
const HEIGHT_SPECIAL := 74.0

var _info: EventExchangeData.ExchangeGiftData = null
var _tokenId: int = 0
var _pnl: Control
var _imgFx: Control
var _imgGift: Control
var _imgToken: Control
var _txtGift: Label
var _txtToken: Label
var _txtXValue: Label
var _spineFx: EventSpine
var _holderFx: Control
var _hideTween: Tween = null


static func create() -> Event30Milestone:
	var m := Event30Milestone.new()
	m.syncAllChild(Ccs.Event30Milestone)
	m.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(m._rootNode)
	m._pnl = m.ui("_pnl")
	m._imgFx = m.ui("_imgFx")
	m._imgGift = m.ui("_imgGift")
	m._imgToken = m.ui("_imgToken")
	m._txtGift = m.ui("_txtGift")
	m._txtToken = m.ui("_txtToken")
	m._txtXValue = m.ui("_txtXValue")
	m._holderFx = m.ui("_spineFx")
	m._spineFx = EventSpine.attach(m._holderFx, Res.spine_event30_milestone_fx)
	EventUiUtils.setLocalZOrder(m._txtXValue, 1)
	return m


func getID() -> int:
	return _info.getID() if _info else -1


func setInfo(info: EventExchangeData.ExchangeGiftData) -> void:
	_info = info
	setGifts(info.getRewards())
	setTokens(info.getTokens())


func setGifts(gifts: Array) -> void:
	if gifts.is_empty() or not gifts[0]:
		return
	var item = gifts[0]
	Utility.reloadImageTexture(_imgGift, ItemUtils.getItemImage(item.getID()))
	EventUiUtils.fitMin(_imgGift, 55, 55)
	_txtGift.text = "x" + MeowUtils.formatNumber(item.getAmount(), 4, true)


func setTokens(tokens: Array) -> void:
	if tokens.is_empty() or not tokens[0]:
		return
	var item = tokens[0]
	var itemId: int = item.getID()
	Utility.reloadImageTexture(_imgToken, ItemUtils.getItemImage(itemId))
	EventUiUtils.fitMin(_imgToken, 60, 60)
	_txtToken.text = "x" + MeowUtils.formatNumber(item.getAmount(), 3, true)
	var res: Dictionary = Event30Utils.TokenResouces.get(itemId, {})
	Utility.reloadImageTexture(_imgFx, res.get("frame_fx", "event30_fx_gift_green.png"))
	_tokenId = itemId


func highLight(xValue: float) -> void:
	_imgFx.visible = true
	_txtXValue.text = "x" + MeowUtils.formatNumber(xValue, 7, true)
	_txtXValue.visible = xValue > 1
	_holderFx.visible = true
	_spineFx.setAnimation(0, Event30Utils.getMilestoneFxAnimationName(_tokenId), true)
	if _hideTween:
		_hideTween.kill()
	_hideTween = create_tween()
	_hideTween.tween_interval(3)
	_hideTween.tween_callback(func():
		_imgFx.visible = false
		_txtXValue.visible = false
		_holderFx.visible = false)


func setHeight(_height: float) -> void:
	pass


func getNodeToken() -> Control:
	return _imgToken

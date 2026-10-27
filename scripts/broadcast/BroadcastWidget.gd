## BroadcastWidget — ported from src/game/broadcast/view/BroadcastWidget.js (BroadcastWidgetBehavior +
## BroadcastWidget1/2/3, layouts Ccs.BroadcastWidget1/2/3)
## Scrolls the message right to left (left to right for RTL) inside the clipping `_pnlBroadcast`, fades in / out at
## both ends. The 3 JS classes only differ in their layout, MEMBER_ID and SPEED, so they are one class here built
## by create(widgetType):
##   NORMAL (1)    BroadcastWidget1: not a member, or a rank below Than Long
##   CON_BANG (2)  BroadcastWidget2: Con Bang (MEMBER_ID 7), slower
##   THAN_LONG (3) BroadcastWidget3: Than Long (MEMBER_ID 6), slower
## TODO(member-ship): MemberShipNameEffect is not ported. The JS bakes the member name into a sprite slot
## (`<custom/>`) and runs a shader on it (Than Long diamond foil, Con Bang light sweep); here the name is only
## wrapped in a <font> tag with the rank's name colour + outline (MemberShipNameEffect.CONFIG / OUTLINE).
class_name BroadcastWidget
extends BaseNode

const LAYOUTS := {
	BroadcastData.WIDGET.NORMAL: Ccs.BroadcastWidget1,
	BroadcastData.WIDGET.CON_BANG: Ccs.BroadcastWidget2,
	BroadcastData.WIDGET.THAN_LONG: Ccs.BroadcastWidget3,
}
## MemberShipNameEffect.CONFIG[memberId].nameColor
const NAME_COLORS := {
	MemberShipConstants.MEMBER_ID.THAN_LONG: "#FFFFFF",
	MemberShipConstants.MEMBER_ID.CON_BANG: "#A0E9ED",
}
## MemberShipNameEffect.OUTLINE
const NAME_OUTLINE := "#000000,2"
const FADE_TIME := 0.2

var widgetType: int = BroadcastData.WIDGET.NORMAL
## MEMBER_SHIP_CONSTANTS.MEMBER_ID of the rank using this widget (name effect); 0 = normal bar
var MEMBER_ID := 0
## px/s the text crosses the bar; member widgets are slower to show the name effect
var SPEED := BroadcastData.SPEED

var _txtBroadcast: HtmlText = null
var _broadcastData: BroadcastData = null
var _onDoneCallback := Callable()
var _tween: Tween = null
var _moveTween: Tween = null


## BroadcastWidget1/2/3.create(): type BroadcastData.WIDGET
static func create(type: int = BroadcastData.WIDGET.NORMAL) -> BroadcastWidget:
	return BroadcastWidget.new(type)


func _init(type: int = BroadcastData.WIDGET.NORMAL) -> void:
	super()
	widgetType = type if LAYOUTS.has(type) else BroadcastData.WIDGET.NORMAL
	name = "BroadcastWidget%d" % widgetType
	match widgetType:
		BroadcastData.WIDGET.CON_BANG:
			MEMBER_ID = MemberShipConstants.MEMBER_ID.CON_BANG
			SPEED = BroadcastData.SPEED_MEMBER
		BroadcastData.WIDGET.THAN_LONG:
			MEMBER_ID = MemberShipConstants.MEMBER_ID.THAN_LONG
			SPEED = BroadcastData.SPEED_MEMBER
	syncAllChild(LAYOUTS[widgetType])
	_txtBroadcast = ui("_txtBroadcast") as HtmlText
	(ui("_pnlBroadcast") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# TXT_FISH_BROADCAST is plain text without colour tags, yellow like the old ccui.Text
	_txtBroadcast.setDefaultFontColor(Color.YELLOW)


## MemberShipNameEffect.hasEffect(MEMBER_ID)
func hasNameEffect() -> bool:
	return NAME_COLORS.has(MEMBER_ID)


## buildMessage(data): a rank with a name effect gets its name decorated, a normal bar keeps the server string
func buildMessage(data: BroadcastData) -> String:
	if not hasNameEffect():
		return data.getMessage()
	return data.getMessage(_nameDecorator())


## the JS bakes the name into a `<custom/>` sprite slot to run the rank shader on it; RichTextLabel cannot hold a
## per-span shader, so only the colour + outline of the baked name are kept
func _nameDecorator() -> Callable:
	return func(playerName: String) -> String:
		return "<font color=%s outline=%s>%s</font>" % [NAME_COLORS[MEMBER_ID], NAME_OUTLINE, playerName]


## show(data, onDone) -> showBroadcast (CanvasItem.show is native): onDone(widget) is called once the text has left the bar and faded out
func showBroadcast(data: BroadcastData, onDone: Callable = Callable()) -> void:
	_broadcastData = data
	_onDoneCallback = onDone
	_txtBroadcast.setString(buildMessage(data))
	_killTweens()

	var width := getMessageWidth()
	_txtBroadcast.position.x = _getStartPositionX(width)
	modulate.a = 0.0
	visible = true
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, FADE_TIME)

	# from beyond the right edge until fully past the left one; the time follows the speed so a short message does
	# not crawl slower than a long one. RTL reads right to left, so the text scrolls the other way.
	var distance := GameUtils.getWinSize(self).x + width
	var dx := distance if GC.DEFAULT_LANGUAGE == LangsConfig.SA else -distance
	_moveTween = _txtBroadcast.create_tween()
	_moveTween.tween_property(_txtBroadcast, "position:x", _txtBroadcast.position.x + dx, distance / SPEED)
	_moveTween.tween_callback(_onBroadcastDone)


## BroadcastLayer._prewarm: text laid out and drawn inside the bar, all but invisible (alpha 1/255, an alpha 0 item is
## not drawn), until hideBroadcast
func prewarmText(text: String) -> void:
	_txtBroadcast.setString(text)
	_txtBroadcast.position.x = 0.0
	modulate.a = 1.0 / 255.0
	visible = true


## the real width of the running message
func getMessageWidth() -> float:
	return _txtBroadcast.getRealContentSize().x


func _getStartPositionX(width: float) -> float:
	return -width if GC.DEFAULT_LANGUAGE == LangsConfig.SA else GameUtils.getWinSize(self).x


func isShowing() -> bool:
	return _broadcastData != null


## hide -> hideBroadcast (CanvasItem.hide is native)
func hideBroadcast() -> void:
	if not is_instance_valid(self):
		return
	_killTweens()
	visible = false
	_broadcastData = null
	_onDoneCallback = Callable()


func _killTweens() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if _moveTween:
		_moveTween.kill()
		_moveTween = null


func _onBroadcastDone() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	_tween.tween_callback(func():
		visible = false
		var callback := _onDoneCallback
		_broadcastData = null
		_onDoneCallback = Callable()
		if callback.is_valid():
			callback.call(self))

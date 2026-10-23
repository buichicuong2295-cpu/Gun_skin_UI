## EndlessBossOfferIcon — ported from src/game/endless-boss/view/home/EndlessBossOfferIcon.js (layout
## Ccs.EndlessBossOfferIcon) The boss offer icon of the boss lobby (only while an offer contract is active; a tap opens
## EndlessBossOfferPopup, closing it keeps the icon until the offer expires): the countdown to offer.expiresAtMillis,
## expired -> expiredCallback (the lobby drops the icon). Same pattern as ProphecyOfferIcon.
class_name EndlessBossOfferIcon
extends BaseNode

var _offer: Dictionary = {}
var _remainSeconds := 0
var _expiredCallback: Callable = Callable()
var _timer: Timer = null


static func create(offer: Dictionary, scale_: float = 1.0) -> EndlessBossOfferIcon:
	var icon := EndlessBossOfferIcon.new()
	icon.syncAllChild(Ccs.EndlessBossOfferIcon)
	var root: Control = icon.ui("_root")
	root.scale = Vector2.ONE * scale_
	icon.custom_minimum_size = root.size * scale_
	icon.size = root.size * scale_
	icon.pivot_offset = icon.size * 0.5
	root.position = Vector2.ZERO
	root.pivot_offset = Vector2.ZERO
	icon.name = "EndlessBossOfferIcon"
	icon._offer = offer
	icon._initState()
	GameUtils.initPressableWidget(root, icon._onClicked)
	return icon


func setExpiredCallback(callback: Callable) -> void:
	_expiredCallback = callback


func _initState() -> void:
	_remainSeconds = ProphecyOfferIcon.remainSecondsOf(_offer)
	_updateTimeText()
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_tickCountdown)
	_timer.autostart = true
	add_child(_timer)


func _onClicked() -> void:
	if _remainSeconds <= 0:
		return
	EndlessBossOfferPopup.showPopup(_offer)


func _tickCountdown() -> void:
	_remainSeconds = maxi(0, _remainSeconds - 1)
	_updateTimeText()
	if _remainSeconds > 0:
		return
	_timer.stop()
	if _expiredCallback.is_valid():
		_expiredCallback.call(self)


func _updateTimeText() -> void:
	(ui("_txtTime") as Label).text = TimeUtil.formatCountdownTime(_remainSeconds)


func getOffer() -> Dictionary: return _offer
func getRemainSeconds() -> int: return _remainSeconds

## ProphecyOfferIcon — ported from src/game/prophecy/view/ProphecyOfferIcon.js (layout
## Ccs.ProphecyOfferIcon). The Xin Xam offer icon of ProphecyLayer: the countdown to the server's
## offer.expiresAtMillis; a tap opens the quick pay popup (ProphecyOfferPopup, from flow MANUAL).
## Zero-size node, origin = the icon centre.
class_name ProphecyOfferIcon
extends BaseNode

var _offer: Dictionary = {}
var _remainSeconds := 0
var _root: Control
var _imgThemeIcon: Control
var _txtTime: Label
var _timer: Timer = null


static func create(offer: Dictionary) -> ProphecyOfferIcon:
	var icon := ProphecyOfferIcon.new()
	ProphecyWidgets._build(icon, Ccs.ProphecyOfferIcon)
	icon.name = "ProphecyOfferIcon"
	icon._offer = offer
	icon._root = icon.ui("_root")
	icon._imgThemeIcon = icon.ui("_imgThemeIcon")
	icon._txtTime = icon.ui("_txtTime")
	icon._initState()
	icon._initEvents()
	return icon


## the pedestal (_imgBgr, icon_offer.png) is shared by the themes; the theme icon is _imgThemeIcon over it
func _initState() -> void:
	Utility.reloadImageTexture(_imgThemeIcon, ProphecyThemeUtils.getOfferIcon())
	var posPercent := ProphecyThemeUtils.getOfferIconPositionPercent()
	EventUiUtils.setPos(_imgThemeIcon, Vector2(_root.size.x * posPercent.x, _root.size.y * posPercent.y))
	_remainSeconds = ProphecyOfferIcon.remainSecondsOf(_offer)
	_updateTimeText()
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_tickCountdown)
	_timer.autostart = true
	add_child(_timer)


## the seconds to offer.expiresAtMillis (0 when past)
static func remainSecondsOf(offer: Dictionary) -> int:
	var nowMs := Time.get_unix_time_from_system() * 1000.0
	return maxi(0, ceili((float(offer.get("expiresAtMillis", 0)) - nowMs) / 1000.0))


func _initEvents() -> void:
	GameUtils.initPressableWidget(_root, _onClicked)


func _onClicked() -> void:
	if _remainSeconds <= 0:
		return
	var parent := get_parent()
	if parent == null or parent.get_node_or_null(NodePath(ProphecyOfferPopup.POPUP_NAME)):
		return
	var popup := ProphecyOfferPopup.create(_offer, ProphecyManager.FROM_FLOW.MANUAL)
	if popup == null:
		return
	# POPUP_ZORDER (showLayer), not the JS addChild(popup, 1000): Godot sorts z over the whole canvas, so 1000 put the
	# offer above every popup it opens (the ZLP pay confirm, informs at POPUP_ZORDER) - the JS b4df9a7cfd bug class.
	# The last child of ProphecyLayer at its children's top z already draws above them.
	PopupManager.showLayer(popup, ProphecyOfferPopup.POPUP_NAME, parent)


func _tickCountdown() -> void:
	_remainSeconds = maxi(0, _remainSeconds - 1)
	_updateTimeText()


func _updateTimeText() -> void:
	_txtTime.text = TimeUtil.formatCountdownTime(_remainSeconds)


func getRemainSeconds() -> int:
	return _remainSeconds

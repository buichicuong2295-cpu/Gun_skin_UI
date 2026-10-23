## NocIndexOfferIcon — ported from src/game/mini-game/menu/nocindex/view/offer/NocIndexOfferIcon.js
## (layout Ccs.NocIndexOfferIcon, the `_iconOffer` node of NocIndexPopup — deck slide 12): the character + the
## countdown; a tap opens NocIndexOfferPopup (a 1st-pay offer goes straight to the funding tab). Hidden without an
## offer / once it ran out / during the tutorial; listens to OfferUpdated and refreshes every second. The scene calls
## setTabAllowed (only the market tab) and lays it beside the header timer (setOnVisibleChanged). The copy inside the
## funding tab (setFundingMode) shows `_panelCandle` and is not tappable.
## Zero-size node, origin = the icon centre (the `_root` panel is centred on it).
class_name NocIndexOfferIcon
extends BaseNode

const NAME := "NocIndexOfferIcon"
const ICON_1ST := "icons/icon_1stpay.png"
const ICON_REPAY := "icons/icon_repay.png"
const LIGHT_ROUND_TIME := 6.0  # s for one turn of _imgLight1
const CANDLE_MAX_CHAR := 4

var _tabAllowed := true
var _fundingMode := false
var _candleAmount := 0.0
var _isRepay = null  # the variant drawn; null = not yet
var _onVisibleChanged: Callable = Callable()
var _lastShown = null  # shown at the last _refresh; null = never refreshed
var _secTimer := 0.0
var _lightTween: Tween = null


static func adoptFrom(placeholder: Control) -> NocIndexOfferIcon:
	var icon := NocIndexOfferIcon.new()
	EventUiUtils.adopt(icon, placeholder)
	NocIndexUi.preferOwnNodes(icon)
	icon._initIcon()
	return icon


## a free-standing icon (e.g. the funding tab copy)
static func create() -> NocIndexOfferIcon:
	var icon := NocIndexOfferIcon.new()
	icon.syncAllChild(Ccs.NocIndexOfferIcon)
	NocIndexUi.preferOwnNodes(icon)
	icon.name = NAME
	icon._initIcon()
	return icon


## true when an offer runs and the tutorial does not (the deck: no offer during the tutorial)
static func shouldShow() -> bool:
	return NocIndexManager.getInstance().getOffer() != null and not NocIndexData.getInstance().isTutorialActive()


func _initIcon() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	NocIndexUi.pressable(ui("_root"), _onClicked)
	if hasUi("_panelCandle"):
		(ui("_panelCandle") as Control).visible = false
	visible = false


## the root panel's size (the JS widget takes it as its content size)
func getIconSize() -> Vector2:
	return (ui("_root") as Control).size if hasUi("_root") else Vector2.ZERO


func _ready() -> void:
	EventBus.addListenerToNode(self, NocIndexConstants.Event.OfferUpdated, func(_d): _refresh())
	if hasUi("_imgLight1"):
		var light: Control = ui("_imgLight1")
		_lightTween = light.create_tween().set_loops()
		_lightTween.tween_property(light, "rotation", TAU, LIGHT_ROUND_TIME).from(0.0)
	_refresh()


func _process(dt: float) -> void:
	_secTimer += dt
	if _secTimer >= 1.0:
		_secTimer = 0
		_refresh()


func setTabAllowed(allowed: bool) -> void:
	_tabAllowed = allowed
	_refresh()


## cb(shown) whenever the icon shows / hides
func setOnVisibleChanged(cb: Callable) -> void:
	_onVisibleChanged = cb


## true = the icon inside the funding tab
func setFundingMode(enabled: bool) -> void:
	_fundingMode = enabled
	if hasUi("_root"):
		(ui("_root") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE if enabled else Control.MOUSE_FILTER_STOP
	setCandleAmount(_candleAmount)


## the offer candles of the pack picked on the funding tab; 0 hides `_panelCandle`
func setCandleAmount(amount: float) -> void:
	_candleAmount = amount if amount > 0 else 0.0
	if not hasUi("_panelCandle"):
		return
	var show := _fundingMode and _candleAmount > 0
	(ui("_panelCandle") as Control).visible = show
	if show and hasUi("_txtMainAmount"):
		(ui("_txtMainAmount") as Label).text = GameUtils.formatTextAmountItem(NocIndexConstants.CandleItemId,
			_candleAmount, CANDLE_MAX_CHAR)


func _refresh() -> void:
	var offer: NocIndexOfferData = NocIndexManager.getInstance().getOffer() if _tabAllowed and shouldShow() else null
	visible = offer != null
	if _lastShown != (offer != null):
		_lastShown = offer != null
		if _onVisibleChanged.is_valid():
			_onVisibleChanged.call(_lastShown)
	if offer == null:
		return
	_applyVariant(offer.isRepay())
	(ui("_txtTime") as Label).text = TimeUtil.formatCountdownTime(ceilf(offer.getRemainMs() / 1000.0))


## the 1st-pay / repay picture (two sizes: the layout fixes the 1st-pay one -> the texture's own size, same centre)
func _applyVariant(isRepay: bool) -> void:
	if _isRepay == isRepay or not hasUi("_imgIcon"):
		return
	_isRepay = isRepay
	var img: TextureRect = ui("_imgIcon")
	var tex := ResMgr.getFrame(ICON_REPAY if isRepay else ICON_1ST)
	if tex == null:
		return
	var c := img.position + img.size * 0.5
	img.texture = tex
	img.size = tex.get_size()
	img.pivot_offset = img.size * 0.5
	img.position = c - img.size * 0.5


## a 1st-pay offer: the funding tab (where it is paid); a repay one: the offer popup
func _onClicked() -> void:
	if _fundingMode:
		return
	var offer := NocIndexManager.getInstance().getOffer()
	if offer and not offer.isRepay():
		var scene = NocIndexManager.getInstance().getScene()
		if is_instance_valid(scene) and scene.has_method(&"_switchTab"):
			scene._switchTab(NocIndexConstants.Tab.FUNDING)
			return
	NocIndexOfferPopup.showOffer(NocIndexOfferPopup.FROM_ICON)

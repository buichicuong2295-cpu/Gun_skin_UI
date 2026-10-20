## BroadcastLayer — ported from src/game/broadcast/view/BroadcastLayer.js (layout Res.broadcast_layer)
## Scrolling message bar near the top; every frame pulls the next BroadcastData from BroadcastManager when the
## interval has passed. Plain messages use _txtBroadcast, rich ones (slot3 / poker / pegasus) a CustomRichText.
## Added by LobbyScene / RoomScene / PokerScene (_addBroadcastLayer).
class_name BroadcastLayer
extends BaseNode

const RICH_TEXT_TYPES := [BroadcastData.TYPE.SLOT3, BroadcastData.TYPE.POKER, BroadcastData.TYPE.PEGASUS]
const RICH_SIZE := Vector2(1800, 55)

var _richTxtBroadcast: CustomRichText = null
var _tween: Tween = null
var _moveTween: Tween = null


func _init() -> void:
	super()
	name = "BroadcastLayer"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	syncAllChild(Res.broadcast_layer)
	visible = false
	var txt: Label = ui("_txtBroadcast")
	txt.autowrap_mode = TextServer.AUTOWRAP_OFF  # ignoreContentAdaptWithSize(true)
	Utility.setTextColor(txt, Color.YELLOW)
	var pnl: Control = ui("_pnlBroadcast")
	pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_initRichTextBroadcast()


func _initRichTextBroadcast() -> void:
	_richTxtBroadcast = CustomRichText.create("", RICH_SIZE, Utility.getDefaultFont(), 35, Color.WHITE,
		CustomRichText.Align.LEFT, CustomRichText.Align.MIDDLE)
	_richTxtBroadcast.name = "_richTxtBroadcast"
	_richTxtBroadcast.visible = false
	_richTxtBroadcast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(ui("_pnlBroadcast") as Control).add_child(_richTxtBroadcast)


## onEnter
func _enter_tree() -> void:
	BroadcastManager.getInstance().setBroadcastLayer(self)
	BroadcastNetworkManager.getInstance().addDelegate(self)


## onExit
func _exit_tree() -> void:
	if BroadcastManager.getInstance().getBroadcastLayer() == self:
		BroadcastManager.getInstance().setBroadcastLayer(null)
	BroadcastNetworkManager.getInstance().removeDelegate(self)


## turningPos(dx, dy): Cocos offset of the bar
func turningPos(dx: float, dy: float) -> void:
	var bgr: Control = ui("_imgBgr")
	bgr.position += Vector2(dx, -dy)


func _process(_dt: float) -> void:
	var manager := BroadcastManager.getInstance()
	if manager.canBroadcast():
		var b := manager.getBroadcast()
		if b:
			broadcast(b.getMessage(), b.getType())
			manager.broadcast()


## _reset: text at the right edge (left edge for SA), layer transparent
func _reset(node: Control, width: float) -> void:
	var pnl: Control = ui("_pnlBroadcast")
	var win := GameUtils.getWinSize(self)
	var x := -width if GC.DEFAULT_LANGUAGE == LangsConfig.SA else win.x
	node.position = Vector2(x, pnl.size.y * 0.5 - node.size.y * 0.5)
	modulate.a = 0.0


func broadcast(message: String, type: int = -1) -> void:
	if message == "":
		return
	var txt: Label = ui("_txtBroadcast")
	var node: Control
	var width: float
	if type in RICH_TEXT_TYPES:
		txt.visible = false
		_richTxtBroadcast.visible = true
		_richTxtBroadcast.setString(message)
		_richTxtBroadcast.size = RICH_SIZE
		node = _richTxtBroadcast
		width = RICH_SIZE.x
	else:
		txt.visible = true
		_richTxtBroadcast.visible = false
		txt.text = message
		txt.size = txt.get_combined_minimum_size()
		node = txt
		width = txt.size.x
	if _moveTween:
		_moveTween.kill()
	_reset(node, width)
	visible = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	var win := GameUtils.getWinSize(self)
	var dx := win.x + width if GC.DEFAULT_LANGUAGE == LangsConfig.SA else -win.x - width
	_moveTween = node.create_tween()
	_moveTween.tween_property(node, "position:x", node.position.x + dx, BroadcastData.DURATION)
	_moveTween.tween_callback(onBroadCastDone)


func onBroadCastDone() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.2)
	_tween.tween_callback(func(): visible = false)

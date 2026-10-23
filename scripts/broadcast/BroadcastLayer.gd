## BroadcastLayer — ported from src/game/broadcast/view/BroadcastLayer.js (layout Ccs.BroadcastLayer)
## Scrolling message bar near the top; every frame pulls the next BroadcastData from BroadcastManager when the
## interval has passed and runs it on the BroadcastWidget of the shooter's member rank (normal / Con Bang /
## Than Long). Added by LobbyScene / RoomScene / PokerScene (_addBroadcastLayer).
class_name BroadcastLayer
extends BaseNode

## Dictionary[int, BroadcastWidget], key BroadcastData.WIDGET
var _widgets: Dictionary = {}
## the widget scrolling now, null when idle
var _activeWidget: BroadcastWidget = null


func _init() -> void:
	super()
	name = "BroadcastLayer"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	syncAllChild(Ccs.BroadcastLayer)


## _getWidget(widgetType): a widget is only built the first time its rank broadcasts; most sessions never see a
## Than Long / Con Bang broadcast, so the 3 are not built upfront
func _getWidget(widgetType: int) -> BroadcastWidget:
	if _widgets.has(widgetType):
		return _widgets[widgetType]
	var widget := BroadcastWidget.create(widgetType)
	(ui("_nodeBroadcast") as Control).add_child(widget)
	_widgets[widgetType] = widget
	return widget


## onEnter
func _enter_tree() -> void:
	BroadcastManager.getInstance().setBroadcastLayer(self)
	BroadcastNetworkManager.getInstance().addDelegate(self)


## onExit
func _exit_tree() -> void:
	if BroadcastManager.getInstance().getBroadcastLayer() == self:
		BroadcastManager.getInstance().setBroadcastLayer(null)
	BroadcastNetworkManager.getInstance().removeDelegate(self)


## turningPos(dx, dy): Cocos offset of the bar (y up)
func turningPos(dx: float, dy: float) -> void:
	var node: Control = ui("_nodeBroadcast")
	node.position += Vector2(dx, -dy)


func _process(_dt: float) -> void:
	var manager := BroadcastManager.getInstance()
	if manager.canBroadcast():
		var b := manager.getBroadcast()
		if b:
			broadcast(b)
			manager.broadcast()


func broadcast(data: BroadcastData) -> void:
	if data == null or not data.hasMessage():
		return
	var widget := _getWidget(BroadcastData.getWidgetType(data.getMembershipId()))
	# the next broadcast is due before the old one finished: cut it, two bars must not overlap
	if _activeWidget and _activeWidget != widget:
		_activeWidget.hideBroadcast()
	_activeWidget = widget
	widget.showBroadcast(data, _onWidgetDone)


func getActiveWidget() -> BroadcastWidget:
	return _activeWidget


func _onWidgetDone(widget: BroadcastWidget) -> void:
	if _activeWidget == widget:
		_activeWidget = null

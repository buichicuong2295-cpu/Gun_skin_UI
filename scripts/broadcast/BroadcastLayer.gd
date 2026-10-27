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


## Godot only: the 3 widgets are built and their text drawn once, invisible, when the layer is added (_prewarm):
## a bar appearing the first time cost 5-14 ms + a 21 ms frame on PC (widget built, new glyphs rasterized into the
## font cache, outlines too), ~10x that on a Galaxy A10, every new name a ~30 ms frame there
## (tests/scene/test_broadcast_perf.gd)
const PREWARM_TEXT := ("AĂÂBCDĐEÊGHIKLMNOÔƠPQRSTUƯVXYZ aăâbcdđeêghiklmnoôơpqrstuưvxyz ÀÁẢÃẠẰẮẲẴẶẦẤẨẪẬÈÉẺẼẸỀẾỂỄỆÌÍỈĨỊ"
	+ "ÒÓỎÕỌỒỐỔỖỘỜỚỞỠỢÙÚỦŨỤỪỨỬỮỰỲÝỶỸỴ àáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ "
	+ "FJWfjw 0123456789 .,:;!?-_+*/()[]{}@#$%&='\"~^|")
const PREWARM_MEMBERSHIP := {
	BroadcastData.WIDGET.NORMAL: 0,
	BroadcastData.WIDGET.CON_BANG: MemberShipConstants.MEMBER_ID.CON_BANG,
	BroadcastData.WIDGET.THAN_LONG: MemberShipConstants.MEMBER_ID.THAN_LONG,
}


func _ready() -> void:
	_prewarm.call_deferred()


func _prewarm() -> void:
	var warming: Array[BroadcastWidget] = []
	for type in PREWARM_MEMBERSHIP:
		var w := _getWidget(type)
		if w.isShowing():
			continue
		var d := BroadcastData.new()
		d.initTypeFish(PREWARM_TEXT, RoomConstants.FishType.DRAGON, 1234567890, 3, PREWARM_MEMBERSHIP[type])
		w.prewarmText(w.buildMessage(d) + " " + PREWARM_TEXT)  # plain text style too
		warming.append(w)
	if warming.is_empty():
		return
	await RenderingServer.frame_post_draw  # drawn once: the outline glyphs are rasterized at draw time
	for w in warming:
		if is_instance_valid(w) and not w.isShowing():
			w.hideBroadcast()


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

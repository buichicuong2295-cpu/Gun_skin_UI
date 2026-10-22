## CheatAssistiveTouchWidget — ported from src/game/cheat/views/CheatAssistiveTouch.js (layout
## Ccs.CheatAssistiveTouchWidget)
## The floating dev button of non-live builds (CheatModule.initAssistiveTouch puts it on a CanvasLayer above every
## screen): drag it anywhere (kept inside the window, the position is remembered), tap = a small menu: Cheat (the
## cheat menu), Test UI, debug flag, and in a room: add bot / fish percent (the room chat's fish cheat tab).
## A clock (mm:ss of the server time) sits above the button (below it at the top of the window).
## Not ported (Cocos / native tooling): Log layer / fr.Debugger (shows a toast), hot reload (Godot editor reloads
## scripts itself), send log to Telegram (toast), NodeInspector ("Inspect": Godot's remote scene tree in the editor
## replaces it; toast).
class_name CheatAssistiveTouchWidget
extends BaseNode

const DRAG_THRESHOLD := 5.0

var _isDragging := false
var _pressed := false
var _startTouchPosition := Vector2.ZERO  # global, at press
var _startWidgetPosition := Vector2.ZERO
var _showMenu := false
var _debugMode := false
var _clockTimer := 0.0


static func create() -> CheatAssistiveTouchWidget:
	return CheatAssistiveTouchWidget.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.CheatAssistiveTouchWidget)
	name = "CheatAssistiveTouchWidget"
	_initUI()
	_initTouchEventListener()


func _initUI() -> void:
	(ui("_nodeMenu") as Control).visible = false
	updateDebugState()
	(ui("_txtLogLayer") as Label).text = "Log Layer"
	(ui("_btnHotReload") as Control).visible = false  # ck.isWinSimulator: the Godot editor reloads scripts
	(ui("_btnSendLog") as Control).visible = true


func _process(delta: float) -> void:
	_clockTimer += delta
	if _clockTimer >= 0.1:
		_clockTimer = 0
		_runClock()


func _initTouchEventListener() -> void:
	_isDragging = false
	var root: Control = ui("_root")
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(onTouched)
	for pair in [["_btnCheat", _onBtnCheatPressed], ["_btnLogLayer", _onBtnLogLayerPressed], ["_btnDebug", _onBtnDebugPressed],
			["_btnTestUI", _onBtnTestUIPressed], ["_btnSendLog", _onBtnSendLog], ["_btnAddBot", _onBtnAddBotPressed],
			["_btnShowFishPercent", _onBtnShowFishPercentPressed], ["_btnInspectElement", _onBtnInspectElementPressed]]:
		var btn: Control = ui(pair[0])
		CheatMenuUtils.onTap(btn, pair[1])
		btn.mouse_filter = Control.MOUSE_FILTER_STOP  # the tap stays on the button (not the drag handle)
		_setIgnore(btn)
	(ui("_imgBgrMenu") as Control).mouse_filter = Control.MOUSE_FILTER_STOP  # taps on the menu background stay there


func _setIgnore(n: Node) -> void:
	for c in n.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_setIgnore(c)


func updateDebugState() -> void:
	(ui("_checkboxDebugMode") as Control).visible = _debugMode


## drag the button (move > 5 px), or a tap -> onClicked
func onTouched(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (event as InputEventMouseButton).global_position
		if event.pressed:
			_onBegan(pos)
		elif _pressed:
			_onEnded(pos)
	elif event is InputEventScreenTouch:
		pos = (event as InputEventScreenTouch).position
		if event.pressed:
			_onBegan(pos)
		elif _pressed:
			_onEnded(pos)
	elif event is InputEventMouseMotion and _pressed:
		_onMoved((event as InputEventMouseMotion).global_position)
	elif event is InputEventScreenDrag and _pressed:
		_onMoved((event as InputEventScreenDrag).position)


func _onBegan(pos: Vector2) -> void:
	_pressed = true
	_isDragging = false
	_startTouchPosition = pos
	_startWidgetPosition = position


func _onMoved(pos: Vector2) -> void:
	if _startTouchPosition.distance_to(pos) > DRAG_THRESHOLD:
		_isDragging = true
	if _isDragging:
		position = _startWidgetPosition + (pos - _startTouchPosition)


func _onEnded(pos: Vector2) -> void:
	_pressed = false
	if not _isDragging:
		onClicked()
	else:
		_isDragging = false
		updatePosition(_startWidgetPosition + (pos - _startTouchPosition))


func _winSize() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else BaseNode.DESIGN_SIZE


## keep the button inside the window; the clock goes below the button near the top
func updatePosition(p: Vector2) -> void:
	var root: Control = ui("_root")
	var win := _winSize()
	p.x = clampf(p.x, root.size.x * 0.5, win.x - root.size.x * 0.5)
	p.y = clampf(p.y, root.size.y * 0.5, win.y - root.size.y * 0.5)
	position = p
	var clock: Label = ui("_txtClock")
	var touch: Control = ui("_nodeTouch")
	var cocosY := -10.0 if p.y <= root.size.y * 0.5 + 40 else 65.0  # y up, in _nodeTouch
	clock.position.y = touch.size.y - cocosY - clock.size.y * 0.5
	CheatModule.getInstance().setAssistiveTouchPosition(p)


func showMenu() -> void:
	_showMenu = true
	(ui("_nodeMenu") as Control).visible = true
	var inRoom := RoomScene.instance != null and is_instance_valid(RoomScene.instance)
	(ui("_btnAddBot") as Control).visible = inRoom
	(ui("_btnShowFishPercent") as Control).visible = inRoom


func hideMenu() -> void:
	_showMenu = false
	(ui("_nodeMenu") as Control).visible = false
	position = CheatModule.getInstance().getAssistiveTouchPosition()


func isMenuShown() -> bool:
	return _showMenu


## a release anywhere but on the button hides the menu (after the menu buttons got their tap)
func _input(event: InputEvent) -> void:
	if not _showMenu or not visible:
		return
	var released: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed) \
		or (event is InputEventScreenTouch and not event.pressed)
	if not released:
		return
	var p: Vector2 = event.global_position if event is InputEventMouseButton else event.position
	if not (ui("_nodeTouch") as Control).get_global_rect().has_point(p):
		hideMenu.call_deferred()


func onClicked() -> void:
	if _showMenu:
		hideMenu()
		return
	showMenu()
	# move the widget so the whole menu is inside the window
	var bgr: Control = ui("_imgBgrMenu")
	var rect := bgr.get_global_rect()
	var win := _winSize()
	var d := Vector2.ZERO
	if rect.position.x < 0:
		d.x = -rect.position.x
	elif rect.end.x > win.x:
		d.x = win.x - rect.end.x
	if rect.position.y < 0:
		d.y = -rect.position.y
	elif rect.end.y > win.y:
		d.y = win.y - rect.end.y
	position += d


func _onBtnCheatPressed() -> void:
	hideMenu()
	CheatModule.getInstance().showView()


func _onBtnTestUIPressed() -> void:
	hideMenu()
	CheatModule.getInstance().showTestUIView()


func _onBtnSendLog() -> void:
	CheatModule.getInstance().sendTelegramLog()


func _onBtnAddBotPressed() -> void:
	if RoomScene.instance != null and is_instance_valid(RoomScene.instance):
		BotFreemodeManager.getInstance().addBotImmediately()


func _onBtnShowFishPercentPressed() -> void:
	if RoomScene.instance != null and is_instance_valid(RoomScene.instance):
		RoomModule.getInstance().showGuiChat()


## NodeInspector (Cocos node picker / property editor): use the Godot editor's remote scene tree
func _onBtnInspectElementPressed() -> void:
	GuiSystemToast.showSystemToast("Inspect: use the Godot editor (Remote scene tree)")


## Logger.ENABLED toggle (CheatModule.debugMode): kept as a flag, Godot prints always reach the console
func _onBtnDebugPressed() -> void:
	_debugMode = not _debugMode
	NotificationLayer.getInstance().notifyBot("DEBUG MODE: " + ("ON" if _debugMode else "OFF"))
	updateDebugState()


## LogLayer / fr.Debugger are not ported
func _onBtnLogLayerPressed() -> void:
	GuiSystemToast.showSystemToast("Log layer: see the Godot output (user://logs)")


func _runClock() -> void:
	var dt := Time.get_datetime_dict_from_unix_time(int(TimeUtil.now()))
	(ui("_txtClock") as Label).text = "%02d:%02d" % [dt["minute"], dt["second"]]
